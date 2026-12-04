# Tests for review session phrase detection
# These test the pure R functions that don't require API calls

test_that("is_approval detects approval phrases", {

  # Direct approvals

  expect_true(counselor:::is_approval("approve"))

  expect_true(counselor:::is_approval("Approve"))

  expect_true(counselor:::is_approval("APPROVE"))
  expect_true(counselor:::is_approval("approved"))
  expect_true(counselor:::is_approval("Approved!"))

 # Casual approvals
  expect_true(counselor:::is_approval("looks good"))
  expect_true(counselor:::is_approval("Looks good to me"))
  expect_true(counselor:::is_approval("LGTM"))
  expect_true(counselor:::is_approval("lgtm"))
  expect_true(counselor:::is_approval("ship it"))
  expect_true(counselor:::is_approval("Ship it!"))

  # Action approvals
 expect_true(counselor:::is_approval("go ahead"))
  expect_true(counselor:::is_approval("Go ahead and commit"))
  expect_true(counselor:::is_approval("commit"))
  expect_true(counselor:::is_approval("yes commit"))
  expect_true(counselor:::is_approval("yes, commit"))
  expect_true(counselor:::is_approval("proceed"))
  expect_true(counselor:::is_approval("do it"))

  # Other approvals
  expect_true(counselor:::is_approval("good to go"))
  expect_true(counselor:::is_approval("all good"))
  expect_true(counselor:::is_approval("sounds good"))
})

test_that("is_approval rejects non-approval phrases", {
  expect_false(counselor:::is_approval("what does this function do"))
  expect_false(counselor:::is_approval("can you explain the changes"))
  expect_false(counselor:::is_approval("I have a question"))
  expect_false(counselor:::is_approval("wait"))
  expect_false(counselor:::is_approval("abort"))
  expect_false(counselor:::is_approval("not sure about this"))
  expect_false(counselor:::is_approval("goodbye"))

  # Edge cases - approval words not at start
  expect_false(counselor:::is_approval("I don't approve of this"))
  expect_false(counselor:::is_approval("does this look good"))
})

test_that("is_rejection detects rejection phrases", {
  # Direct rejections
  expect_true(counselor:::is_rejection("abort"))
  expect_true(counselor:::is_rejection("Abort"))
  expect_true(counselor:::is_rejection("ABORT"))
  expect_true(counselor:::is_rejection("reject"))
  expect_true(counselor:::is_rejection("cancel"))

  # Pause/hold rejections
  expect_true(counselor:::is_rejection("stop"))
  expect_true(counselor:::is_rejection("wait"))
  expect_true(counselor:::is_rejection("hold"))
  expect_true(counselor:::is_rejection("hold on"))

  # Explicit rejections
  expect_true(counselor:::is_rejection("don't commit"))
  expect_true(counselor:::is_rejection("do not commit"))
  expect_true(counselor:::is_rejection("no abort"))
  expect_true(counselor:::is_rejection("no, abort"))
  expect_true(counselor:::is_rejection("no cancel"))
  expect_true(counselor:::is_rejection("no, cancel"))

  # Nevermind variations
  expect_true(counselor:::is_rejection("nevermind"))
  expect_true(counselor:::is_rejection("never mind"))
})

test_that("is_rejection rejects non-rejection phrases", {
  expect_false(counselor:::is_rejection("approve"))
  expect_false(counselor:::is_rejection("looks good"))
  expect_false(counselor:::is_rejection("what is this"))
  expect_false(counselor:::is_rejection("can you explain"))
  expect_false(counselor:::is_rejection("goodbye"))

  # Edge cases - rejection words not at start
  expect_false(counselor:::is_rejection("I want to abort later maybe"))
  expect_false(counselor:::is_rejection("should we cancel this"))
})

test_that("is_exit detects exit phrases", {
  # Goodbye variations
  expect_true(counselor:::is_exit("goodbye"))
  expect_true(counselor:::is_exit("Goodbye"))
  expect_true(counselor:::is_exit("good bye"))
  expect_true(counselor:::is_exit("bye"))
  expect_true(counselor:::is_exit("Bye!"))

  # Exit/quit
  expect_true(counselor:::is_exit("exit"))
  expect_true(counselor:::is_exit("quit"))
  expect_true(counselor:::is_exit("end session"))

  # Completion phrases
  expect_true(counselor:::is_exit("I'm done"))
  expect_true(counselor:::is_exit("that's all"))
  expect_true(counselor:::is_exit("thanks that's all"))
  expect_true(counselor:::is_exit("thanks, that's all"))
  expect_true(counselor:::is_exit("no more questions"))
})

test_that("is_exit rejects non-exit phrases", {
  expect_false(counselor:::is_exit("approve"))
  expect_false(counselor:::is_exit("abort"))
  expect_false(counselor:::is_exit("what does this do"))
  expect_false(counselor:::is_exit("tell me more"))

  # Edge cases
  expect_false(counselor:::is_exit("say goodbye to the old code"))
  expect_false(counselor:::is_exit("we should exit this function"))
})

test_that("phrase detection handles edge cases", {
  # Empty/null input
  expect_false(counselor:::is_approval(""))
  expect_false(counselor:::is_approval("   "))
  expect_false(counselor:::is_rejection(""))
  expect_false(counselor:::is_exit(""))

  # Whitespace handling
  expect_true(counselor:::is_approval("  approve  "))
  expect_true(counselor:::is_rejection("  abort  "))
  expect_true(counselor:::is_exit("  goodbye  "))

  # Mixed case
  expect_true(counselor:::is_approval("ApPrOvE"))
  expect_true(counselor:::is_rejection("AbOrT"))
  expect_true(counselor:::is_exit("GoOdByE"))
})

test_that("approval, rejection, and exit are mutually exclusive for clear inputs", {
  # An approval phrase should not be detected as rejection or exit
  expect_true(counselor:::is_approval("approve"))
  expect_false(counselor:::is_rejection("approve"))
  expect_false(counselor:::is_exit("approve"))

  # A rejection phrase should not be detected as approval or exit
  expect_false(counselor:::is_approval("abort"))
  expect_true(counselor:::is_rejection("abort"))
  expect_false(counselor:::is_exit("abort"))

  # An exit phrase should not be detected as approval or rejection
  expect_false(counselor:::is_approval("goodbye"))
  expect_false(counselor:::is_rejection("goodbye"))
  expect_true(counselor:::is_exit("goodbye"))
})

test_that("is_approval is not fooled by negations, hedges and questions", {
  # Negated
  expect_false(counselor:::is_approval("That doesn't look good"))
  expect_false(counselor:::is_approval("this is not good to go"))
  expect_false(counselor:::is_approval("I never said ship it"))

  # Hedged: the developer wants something first
  expect_false(counselor:::is_approval("Looks good, but explain the hook change first"))
  expect_false(counselor:::is_approval("ship it, except for the logging part"))
  expect_false(counselor:::is_approval("sounds good, wait"))

  # Questions
  expect_false(counselor:::is_approval("Looks good?"))
  expect_false(counselor:::is_approval("should I approve this"))
  expect_false(counselor:::is_approval("is it good to go"))

  # Talking about commits is not committing
  expect_false(counselor:::is_approval("commit message looks wrong to me"))
  expect_false(counselor:::is_approval("committing this worries me"))
})

test_that("is_approval accepts a leading acknowledgement and punctuation", {
  expect_true(counselor:::is_approval("Okay, approve."))
  expect_true(counselor:::is_approval("Yeah, ship it"))
  expect_true(counselor:::is_approval("Alright, looks good."))
  expect_true(counselor:::is_approval("Commit it."))
  expect_true(counselor:::is_approval("commit the changes"))
  # An acknowledgement alone decides nothing
  expect_false(counselor:::is_approval("okay"))
  expect_false(counselor:::is_approval("yes"))
})

test_that("a question that starts with a rejection word is not a rejection", {
  expect_false(counselor:::is_rejection("Wait, what does this function do?"))
  expect_false(counselor:::is_rejection("hold on, why is that there?"))
  expect_true(counselor:::is_rejection("Wait."))
  expect_true(counselor:::is_rejection("Do not commit."))
})

test_that("is_exit accepts a leading acknowledgement", {
  expect_true(counselor:::is_exit("Okay, goodbye."))
  expect_true(counselor:::is_exit("Thanks, bye!"))
})

# Conversation loop, with speech and the model replaced by stand-ins

local_conversation <- function(inputs, env = parent.frame()) {
  remaining <- inputs
  spoken <- character()
  testthat::local_mocked_bindings(
    get_user_input = function(voice, timeout_secs) {
      if (length(remaining) == 0) stop("conversation asked for more input than the test supplied")
      value <- remaining[[1]]
      remaining <<- remaining[-1]
      value
    },
    output_response = function(text, voice) {
      spoken <<- c(spoken, text)
      invisible(NULL)
    },
    tty_output = function(text, bell = FALSE) invisible(NULL),
    .env = env
  )
  list(spoken = function() spoken)
}

test_that("conversation_loop approves only on an explicit approval", {
  io <- local_conversation(c("what changed in the hook?", "approve"))
  chat <- fake_chat("The hook now blocks on errors.")

  result <- counselor:::conversation_loop(chat, voice = FALSE, timeout_secs = 1)

  expect_true(result$approved)
  expect_equal(result$status, "approved")
  expect_equal(chat$asked(), "what changed in the hook?")
  expect_equal(
    vapply(result$transcript, function(t) t$role, character(1)),
    c("user", "assistant", "user", "assistant")
  )
  expect_match(io$spoken()[1], "blocks on errors")
})

test_that("conversation_loop does not approve on reject, goodbye, silence or running out of turns", {
  local_conversation("reject")
  result <- counselor:::conversation_loop(fake_chat(), FALSE, 1)
  expect_false(result$approved)
  expect_equal(result$status, "rejected")

  io <- local_conversation("goodbye")
  result <- counselor:::conversation_loop(fake_chat(), FALSE, 1)
  expect_false(result$approved)
  expect_equal(result$status, "exited")
  expect_match(io$spoken(), "Nothing was committed")

  local_conversation(c("", "", ""))
  result <- counselor:::conversation_loop(fake_chat(), FALSE, 1)
  expect_false(result$approved)
  expect_equal(result$status, "no_response")

  local_conversation(c("tell me more", "and more"))
  expect_message(
    result <- counselor:::conversation_loop(fake_chat(), FALSE, 1, max_turns = 2),
    "Maximum conversation turns"
  )
  expect_false(result$approved)
  expect_equal(result$status, "max_turns")
})

test_that("conversation_loop keeps talking when approval is hedged", {
  local_conversation(c("looks good, but what about the tests?", "reject"))
  chat <- fake_chat()

  result <- counselor:::conversation_loop(chat, FALSE, 1)

  expect_equal(chat$asked(), "looks good, but what about the tests?")
  expect_equal(result$status, "rejected")
})

test_that("silence resets once the developer speaks", {
  local_conversation(c("", "", "explain", "", "", "approve"))
  result <- counselor:::conversation_loop(fake_chat(), FALSE, 1)
  expect_equal(result$status, "approved")
})

test_that("ask_chat substitutes a spoken fallback for an empty reply", {
  expect_match(counselor:::ask_chat(fake_chat(""), "hello"), "wasn't able to answer")
  expect_equal(counselor:::ask_chat(fake_chat("  Hi.  "), "hello"), "Hi.")
})

test_that("build_review_prompt inserts the diff without interpreting it", {
  diff_info <- list(
    files = "R/app.R",
    summary = "1 file changed",
    diff_text = "+x <- glue('{name} costs \\\\1 and $5')",
    stats = list(lines_added = 1, lines_removed = 0, files_changed = 1),
    concerns = character()
  )

  prompt <- counselor:::build_review_prompt(diff_info)

  expect_match(prompt, "{name} costs \\\\1 and $5", fixed = TRUE)
  expect_false(grepl("{diff_context}", prompt, fixed = TRUE))
  expect_match(prompt, "HOW YOU ARE HEARD")
})

test_that("review_commit returns without a session when nothing is staged", {
  repo <- local_repo()
  withr::local_envvar(ANTHROPIC_API_KEY = "test-key")
  local_mocked_bindings(is_interactive = function() TRUE)

  result <- suppressMessages(review_commit(repo$path, voice = FALSE))

  expect_null(result$approved)
  expect_equal(result$status, "no_changes")
})

test_that("review_commit runs a full text review and logs it", {
  repo <- local_repo()
  stage_file(repo, "app.R", 'api_key <- "sk-live-do-not-leak"')
  withr::local_envvar(ANTHROPIC_API_KEY = "test-key")
  local_conversation("approve")

  prompt_seen <- NULL
  local_mocked_bindings(
    new_chat = function(model, system_prompt) {
      prompt_seen <<- system_prompt
      fake_chat("One file sets an API key.")
    }
  )
  local_mocked_bindings(is_interactive = function() TRUE)

  result <- suppressMessages(review_commit(repo$path, voice = FALSE))

  expect_true(result$approved)
  expect_equal(result$status, "approved")
  expect_equal(result$transcript[[1]]$content, "One file sets an API key.")
  # The secret never reaches the model
  expect_false(grepl("sk-live-do-not-leak", prompt_seen))
  expect_match(prompt_seen, "Possible hardcoded credential")

  logs <- suppressMessages(read_logs())
  expect_equal(logs$status[1], "approved")
  expect_equal(logs$project[1], basename(repo$path))
})

test_that("review_commit refuses text mode without an interactive session", {
  withr::local_envvar(ANTHROPIC_API_KEY = "test-key")
  local_mocked_bindings(is_interactive = function() FALSE)
  expect_error(review_commit(voice = FALSE), "interactive")
})

test_that("approval needs the whole utterance to be an approval", {
  not_approvals <- c(
    "Go ahead and explain the regex.",
    "Go ahead and reject it.",
    "Okay, sounds good, tell me about the hook file.",
    "Proceed to the next file.",
    "Proceed with caution, I want to see the diff.",
    "Do it again more slowly.",
    "All good questions. Tell me more.",
    "Ship it tomorrow after I fix the tests.",
    "Nothing here looks good.",
    "None of this looks good to me.",
    "I'll tell you when it looks good.",
    "Tell me whether the logging looks good.",
    "Looks good if we fix the token thing.",
    "Looks good once the tests pass.",
    "Approve nothing.",
    "Approved, I guess, unless the secret is real.",
    "approve or reject.",
    "I don\u2019t think it looks good.",
    # The start of "Don't approve this yet", clipped by the microphone
    "Approve this yet"
  )
  for (utterance in not_approvals) {
    expect_false(counselor:::is_approval(utterance), label = utterance)
  }
})

test_that("common ways of approving and rejecting are recognized", {
  approvals <- c(
    "I approve.", "Yes, I approve.", "Okay, yes, approve.", "Let\u2019s ship it.",
    "Please commit.", "Commit it, please.", "Yeah, it looks good.", "Go ahead and commit."
  )
  for (utterance in approvals) {
    expect_true(counselor:::is_approval(utterance), label = utterance)
    expect_false(counselor:::is_ambiguous_approval(utterance), label = utterance)
  }

  for (utterance in c("I reject this.", "No, reject.", "Don\u2019t approve this yet", "Hold on a second")) {
    expect_true(counselor:::is_rejection(utterance), label = utterance)
  }

  # "quit" is a whole word
  expect_false(counselor:::is_exit("Quite a lot here"))
})

test_that("an ambiguous approval is confirmed before anything is committed", {
  for (utterance in c("Sure, go ahead.", "Sounds good.", "Proceed.", "Do it.", "All good.")) {
    expect_true(counselor:::is_ambiguous_approval(utterance), label = utterance)
  }

  # Answering "shall I explain?" with "go ahead" must not commit
  io <- local_conversation(c("Sure, go ahead.", "tell me about the hook", "reject"))
  chat <- fake_chat()
  result <- counselor:::conversation_loop(chat, FALSE, 1)
  expect_match(io$spoken()[1], "do you want to approve the commit")
  expect_equal(chat$asked(), "tell me about the hook")
  expect_equal(result$status, "rejected")

  # Confirming with "yes" or by repeating the phrase approves
  local_conversation(c("go ahead", "Yes."))
  expect_equal(counselor:::conversation_loop(fake_chat(), FALSE, 1)$status, "approved")

  local_conversation(c("sounds good", "sounds good"))
  expect_equal(counselor:::conversation_loop(fake_chat(), FALSE, 1)$status, "approved")
})

test_that("a bare yes approves only as the answer to the confirmation", {
  local_conversation(c("yes", "go ahead", "what does this do", "yes", "goodbye"))
  chat <- fake_chat()
  result <- counselor:::conversation_loop(chat, FALSE, 1)
  expect_equal(chat$asked(), c("yes", "what does this do", "yes"))
  expect_equal(result$status, "exited")
})

test_that("natural ways of saying approve are approvals", {
  for (utterance in c(
    "I approve this commit.", "Approve this commit", "I approve the changes",
    "Just approve", "I do approve it", "Okay, approve that one.",
    "Commit this commit", "Go ahead and approve these changes"
  )) {
    expect_true(counselor:::is_approval(utterance), label = utterance)
  }

  local_conversation("I approve this commit.")
  expect_equal(counselor:::conversation_loop(fake_chat(), FALSE, 1)$status, "approved")
})

test_that("something that sounds like an approval is confirmed, not sent to the model", {
  near <- c(
    "Just approve and exit.", "I'll approve this commit", "I think I approve",
    "Approve and goodbye", "Yep that looks good to me so approve"
  )
  for (utterance in near) {
    expect_false(counselor:::is_approval(utterance), label = utterance)
    expect_true(counselor:::is_near_approval(utterance), label = utterance)
  }

  io <- local_conversation(c("Just approve and exit.", "Yes."))
  chat <- fake_chat()
  result <- counselor:::conversation_loop(chat, FALSE, 1)
  expect_match(io$spoken()[1], "do you want to approve the commit")
  expect_length(chat$asked(), 0)
  expect_equal(result$status, "approved")

  # Declining the confirmation does not commit
  local_conversation(c("Just approve and exit.", "goodbye"))
  expect_equal(counselor:::conversation_loop(fake_chat(), FALSE, 1)$status, "exited")
})

test_that("hedged, negated and conditional approvals stay conversation", {
  for (utterance in c(
    "Looks good, but what about the tests?", "I can't approve this yet",
    "I do not approve", "I'll approve once the tests pass", "Approve it if CI is green",
    "Nothing here looks good", "Should I approve this?", "Maybe approve",
    "Approve or reject, I am not sure", "I won't approve that"
  )) {
    expect_false(counselor:::is_approval(utterance), label = utterance)
    expect_false(counselor:::is_near_approval(utterance), label = utterance)
  }
})

test_that("the review prompt never lets the model claim a commit happened", {
  prompt <- readLines(system.file("prompts", "review_system.txt", package = "counselor"))
  expect_true(any(grepl("was NOT taken as a decision", prompt, fixed = TRUE)))
})
