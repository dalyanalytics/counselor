#' Security Module
#'
#' Input validation, command sanitization, and safety checks for voice-driven
#' code operations.
#'
#' @name security
#' @keywords internal
NULL

# Denied commands that should never be executed from voice input
COMMAND_DENYLIST <- c(

  # Destructive file operations
  "rm -rf",
  "rm -r",
  "rmdir",

  "unlink",
  # System modification
  "sudo",
  "chmod 777",
  "chown",
  # Network/remote execution
  "curl.*\\|.*sh",
  "wget.*\\|.*sh",
  "eval.*\\$\\(",
  # R dangerous operations
  "system\\(",
  "system2\\(",

  "shell\\(",
  # Credential exposure
  "cat.*\\.env",
  "cat.*credentials",
  "echo.*API_KEY",
  "echo.*PASSWORD"
)

# Patterns that warrant confirmation before execution
RISKY_PATTERNS <- c(
  # File deletion
  "delete|remove|rm\\s",
  # Database operations
  "drop\\s+table|truncate|delete\\s+from",
  # Git destructive operations
  "git\\s+reset\\s+--hard",

  "git\\s+push\\s+--force",
  "git\\s+clean\\s+-fd",
  # Overwriting files
  "overwrite|replace\\s+all",
  # Package/dependency changes
  "install\\.packages|pip\\s+install|npm\\s+install"
)

#' Validate Voice Input
#'
#' Checks voice input for potentially dangerous commands or patterns before
#' processing. Returns a sanitized version of the input or raises an error
#' if blocked commands are detected.
#'
#' @param input Character string from voice transcription.
#' @param strict Logical. If TRUE, raises error on denied commands.
#'   If FALSE, returns NULL and logs a warning.
#'
#' @return The trimmed input string, or `NULL` if it was blocked or was not a
#'   character string.
#' @export
#'
#' @examples
#' # Blocked input is recorded in the security log; keep the example's log
#' # out of your real one
#' old <- options(counselor.data_dir = tempfile("counselor"))
#'
#' # Safe input passes through
#' validate_voice_input("please review the authentication changes")
#'
#' # Dangerous input is blocked
#' validate_voice_input("run sudo rm -rf /")
#'
#' options(old)
validate_voice_input <- function(input, strict = FALSE) {
  if (is.null(input) || !is.character(input) || length(input) == 0) {
    return(NULL)
  }

  input <- trimws(input)
  input_lower <- tolower(input)

  # Check against denylist
  for (pattern in COMMAND_DENYLIST) {
    if (grepl(pattern, input_lower, ignore.case = TRUE)) {
      msg <- paste0("Blocked potentially dangerous command pattern: ", pattern)
      cli::cli_alert_danger(msg)
      log_security_event("blocked_command", input, pattern)

      if (strict) {
        cli::cli_abort(c(
          "Voice input contains denied command pattern.",
          "i" = "Pattern detected: {.val {pattern}}",
          "i" = "This command cannot be executed via voice input."
        ))
      }
      return(NULL)
    }
  }

  input
}

#' Check for Risky Operations
#'
#' Scans input for patterns that warrant user confirmation before proceeding.
#' Does not block the operation, but flags it for confirmation.
#'
#' @param input Character string to check.
#'
#' @return A list with:
#'   - `risky`: Logical indicating if risky patterns were found
#'   - `patterns`: Character vector of matched risky patterns
#'   - `message`: Human-readable warning message
#'
#' @export
#'
#' @examples
#' check_risky_operation("please delete the old test files")
#' check_risky_operation("explain the new function")
check_risky_operation <- function(input) {
  if (is.null(input) || !is.character(input)) {
    return(list(risky = FALSE, patterns = character(), message = NULL))
  }

  input_lower <- tolower(input)
  matched <- character()

  for (pattern in RISKY_PATTERNS) {
    if (grepl(pattern, input_lower, ignore.case = TRUE)) {
      matched <- c(matched, pattern)
    }
  }

  if (length(matched) > 0) {
    msg <- paste0(
      "This operation may be risky. Detected: ",
      paste(matched, collapse = ", ")
    )
    return(list(risky = TRUE, patterns = matched, message = msg))
  }

  list(risky = FALSE, patterns = character(), message = NULL)
}

#' Request Voice Confirmation
#'
#' Asks the user to verbally confirm a risky operation.
#'
#' @param operation Description of the operation to confirm.
#' @param timeout_secs Seconds to wait for voice response.
#'
#' @return Logical. `TRUE` if the user confirmed, `FALSE` otherwise.
#' @export
#'
#' @examples
#' \dontrun{
#' # Needs audio devices and API keys
#' if (request_voice_confirmation("delete all test files")) {
#'   # Proceed with deletion
#' }
#' }
request_voice_confirmation <- function(operation, timeout_secs = 10) {
  prompt <- paste0(
    "This operation may have significant effects: ", operation, ". ",
    "Please say 'yes confirm' or 'confirmed' to proceed, or 'no' to cancel."
  )

  cli::cli_alert_warning(prompt)
  voice_speak(prompt)

  response <- voice_listen(timeout_secs = timeout_secs)

  if (is.null(response)) {
    cli::cli_alert_info("No response received. Operation cancelled for safety.")
    return(FALSE)
  }

  response_lower <- tolower(trimws(response))

  confirmed <- grepl("^(yes|confirm|confirmed|proceed|do it)", response_lower)

  if (confirmed) {
    cli::cli_alert_success("Confirmation received.")
  } else {
    cli::cli_alert_info("Operation cancelled.")
  }

  confirmed
}

#' Sanitize Code for Review
#'
#' Masks credentials in code so that they are not sent to the language model
#' or written to session logs. [review_commit()] applies this to the staged
#' diff automatically.
#'
#' Masked patterns include values assigned to names that contain words such
#' as `key`, `password`, `secret` or `token` (quoted values with `=`, `:` or
#' `<-`, and unquoted `KEY=value` or `key: value` lines), authorization
#' headers, well-known token formats ('AWS', 'GitHub', 'Anthropic', 'OpenAI',
#' 'Stripe', 'Slack', 'Google'), private key blocks, passwords embedded in
#' connection strings, and long quoted strings. [review_commit()] also
#' withholds the contents of files that usually hold credentials, such as
#' `.env` and `.Renviron`, altogether.
#'
#' Pattern matching cannot catch every secret, so treat this as a safety net
#' and keep credentials out of your code.
#'
#' @param code Character vector containing code to sanitize.
#'
#' @return `code` with sensitive values replaced by `[REDACTED]` markers.
#'   Anything that is not a character vector is returned unchanged.
#' @export
#'
#' @examples
#' sanitize_code_for_review('api_key <- "sk-1234567890abcdef"')
#'
#' sanitize_code_for_review('con <- dbConnect(url = "postgres://app:hunter2@db.internal/prod")')
sanitize_code_for_review <- function(code) {
  if (is.null(code) || !is.character(code)) {
    return(code)
  }

  mask <- function(pattern, replacement, x, ignore_case = FALSE) {
    gsub(pattern, replacement, x, perl = TRUE, ignore.case = ignore_case)
  }
  # Names that suggest a credential, with whatever surrounds them
  # (DB_PASSWORD, aws_secret_access_key, client.secret)
  secret_name <- paste0(
    "[A-Za-z0-9_.-]*(?:api[_-]?key|apikey|secret|token|password|passwd|pwd|",
    "credential|private[_-]?key|access[_-]?key)[A-Za-z0-9_.-]*"
  )

  # Private key blocks, whole or cut off by the edge of a diff hunk
  code <- mask(
    "(?s)-----BEGIN ([A-Z ]*PRIVATE KEY[A-Z ]*)-----.*?-----END \\1-----",
    "[REDACTED_PRIVATE_KEY]", code
  )
  code <- mask(
    "-----BEGIN [A-Z ]*PRIVATE KEY[A-Z ]*-----(\\n[+ -]?[A-Za-z0-9+/=]{4,})*",
    "[REDACTED_PRIVATE_KEY]", code
  )
  # Lines that are nothing but base64, such as the body of a key
  code <- mask("(?m)^([+ -]?)[A-Za-z0-9+/]{60,}={0,2}$", "\\1[REDACTED_SECRET]", code)

  # Well-known token formats, wherever they appear
  code <- mask(
    paste0(
      "\\b((AKIA|ASIA)[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,}|",
      "sk-[A-Za-z0-9_-]{16,}|[sr]k_(live|test)_[A-Za-z0-9]{16,}|xox[abprs]-[A-Za-z0-9-]{10,}|",
      "AIza[0-9A-Za-z_-]{35})"
    ),
    "[REDACTED_TOKEN]", code
  )

  # Passwords in connection strings: scheme://user:password@host
  code <- mask(
    "([a-z][a-z0-9+.-]*://[^\\s:/@\"']+):[^\\s@\"']+@",
    "\\1:[REDACTED]@", code,
    ignore_case = TRUE
  )

  # Authorization headers
  code <- mask("\\b(Bearer|Basic)\\s+[A-Za-z0-9._~+/=-]{8,}", "\\1 [REDACTED]", code, ignore_case = TRUE)

  # A quoted value assigned to a telling name with =, : or <-. The name may be
  # quoted too (JSON, list("api_key" = ...)), and the value ends at the quote
  # that opened it, so an apostrophe inside it does not end the mask early.
  code <- mask(
    paste0("(", secret_name, ")([\"']?\\s*(?:<-|=|:)\\s*)([\"'])(?:(?!\\3).)+\\3"),
    "\\1\\2\"[REDACTED]\"", code,
    ignore_case = TRUE
  )

  # An unquoted value on its own line: KEY=value in .env files, key: value in
  # YAML. Values that read as code (calls, arguments) or as plain settings
  # (numbers, booleans) are left alone.
  code <- mask(
    paste0(
      "(?m)^([+ -]?\\s*(?:export\\s+)?", secret_name, "\\s*[=:]\\s*)",
      "(?!(?:[0-9.]+|true|false|null|none|na|yes|no)\\s*$)",
      "[^\\s\"'\\[{(),]+\\s*$"
    ),
    "\\1[REDACTED]", code,
    ignore_case = TRUE
  )

  # Generic secrets that look like API keys (long quoted strings)
  code <- mask("[\"'][A-Za-z0-9+/_=-]{32,}[\"']", "\"[REDACTED_SECRET]\"", code)

  code
}

#' Safe Eval Wrapper
#'
#' Wraps eval() with safety checks. Should be used instead of direct eval()
#' when processing any input that could be influenced by voice commands.
#'
#' @param expr Expression to evaluate (as string or expression).
#' @param envir Environment for evaluation.
#' @param allow_list Character vector of allowed function names. If NULL,
#'   uses a default safe list.
#'
#' @return The result of the evaluation, or `NULL` if the expression was
#'   blocked, could not be parsed, or raised an error.
#' @export
#'
#' @examples
#' old <- options(counselor.data_dir = tempfile("counselor"))
#'
#' # Safe operation
#' safe_eval("1 + 1")
#'
#' # Blocked operation: returns NULL and records a security event
#' safe_eval("file.remove('data.csv')")
#'
#' options(old)
safe_eval <- function(expr, envir = parent.frame(), allow_list = NULL) {
  if (is.character(expr)) {
    # Check against denylist first
    validated <- validate_voice_input(expr, strict = FALSE)
    if (is.null(validated)) {
      return(NULL)
    }

    # Parse the expression
    parsed <- tryCatch(
      parse(text = expr),
      error = function(e) {
        cli::cli_alert_danger("Failed to parse expression: {e$message}")
        return(NULL)
      }
    )

    if (is.null(parsed)) return(NULL)
    expr <- parsed
  }

  # Extract function calls from expression
  calls <- extract_function_calls(expr)

  # Default allow list for safe operations
  if (is.null(allow_list)) {
    allow_list <- c(
      # Math operations
      "+", "-", "*", "/", "^", "%%", "%/%",
      "sum", "mean", "median", "sd", "var", "min", "max",
      "sqrt", "abs", "log", "exp", "round", "floor", "ceiling",
      # Data manipulation
      "c", "list", "data.frame", "matrix", "vector",
      "length", "nrow", "ncol", "dim", "names",
      "head", "tail", "subset", "which",
      # String operations
      "paste", "paste0", "sprintf", "nchar", "substr",
      "toupper", "tolower", "trimws",
      # Logical
      "if", "else", "ifelse", "any", "all",
      # Assignment
      "<-", "=", "->",
      # Comparison
      "<", ">", "<=", ">=", "==", "!=", "&", "|", "!"
    )
  }

  # Check for disallowed function calls
  dangerous <- setdiff(calls, allow_list)
  if (length(dangerous) > 0) {
    cli::cli_alert_danger(
      "Blocked potentially unsafe function calls: {.val {dangerous}}"
    )
    log_security_event("blocked_eval", as.character(expr), dangerous)
    return(NULL)
  }

  # Execute with error handling
  tryCatch(
    eval(expr, envir = envir),
    error = function(e) {
      cli::cli_alert_danger("Evaluation error: {e$message}")
      NULL
    }
  )
}

#' Extract Function Calls from Expression
#'
#' Recursively extracts all function names called in an expression.
#'
#' @param expr An R expression.
#' @return Character vector of function names.
#' @keywords internal
extract_function_calls <- function(expr) {
  if (is.null(expr) || length(expr) == 0) {
    return(character())
  }

  calls <- character()

  walk_expr <- function(e) {
    if (is.call(e)) {
      fn <- as.character(e[[1]])
      calls <<- c(calls, fn)
      for (i in seq_along(e)[-1]) {
        walk_expr(e[[i]])
      }
    } else if (is.expression(e)) {
      for (sub_e in e) {
        walk_expr(sub_e)
      }
    }
  }

  walk_expr(expr)
  unique(calls)
}

#' Log Security Event
#'
#' Records security-related events for auditing.
#'
#' @param event_type Type of security event.
#' @param input The input that triggered the event.
#' @param details Additional details about the event.
#'
#' @keywords internal
log_security_event <- function(event_type, input, details = NULL) {
  log_dir <- counselor_dir("security_logs")

  entry <- list(
    timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    event_type = event_type,
    input = substr(paste(input, collapse = " "), 1, 500), # Truncate for safety
    details = details,
    session_id = Sys.getpid()
  )

  log_file <- file.path(log_dir, paste0(format(Sys.Date(), "%Y-%m"), ".jsonl"))

  tryCatch(
    {
      dir.create(log_dir, showWarnings = FALSE, recursive = TRUE)
      cat(jsonlite::toJSON(entry, auto_unbox = TRUE), "\n",
        sep = "", file = log_file, append = TRUE
      )
    },
    error = function(e) {
      # Silent fail - don't let logging errors disrupt the session
    }
  )
}

#' Audit Security Logs
#'
#' Retrieves and summarizes recent security events.
#'
#' @param days Number of days of logs to review.
#'
#' @return A data frame of security events with columns `timestamp`,
#'   `event_type`, `input` and `details`, or `NULL` if there are none in the
#'   period.
#' @export
#'
#' @examples
#' old <- options(counselor.data_dir = tempfile("counselor"))
#'
#' validate_voice_input("run sudo rm -rf /")
#' audit_security_logs(days = 7)
#'
#' options(old)
audit_security_logs <- function(days = 30) {
  # counselor 0.1.0 wrote these under ~/.counselor; they are still read.
  legacy <- file.path(Sys.getenv("HOME"), ".counselor", "security_logs")
  log_dirs <- c(counselor_dir("security_logs"), if (is.null(getOption("counselor.data_dir"))) legacy)

  log_files <- list.files(log_dirs, pattern = "\\.jsonl$", full.names = TRUE)

  if (length(log_files) == 0) {
    cli::cli_alert_info("No security logs found.")
    return(NULL)
  }

  # Read and combine logs
  entries <- list()
  for (f in log_files) {
    lines <- readLines(f, warn = FALSE)
    for (line in lines) {
      if (nchar(trimws(line)) > 0) {
        entry <- tryCatch(
          jsonlite::fromJSON(line),
          error = function(e) NULL
        )
        if (!is.null(entry)) {
          entries <- c(entries, list(entry))
        }
      }
    }
  }

  if (length(entries) == 0) {
    cli::cli_alert_info("No security events recorded.")
    return(NULL)
  }

  # Convert to data frame
  df <- do.call(rbind, lapply(entries, function(e) {
    data.frame(
      timestamp = e$timestamp,
      event_type = e$event_type,
      input = e$input,
      details = if (is.null(e$details)) NA else paste(e$details, collapse = ", "),
      stringsAsFactors = FALSE
    )
  }))

  # Filter by date
  df$timestamp <- as.POSIXct(df$timestamp)
  cutoff <- Sys.time() - (days * 24 * 60 * 60)
  df <- df[df$timestamp >= cutoff, ]

  if (nrow(df) == 0) {
    cli::cli_alert_info("No security events in the last {days} days.")
    return(NULL)
  }

  cli::cli_alert_success("Found {nrow(df)} security event(s) in the last {days} days.")
  df
}
