#' Code Review Session
#'
#' Voice-powered code review using ellmer for conversation intelligence.
#'
#' @name review-session
#' @keywords internal
NULL

#' Review Staged Commit
#'
#' Starts a voice conversation to review staged git changes. The AI
#' summarizes the changes, highlights any concerns, and answers questions
#' until you approve, reject, or leave. Secrets in the diff are masked with
#' [sanitize_code_for_review()] before anything is sent to the model.
#'
#' Only an explicit approval returns `approved = TRUE`. Rejecting, saying
#' goodbye, staying silent, or running out of turns all leave the commit
#' unapproved.
#'
#' @param path Path to the git repository. Default is current directory.
#' @param voice Logical. If `TRUE` (default), use voice I/O. If `FALSE`, use
#'   console text input/output, which needs no microphone or speech API keys.
#' @param model Character. The Claude model to use. Defaults to the
#'   `counselor.model` option (see [counselor_options]).
#' @param timeout_secs Numeric. Seconds to wait for you to start speaking on
#'   each turn.
#'
#' @return A list with:
#'   - `approved`: `TRUE` if the commit was approved, `FALSE` if it was not,
#'     `NULL` if there was nothing staged to review
#'   - `status`: One of `"approved"`, `"rejected"`, `"exited"`,
#'     `"no_response"`, `"max_turns"` or `"no_changes"`
#'   - `transcript`: The conversation, as a list of `role` and `content` pairs
#'   - `diff_info`: The diff information that was reviewed
#'   - `chat`: The ellmer chat object (for inspection/logging)
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # Needs API keys; voice mode also needs a microphone and speakers
#' result <- review_commit()
#'
#' # Review by typing instead of talking
#' result <- review_commit(voice = FALSE)
#'
#' if (isTRUE(result$approved)) {
#'   message("Commit approved!")
#' }
#' }
review_commit <- function(path = ".",
                          voice = TRUE,
                          model = NULL,
                          timeout_secs = 15) {
  model <- model %||% default_model()

  # Check dependencies
  check_api_keys(required_services(voice = voice))
  if (voice) {
    ensure_python()
  } else if (!is_interactive()) {
    cli::cli_abort("{.code voice = FALSE} needs an interactive R session to type into.")
  }

  # Get staged changes
  cli::cli_alert_info("Analyzing staged changes...")
  diff_info <- get_staged_diff(path)

  if (length(diff_info$files) == 0) {
    cli::cli_alert_warning("No staged changes to review.")
    return(invisible(list(
      approved = NULL,
      status = "no_changes",
      transcript = NULL,
      diff_info = diff_info,
      chat = NULL
    )))
  }

  cli::cli_alert_success("Found {length(diff_info$files)} file{?s} to review")

  chat <- new_chat(model, build_review_prompt(diff_info))

  # Start the review conversation
  tty_output(paste0("\n", ansi_green_bold(), strrep("-", 50), ansi_reset()))
  tty_output(paste0(ansi_green_bold(), "\U0001F451 Code Review Session", ansi_reset()), bell = TRUE)
  tty_output(paste0(ansi_green_bold(), strrep("-", 50), ansi_reset()))
  tty_output(paste0(ansi_dim(), "Say 'approve', 'reject', or 'goodbye' when ready", ansi_reset()))

  # Get initial response from AI
  intro <- ask_chat(chat, "Please briefly introduce the changes you see and any concerns.")
  output_response(intro, voice)

  # Enter conversation loop
  result <- conversation_loop(chat, voice, timeout_secs)
  result$transcript <- c(list(list(role = "assistant", content = intro)), result$transcript)

  # Log the session. A logging problem must not change the outcome.
  tryCatch(
    log_session(chat, result, diff_info, path = path),
    error = function(e) cli::cli_alert_warning("Could not write the session log: {conditionMessage(e)}")
  )

  tty_output(paste0(ansi_green_bold(), strrep("-", 50), ansi_reset()))

  list(
    approved = result$approved,
    status = result$status,
    transcript = result$transcript,
    diff_info = diff_info,
    chat = chat
  )
}

#' Create the ellmer chat
#'
#' Current Claude models think before answering. A spoken review wants short
#' turns, so the effort is kept low, and models that can decline a request are
#' given Anthropic's default fallback so that a declined turn still gets an
#' answer.
#' @noRd
new_chat <- function(model, system_prompt) {
  api_args <- list()
  beta_headers <- character()

  effort <- counselor_option("effort", "low")
  if (grepl("^claude-[a-z]+-5", model) && is.character(effort) && nzchar(effort)) {
    api_args$output_config <- list(effort = effort)
  }
  if (grepl("^claude-(sonnet-5-5|opus-5|fable-5-[12])", model)) {
    api_args$fallbacks <- "default"
    beta_headers <- "server-side-fallback-2026-07-01"
  }

  ellmer::chat_anthropic(
    model = model,
    system_prompt = system_prompt,
    api_args = api_args,
    beta_headers = beta_headers,
    echo = "none"
  )
}

#' Send a message and return the reply as plain text
#' @noRd
ask_chat <- function(chat, message) {
  reply <- trimws(as.character(chat$chat(message, echo = FALSE)))
  if (length(reply) == 0 || !nzchar(reply)) {
    reply <- "I wasn't able to answer that. Please read that part of the diff yourself before deciding."
  }
  reply
}

#' Build Review System Prompt
#'
#' @param diff_info List from get_staged_diff()
#' @return Character string with system prompt
#' @noRd
build_review_prompt <- function(diff_info) {
  template_path <- system.file("prompts", "review_system.txt", package = "counselor")
  template <- paste(readLines(template_path, warn = FALSE), collapse = "\n")

  # Split on the placeholder so nothing in the diff is treated as a pattern.
  parts <- strsplit(template, "{diff_context}", fixed = TRUE)[[1]]
  paste0(parts[1], format_diff_for_review(diff_info), paste(parts[-1], collapse = ""))
}

#' Conversation Loop
#'
#' @param chat ellmer chat object
#' @param voice Logical for voice mode
#' @param timeout_secs Voice input timeout
#' @param max_turns Safety limit on the number of turns
#' @return List with `approved`, `status` and `transcript`
#' @noRd
conversation_loop <- function(chat, voice, timeout_secs, max_turns = 20) {
  transcript <- list()
  silent_turns <- 0
  awaiting_confirmation <- FALSE

  say <- function(text) {
    output_response(text, voice)
    transcript[[length(transcript) + 1]] <<- list(role = "assistant", content = text)
  }
  finish <- function(approved, status) {
    list(approved = approved, status = status, transcript = transcript)
  }

  for (turn in seq_len(max_turns)) {
    user_input <- get_user_input(voice, timeout_secs)

    if (is.null(user_input) || !nzchar(trimws(user_input))) {
      silent_turns <- silent_turns + 1
      if (silent_turns >= 3) {
        say("I haven't heard anything, so I'm ending the session without committing.")
        tty_output(paste0("\n", ansi_bg_blue(), ansi_bold(), " \U0001F44B SESSION ENDED ", ansi_reset()), bell = TRUE)
        return(finish(FALSE, "no_response"))
      }
      output_response("I didn't catch that. Could you repeat?", voice)
      next
    }
    silent_turns <- 0

    transcript[[length(transcript) + 1]] <- list(role = "user", content = user_input)

    # Rejection is checked first: when in doubt, do not commit.
    if (is_rejection(user_input)) {
      say("Understood. Aborting the commit so you can make changes. Let me know when you're ready to review again.")
      tty_output(paste0("\n", ansi_bg_red(), ansi_bold(), " \u2718 COMMIT ABORTED ", ansi_reset()), bell = TRUE)
      return(finish(FALSE, "rejected"))
    }

    # "Go ahead" and "sounds good" are also how people answer "shall I
    # explain?", so they are confirmed before anything is committed.
    confirming <- awaiting_confirmation
    awaiting_confirmation <- FALSE
    exact <- is_approval(user_input)
    if (!confirming && (is_ambiguous_approval(user_input) || (!exact && is_near_approval(user_input)))) {
      awaiting_confirmation <- TRUE
      say("Just to be sure: do you want to approve the commit? Say approve to commit, or ask me anything else.")
      next
    }

    if (exact || (confirming && is_affirmative(user_input))) {
      say("Approved. Proceeding with the commit. Good luck!")
      tty_output(paste0("\n", ansi_bg_green(), ansi_bold(), " \u2714 COMMIT APPROVED ", ansi_reset()), bell = TRUE)
      return(finish(TRUE, "approved"))
    }

    if (is_exit(user_input)) {
      say("Goodbye! Nothing was committed. Your changes are still staged whenever you're ready to review again.")
      tty_output(paste0("\n", ansi_bg_blue(), ansi_bold(), " \U0001F44B SESSION ENDED ", ansi_reset()), bell = TRUE)
      return(finish(FALSE, "exited"))
    }

    # Continue conversation with AI
    say(ask_chat(chat, user_input))
  }

  # Max turns reached
  cli::cli_alert_warning("Maximum conversation turns reached. Nothing was committed.")
  finish(FALSE, "max_turns")
}

#' Get User Input
#'
#' @param voice Logical for voice mode
#' @param timeout_secs Voice timeout
#' @return Character string of user input
#' @noRd
get_user_input <- function(voice, timeout_secs) {
  if (voice) {
    # Show listening indicator
    tty_output(paste0("\n", ansi_yellow_bold(), "\U0001F3A4 Listening...", ansi_reset()), bell = TRUE)
    result <- voice_listen(timeout_secs = timeout_secs)
    if (!is.null(result) && nzchar(trimws(result))) {
      tty_output(paste0(ansi_cyan(), "You: ", ansi_reset(), result))
    }
    result
  } else {
    readline(prompt = "You: ")
  }
}

#' Output Response
#'
#' @param text Response text
#' @param voice Logical for voice mode
#' @noRd
output_response <- function(text, voice) {
  # Output to TTY with formatting
  tty_output(paste0("\n", ansi_magenta_bold(), "\U0001F451 Counselor:", ansi_reset(), " ", text))

  if (voice) {
    voice_speak(text)
  }
}

#' Write directly to TTY
#'
#' Writes output directly to the terminal, bypassing stdout redirection.
#' This ensures output is visible even when running from git hooks.
#'
#' @param text Text to output
#' @param bell Logical. If TRUE, ring terminal bell (visual alert in most terminals)
#' @noRd
tty_output <- function(text, bell = FALSE) {
  output <- if (bell) paste0("\a", text, "\n") else paste0(text, "\n")

  # Try the controlling terminal first (works from a git hook, where stdout
  # may be redirected). There is no /dev/tty on Windows or without a terminal.
  tty_success <- .Platform$OS.type != "windows" && tryCatch(
    {
      suppressWarnings({
        con <- file("/dev/tty", open = "w")
        on.exit(close(con), add = TRUE)
        cat(output, file = con)
      })
      TRUE
    },
    error = function(e) FALSE
  )

  # Fall back to stdout (works in Positron/VS Code terminals)
  if (!tty_success) {
    cat(output)
  }

  invisible(NULL)
}

#' Strip ANSI codes from text
#' @param text Text with ANSI codes
#' @return Plain text
#' @noRd
strip_ansi <- function(text) {
  gsub("\x1b\\[[0-9;]*m", "", text)
}

# ANSI escape code helpers (using hex \x1b instead of octal \033)
# This avoids R's restriction on mixing Unicode and octal escapes
ansi_reset <- function() "\x1b[0m"
ansi_bold <- function() "\x1b[1m"
ansi_dim <- function() "\x1b[2m"
ansi_green_bold <- function() "\x1b[32m\x1b[1m"
ansi_yellow_bold <- function() "\x1b[33m\x1b[1m"
ansi_magenta_bold <- function() "\x1b[35m\x1b[1m"
ansi_cyan <- function() "\x1b[36m"
ansi_bg_green <- function() "\x1b[42m"
ansi_bg_red <- function() "\x1b[41m"
ansi_bg_blue <- function() "\x1b[44m"

#' Normalize an utterance for phrase matching
#'
#' Lower-cases, straightens apostrophes, drops punctuation, and strips leading
#' acknowledgements ("okay, yes, ") and trailing politeness (" please") so that
#' "Okay, ship it, please." is matched as "ship it".
#' @noRd
normalize_utterance <- function(text) {
  text <- tolower(trimws(text))
  text <- gsub("[\u2018\u2019]", "'", text)
  text <- gsub("[^a-z0-9' ]+", " ", text)
  text <- trimws(gsub("\\s+", " ", text))

  filler <- "^(ok|okay|yes|yeah|yep|sure|alright|all right|great|cool|perfect|thanks|thank you|well|so|please|just) "
  while (grepl(filler, text)) {
    text <- sub(filler, "", text)
  }
  sub(" (please|thanks|thank you|then|now)$", "", text)
}

#' Does the whole utterance match one of the phrases?
#' @noRd
is_phrase <- function(text, phrases) {
  any(vapply(paste0("^(", phrases, ")$"), grepl, logical(1), x = text))
}

#' Does the utterance start with one of the phrases, as a whole word?
#' @noRd
starts_with_phrase <- function(text, phrases) {
  any(vapply(paste0("^(", phrases, ")\\b"), grepl, logical(1), x = text))
}

#' Is the utterance a question?
#' @noRd
is_question <- function(text) {
  text <- tolower(trimws(text))
  grepl("\\?\\s*$", text) ||
    grepl("^(what|why|how|when|where|which|who|does|did|is|are|can|could|should|would)\\b", text)
}

# Phrases that can only mean "commit this".
approval_phrases <- function() {
  # What can follow "approve" or "commit": "it", "this commit", "the changes"
  object <- "( it| this| that| these| (the|this|that|these|my) (commit|changes?|one))?"
  c(
    paste0("(i |i do )?approve", object),
    "approved",
    "(it |this |that |it all |everything )?looks good( to me)?",
    "lgtm",
    "(let's )?ship it",
    paste0("(go ahead and )?commit", object),
    paste0("go ahead and (approve|ship)", object),
    "(yes )?commit",
    "proceed with the commit",
    "good to go"
  )
}

# Phrases that usually mean "commit this" but are also what people say to
# "shall I explain that?". They are confirmed before anything is committed.
ambiguous_approval_phrases <- function() {
  c("go ahead", "proceed", "(let's )?do it", "all good", "sounds good")
}

#' Check for Approval Phrases
#'
#' Approval is deliberately strict. The whole utterance has to be an approval
#' phrase, so "looks good, but ...", "nothing here looks good", "go ahead and
#' explain" and "looks good?" all keep the conversation going instead of
#' committing.
#'
#' @param text User input text
#' @return Logical
#' @noRd
is_approval <- function(text) {
  if (is_question(text)) {
    return(FALSE)
  }
  is_phrase(normalize_utterance(text), c(approval_phrases(), ambiguous_approval_phrases()))
}

#' Is this an approval that should be confirmed first?
#' @noRd
is_ambiguous_approval <- function(text) {
  !is_question(text) && is_phrase(normalize_utterance(text), ambiguous_approval_phrases())
}

#' Does this sound like an approval without being one of the phrases?
#'
#' "Just approve and exit" or "I think I'll approve that one" is someone
#' trying to approve. It is not safe to commit on, and passing it to the
#' model leaves them stuck, so the loop asks them to confirm instead. Anything
#' hedged, negated or conditional ("looks good, but ...", "I can't approve
#' this yet") is not included and carries on as conversation.
#' @noRd
is_near_approval <- function(text) {
  if (is_question(text)) {
    return(FALSE)
  }
  text <- normalize_utterance(text)
  hedged <- grepl(
    paste0(
      "n't\\b|\\b(but|except|although|though|however|not|no|never|nothing|if|unless|",
      "once|after|before|until|when|whether|maybe|might|wait|hold|why|what|how|or)\\b"
    ),
    text
  )
  !hedged && grepl("\\b(approve|approved|lgtm|ship it|looks good|commit (it|this|that))\\b", text)
}

#' Is this a plain "yes"?
#'
#' Only meaningful as the answer to "do you want to approve the commit?".
#' @noRd
is_affirmative <- function(text) {
  text <- tolower(trimws(gsub("[^A-Za-z' ]+", " ", text)))
  is_phrase(text, "(yes|yeah|yep|yup|correct|i do|yes i do|that's right|right|confirmed?)( please)?")
}

#' Check for Rejection Phrases
#'
#' Rejection is matched loosely, by how the utterance starts: stopping a commit
#' by mistake costs a retry, while committing by mistake is the thing this
#' package exists to prevent.
#'
#' @param text User input text
#' @return Logical
#' @noRd
is_rejection <- function(text) {
  # "Wait, what does this do?" is a question, not a decision.
  if (is_question(text)) {
    return(FALSE)
  }

  text <- gsub("[\u2018\u2019]", "'", tolower(trimws(text)))
  text <- trimws(gsub("[^a-z0-9' ]+", " ", text))
  text <- gsub("\\s+", " ", text)

  starts_with_phrase(text, c(
    "abort",
    "(i )?reject(ed)?",
    "cancel",
    "stop",
    "wait",
    "hold( on)?",
    "don't (commit|approve|ship)",
    "do not (commit|approve|ship)",
    "no (abort|cancel|reject)",
    "nevermind",
    "never mind"
  ))
}

#' Check for Exit Phrases
#'
#' Detects when user wants to gracefully end the session without
#' making a decision about the commit.
#'
#' @param text User input text
#' @return Logical
#' @noRd
is_exit <- function(text) {
  starts_with_phrase(normalize_utterance(text), c(
    "goodbye",
    "good bye",
    "bye",
    "exit",
    "quit",
    "end session",
    "i'm done",
    "that's all",
    "no more questions"
  ))
}

#' Start Manual Voice Session
#'
#' Starts a general-purpose voice conversation session without git context.
#' Useful for testing or having freeform discussions about code.
#'
#' @param system_prompt Optional custom system prompt.
#' @param model Character. The Claude model to use. Defaults to the
#'   `counselor.model` option (see [counselor_options]).
#' @param timeout_secs Seconds to wait for you to start speaking on each turn.
#'
#' @return The ellmer chat object, invisibly, for further interaction.
#' @export
#'
#' @examples
#' \dontrun{
#' # Needs API keys, a microphone and speakers
#' chat <- start_session()
#'
#' # Custom system prompt
#' chat <- start_session(system_prompt = "You are a helpful R programming assistant.")
#' }
start_session <- function(system_prompt = NULL,
                          model = NULL,
                          timeout_secs = 15) {
  check_api_keys(required_services())
  ensure_python()

  if (is.null(system_prompt)) {
    system_prompt <- paste(
      "You are a helpful voice assistant for R developers.",
      "Your replies are spoken aloud, so use plain sentences with no markdown or code blocks,",
      "and keep them under 30 seconds of speech. Be friendly and helpful."
    )
  }

  chat <- new_chat(model %||% default_model(), system_prompt)

  cli::cli_rule("Voice Session Started")
  cli::cli_alert_info("Say 'goodbye' or 'exit' to end the session.")

  silent_turns <- 0
  repeat {
    user_input <- voice_listen(timeout_secs = timeout_secs)

    if (is.null(user_input) || !nzchar(trimws(user_input))) {
      silent_turns <- silent_turns + 1
      if (silent_turns >= 3) {
        voice_speak("I haven't heard anything, so I'll end the session. Goodbye!")
        break
      }
      voice_speak("I didn't catch that. Could you repeat?")
      next
    }
    silent_turns <- 0

    if (is_exit(user_input) || grepl("^stop\\b", tolower(trimws(user_input)))) {
      voice_speak("Goodbye! Have a great coding session.")
      break
    }

    response <- ask_chat(chat, user_input)
    cli::cli_alert_info("Counselor: {response}")
    voice_speak(response)
  }

  cli::cli_rule()
  invisible(chat)
}
