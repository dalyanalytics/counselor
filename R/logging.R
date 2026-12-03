#' Session Logging
#'
#' Functions for logging review sessions and tracking costs.
#'
#' @name logging
#' @keywords internal
NULL

#' Log a Review Session
#'
#' Appends one JSON line per session to a monthly file in the log directory.
#' Transcripts are passed through [sanitize_code_for_review()] first, and logs
#' older than the `counselor.log_keep_months` option are removed.
#'
#' @param chat ellmer chat object
#' @param result Review result list
#' @param diff_info Diff information that was reviewed
#' @param path Path of the reviewed repository
#' @return Invisible path to log file
#' @noRd
log_session <- function(chat, result, diff_info, path = ".") {
  log_dir <- get_log_dir()
  dir.create(log_dir, showWarnings = FALSE, recursive = TRUE)

  project_path <- normalizePath(path, mustWork = FALSE)
  transcript <- lapply(result$transcript, function(turn) {
    turn$content <- sanitize_code_for_review(as.character(turn$content))
    turn
  })

  log_entry <- list(
    timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    project = basename(project_path),
    project_path = project_path,
    approved = result$approved,
    status = result$status,
    files_reviewed = as.list(diff_info$files),
    stats = diff_info$stats,
    concerns = as.list(diff_info$concerns),
    turns = count_turns(chat),
    cost = extract_cost(chat),
    transcript = transcript
  )

  # Append to JSONL file (one JSON object per line)
  log_file <- file.path(log_dir, format(Sys.Date(), "%Y-%m.jsonl"))
  log_line <- jsonlite::toJSON(log_entry, auto_unbox = TRUE, null = "null", na = "null")

  cat(log_line, "\n", sep = "", file = log_file, append = TRUE)

  # Keep the directory small: drop logs past the retention window.
  keep <- getOption("counselor.log_keep_months", 12)
  if (is.numeric(keep) && is.finite(keep)) {
    suppressMessages(clear_old_logs(keep_months = keep))
  }

  invisible(log_file)
}

#' Get Log Directory
#'
#' @return Path to counselor log directory
#' @noRd
get_log_dir <- function() {
  counselor_dir("logs")
}

#' Log directories to read from
#'
#' counselor 0.1.0 wrote session logs under the XDG data directory. They are
#' still read, but nothing new is written there.
#' @noRd
log_dirs <- function() {
  legacy <- file.path(
    Sys.getenv("XDG_DATA_HOME", file.path(Sys.getenv("HOME"), ".local", "share")),
    "counselor", "logs"
  )
  dirs <- unique(c(get_log_dir(), if (is.null(getOption("counselor.data_dir"))) legacy))
  dirs[dir.exists(dirs)]
}

#' Count Conversation Turns
#'
#' @param chat ellmer chat object
#' @return Integer count of turns
#' @noRd
count_turns <- function(chat) {
  if (is.null(chat)) {
    return(0L)
  }
  tryCatch(length(chat$get_turns()), error = function(e) 0L)
}

# US dollars per million tokens (input, output), used only when ellmer does
# not know a model's price yet.
model_prices <- function() {
  list(
    "claude-haiku-5-5" = c(0.10, 0.50),
    "claude-sonnet-5-5" = c(2, 10),
    "claude-sonnet-5" = c(2, 10),
    "claude-opus-5-5" = c(4, 20)
  )
}

#' Extract Cost from Chat
#'
#' Extracts token usage and cost from an ellmer chat object. If ellmer cannot
#' price the model, the cost is estimated from list prices, or `NA` when the
#' model is unknown.
#'
#' @param chat ellmer chat object
#' @return List with input_tokens, output_tokens, and cost_usd
#' @noRd
extract_cost <- function(chat) {
  empty <- list(input_tokens = 0, output_tokens = 0, cost_usd = 0)
  if (is.null(chat)) {
    return(empty)
  }

  tryCatch(
    {
      tokens <- chat$get_tokens()
      input <- sum(tokens$input, tokens$cached_input, na.rm = TRUE)
      output <- sum(tokens$output, na.rm = TRUE)

      cost <- as.numeric(chat$get_cost())
      if (length(cost) != 1 || is.na(cost)) {
        price <- model_prices()[[chat$get_model()]]
        cost <- if (is.null(price)) NA_real_ else (input * price[1] + output * price[2]) / 1e6
      }

      list(input_tokens = input, output_tokens = output, cost_usd = cost)
    },
    error = function(e) empty
  )
}

#' Read Session Logs
#'
#' Reads and parses counselor session logs.
#'
#' @param months Number of months of logs to read. Default is 1 (current month).
#' @param project Optional project name to filter by.
#'
#' @return A data frame with one row per session, newest first, and columns
#'   `timestamp`, `project`, `approved`, `status`, `files_changed`,
#'   `lines_added`, `lines_removed`, `turns`, `cost_usd` and `concerns` (a
#'   count). Zero rows if nothing has been logged.
#' @export
#'
#' @examples
#' # Point counselor at an empty directory so the example is self-contained
#' old <- options(counselor.data_dir = tempfile("counselor"))
#'
#' read_logs()
#' read_logs(months = 3, project = "my-project")
#'
#' options(old)
read_logs <- function(months = 1, project = NULL) {
  # Monthly files to read, newest first
  first_of_month <- as.Date(format(Sys.Date(), "%Y-%m-01"))
  dates <- seq(first_of_month, by = "-1 month", length.out = months)
  log_files <- as.vector(outer(log_dirs(), format(dates, "%Y-%m.jsonl"), file.path))
  log_files <- log_files[file.exists(log_files)]

  if (length(log_files) == 0) {
    cli::cli_alert_info("No log files found")
    return(data.frame())
  }

  # Read and parse all logs
  entries <- lapply(log_files, function(f) {
    lines <- readLines(f, warn = FALSE)
    lines <- lines[nzchar(trimws(lines))]
    lapply(lines, function(line) {
      tryCatch(
        jsonlite::fromJSON(line, simplifyVector = FALSE),
        error = function(e) NULL
      )
    })
  })

  entries <- unlist(entries, recursive = FALSE)
  entries <- entries[!vapply(entries, is.null, logical(1))]

  if (length(entries) == 0) {
    return(data.frame())
  }

  # Convert to data frame
  df <- data.frame(
    timestamp = vapply(entries, function(e) e$timestamp %||% NA_character_, character(1)),
    project = vapply(entries, function(e) e$project %||% NA_character_, character(1)),
    approved = vapply(entries, function(e) as.logical(e$approved %||% NA), logical(1)),
    status = vapply(entries, function(e) e$status %||% NA_character_, character(1)),
    files_changed = vapply(entries, function(e) length(e$files_reviewed), integer(1)),
    lines_added = vapply(entries, function(e) as.integer(e$stats$lines_added %||% 0L), integer(1)),
    lines_removed = vapply(entries, function(e) as.integer(e$stats$lines_removed %||% 0L), integer(1)),
    turns = vapply(entries, function(e) as.integer(e$turns %||% 0L), integer(1)),
    cost_usd = vapply(entries, function(e) as.numeric(e$cost$cost_usd %||% NA_real_), numeric(1)),
    concerns = vapply(entries, function(e) length(e$concerns), integer(1)),
    stringsAsFactors = FALSE
  )

  # Filter by project if specified
  if (!is.null(project)) {
    df <- df[df$project == project, ]
  }

  # Sort by timestamp descending
  df <- df[order(df$timestamp, decreasing = TRUE), ]
  rownames(df) <- NULL

  df
}

#' Summarize Session Costs
#'
#' Provides a summary of costs across review sessions.
#'
#' @param months Number of months to summarize.
#'
#' @return A list with usage and cost summary statistics, invisibly, or `NULL`
#'   if no sessions have been logged.
#' @export
#'
#' @examples
#' old <- options(counselor.data_dir = tempfile("counselor"))
#' cost_summary()
#' options(old)
cost_summary <- function(months = 1) {
  logs <- read_logs(months = months)

  if (nrow(logs) == 0) {
    cli::cli_alert_info("No sessions logged yet")
    return(invisible(NULL))
  }

  summary_data <- list(
    total_sessions = nrow(logs),
    approved_sessions = sum(logs$approved, na.rm = TRUE),
    rejected_sessions = sum(!logs$approved, na.rm = TRUE),
    unpriced_sessions = sum(is.na(logs$cost_usd)),
    total_cost_usd = sum(logs$cost_usd, na.rm = TRUE),
    avg_cost_per_session = mean(logs$cost_usd, na.rm = TRUE),
    total_files_reviewed = sum(logs$files_changed, na.rm = TRUE),
    avg_turns_per_session = mean(logs$turns, na.rm = TRUE),
    projects = unique(logs$project)
  )

  cli::cli_h3("Counselor Usage Summary ({months} month{?s})")

  cli::cli_bullets(c(
    "*" = "Total sessions: {summary_data$total_sessions}",
    "*" = "Approved: {summary_data$approved_sessions} | Not approved: {summary_data$rejected_sessions}",
    "*" = "Total cost: ${formatC(summary_data$total_cost_usd, format = 'f', digits = 2)}",
    "*" = "Avg cost/session: ${formatC(summary_data$avg_cost_per_session, format = 'f', digits = 3)}",
    "*" = "Files reviewed: {summary_data$total_files_reviewed}",
    "*" = "Avg turns/session: {format(summary_data$avg_turns_per_session, digits = 1)}",
    "*" = "Projects: {paste(summary_data$projects, collapse = ', ')}"
  ))

  invisible(summary_data)
}

#' Clear Old Logs
#'
#' Removes session log files older than a specified number of months. This
#' also runs automatically when a session is logged, keeping the number of
#' months set by the `counselor.log_keep_months` option (12 by default).
#'
#' @param keep_months Number of months of logs to keep.
#'
#' @return The number of files removed, invisibly.
#' @export
#'
#' @examples
#' old <- options(counselor.data_dir = tempfile("counselor"))
#'
#' # Keep only the last 3 months
#' clear_old_logs(keep_months = 3)
#'
#' options(old)
clear_old_logs <- function(keep_months = 6) {
  log_files <- list.files(get_log_dir(), pattern = "^[0-9]{4}-[0-9]{2}\\.jsonl$", full.names = TRUE)

  if (length(log_files) == 0) {
    return(invisible(0L))
  }

  # Calculate cutoff date
  cutoff <- Sys.Date() - (keep_months * 30)

  removed <- 0L
  for (f in log_files) {
    # Extract date from filename (YYYY-MM.jsonl)
    date_str <- sub("\\.jsonl$", "", basename(f))
    file_date <- tryCatch(
      as.Date(paste0(date_str, "-01")),
      error = function(e) Sys.Date()
    )

    if (file_date < cutoff) {
      file.remove(f)
      removed <- removed + 1L
      cli::cli_alert_info("Removed old log: {.path {basename(f)}}")
    }
  }

  if (removed > 0) {
    cli::cli_alert_success("Removed {removed} old log file{?s}")
  }

  invisible(removed)
}
