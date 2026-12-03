#' Git Utilities
#'
#' Functions for extracting and analyzing git changes.
#'
#' @name git-utils
#' @keywords internal
NULL

#' Run a git command
#'
#' Uses the git command line so that the environment git sets for hooks (such
#' as the temporary index used by `git commit -a`) is honored.
#'
#' @param args Character vector of arguments.
#' @param path Directory to run in.
#' @param error If `TRUE`, a failing command raises an error. Otherwise `NULL`
#'   is returned.
#' @return Character vector of output lines.
#' @noRd
git_run <- function(args, path = ".", error = TRUE) {
  if (!nzchar(Sys.which("git"))) {
    cli::cli_abort("{.strong git} was not found on the PATH.")
  }

  # stderr is kept apart so that a git warning is never read as output
  err_file <- tempfile("git-stderr")
  on.exit(unlink(err_file), add = TRUE)

  out <- suppressWarnings(system2(
    "git",
    c("-C", quote_arg(path), "-c", "core.quotepath=false", args),
    stdout = TRUE,
    stderr = err_file
  ))
  status <- attr(out, "status") %||% 0L

  if (status != 0L) {
    if (!error) {
      return(NULL)
    }
    err <- if (file.exists(err_file)) readLines(err_file, warn = FALSE) else character()
    cli::cli_abort(c(
      "{.code git {paste(args, collapse = ' ')}} failed.",
      "x" = paste(c(err, out), collapse = "\n")
    ))
  }

  attr(out, "status") <- NULL
  enc2utf8(as.character(out))
}

#' Quote a command line argument for system2()
#'
#' system2() runs through a shell on Unix but not on Windows, where single
#' quotes would reach git literally.
#' @noRd
quote_arg <- function(x) {
  shQuote(x, type = if (.Platform$OS.type == "windows") "cmd" else "sh")
}

#' Is this path inside a git work tree?
#' @noRd
is_git_repo <- function(path = ".") {
  dir.exists(path) &&
    identical(git_run(c("rev-parse", "--is-inside-work-tree"), path, error = FALSE), "true")
}

#' Get Staged Changes
#'
#' Retrieves the staged changes of a git repository, as `git diff --cached`
#' reports them, and scans the added lines for common security concerns.
#'
#' @param path Path to the git repository. Default is current directory.
#'
#' @return A list with components:
#'   - `files`: Character vector of changed file paths
#'   - `summary`: Brief text summary of changes
#'   - `diff_text`: Full diff text
#'   - `stats`: List with `lines_added`, `lines_removed`, `files_changed`
#'   - `concerns`: Character vector of detected security concerns
#'
#' @export
#'
#' @examplesIf nzchar(Sys.which("git"))
#' # A throwaway repository with one staged file
#' repo <- tempfile("repo")
#' dir.create(repo)
#' system2("git", c("-C", repo, "init", "--quiet"))
#' writeLines("result <- eval(parse(text = input))", file.path(repo, "app.R"))
#' system2("git", c("-C", repo, "add", "app.R"))
#'
#' changes <- get_staged_diff(repo)
#' cat(changes$summary)
#' changes$concerns
#'
#' unlink(repo, recursive = TRUE)
get_staged_diff <- function(path = ".") {
  if (!is_git_repo(path)) {
    cli::cli_abort("Not a git repository: {.path {path}}")
  }

  files <- git_run(c("diff", "--cached", "--name-only"), path)
  files <- files[nzchar(files)]

  if (length(files) == 0) {
    return(list(
      files = character(),
      summary = "",
      diff_text = "",
      stats = list(lines_added = 0, lines_removed = 0, files_changed = 0),
      concerns = character()
    ))
  }

  diff_text <- paste(
    git_run(c("diff", "--cached", "--no-color", "--no-ext-diff"), path),
    collapse = "\n"
  )

  stats <- calculate_diff_stats(diff_text)
  stats$files_changed <- length(files)

  list(
    files = files,
    summary = build_diff_summary(files, stats),
    diff_text = diff_text,
    stats = stats,
    concerns = detect_security_concerns(diff_text, files)
  )
}

#' Calculate Diff Statistics
#'
#' @param diff_text Character string of diff content
#' @return List with lines_added and lines_removed
#' @noRd
calculate_diff_stats <- function(diff_text) {
  lines <- strsplit(diff_text, "\n")[[1]]

  # Count lines starting with + or - (excluding the +++ and --- file headers)
  list(
    lines_added = sum(grepl("^\\+", lines) & !grepl("^\\+\\+\\+ ", lines)),
    lines_removed = sum(grepl("^-", lines) & !grepl("^--- ", lines))
  )
}

#' Build Human-Readable Diff Summary
#'
#' @param files Character vector of changed files
#' @param stats List with diff statistics
#' @return Character string summary
#' @noRd
build_diff_summary <- function(files, stats) {
  n_files <- length(files)

  # Group by file type
  extensions <- tools::file_ext(files)
  extensions[!nzchar(extensions)] <- "(no extension)"
  ext_counts <- table(extensions)
  ext_labels <- ifelse(
    names(ext_counts) == "(no extension)",
    "without extension",
    paste0(".", names(ext_counts))
  )
  ext_summary <- paste(sprintf("%d %s", ext_counts, ext_labels), collapse = ", ")

  paste0(
    n_files, " file(s) changed (", ext_summary, ")\n",
    "+", stats$lines_added, " lines added, -", stats$lines_removed, " lines removed\n",
    "\nFiles:\n",
    paste("- ", files, collapse = "\n")
  )
}

#' Lines a diff adds
#'
#' Removing risky code should not raise a concern, so only added lines are
#' scanned. Text that is not a diff is returned whole.
#' @noRd
added_lines <- function(diff_text) {
  lines <- strsplit(diff_text, "\n", fixed = TRUE)[[1]]
  is_diff <- any(grepl("^(@@|diff --git|\\+)", lines))
  if (!is_diff) {
    return(diff_text)
  }
  added <- lines[grepl("^\\+", lines) & !grepl("^\\+\\+\\+ ", lines)]
  paste(sub("^\\+", "", added), collapse = "\n")
}

security_patterns <- function() {
  list(
    # Code execution
    list(
      pattern = "\\beval\\s*\\(",
      message = "Use of eval() detected - potential code injection risk"
    ),
    list(
      pattern = "\\bparse\\s*\\(",
      message = "Use of parse() detected - potential code injection risk"
    ),
    list(
      pattern = "\\bsource\\s*\\(",
      message = "Use of source() detected - verify file paths are trusted"
    ),
    list(
      pattern = "\\bsystem2?\\s*\\(|\\bshell\\s*\\(|processx::run\\s*\\(",
      message = "System command execution detected - verify input sanitization"
    ),

    # Database/SQL concerns
    list(
      pattern = "\\bpaste0?\\s*\\([^)]*SQL|\\b(paste0?|glue|sprintf)\\s*\\([^)]*\\b(SELECT|INSERT|UPDATE|DELETE)\\b",
      message = "Possible SQL string concatenation - consider parameterized queries"
    ),
    list(
      pattern = "db(SendQuery|GetQuery|Execute|SendStatement)[^\\n]*(paste|sprintf|glue\\()",
      message = "Database query with string concatenation - SQL injection risk"
    ),

    # Shiny-specific concerns
    list(
      pattern = "\\brenderUI\\s*\\(|\\buiOutput\\s*\\(",
      message = "Dynamic UI detected - verify input sanitization for XSS prevention"
    ),
    list(
      pattern = "\\bHTML\\s*\\(|\\btags\\$script|htmlwidgets::JS\\s*\\(",
      message = "Raw HTML/script injection - verify content is trusted"
    ),
    list(
      pattern = "sendCustomMessage\\s*\\([^\\n]*input\\$",
      message = "User input sent to a custom JavaScript handler - verify it is escaped"
    ),

    # Credential exposure
    list(
      pattern = "(api[_-]?key|password|passwd|secret|token)\\s*(<-|=|:)\\s*[\"'][^\"']+[\"']",
      message = "Possible hardcoded credential detected"
    ),
    list(
      pattern = "-----BEGIN [A-Z ]*PRIVATE KEY-----",
      message = "Private key material detected"
    ),
    list(
      pattern = "\\b(AKIA|ASIA)[0-9A-Z]{16}\\b|\\bgh[pousr]_[A-Za-z0-9]{36,}\\b|\\bsk-ant-[A-Za-z0-9_-]{20,}|\\bAIza[0-9A-Za-z_-]{35}\\b",
      message = "Cloud or API access token detected",
      ignore_case = FALSE
    ),
    list(
      pattern = "\\b(postgres(ql)?|mysql|mongodb(\\+srv)?|redis)://[^\\s:/@]+:[^\\s@]+@",
      message = "Database connection string with embedded password detected"
    ),

    # File operations
    list(
      pattern = "\\bunlink\\s*\\(|\\bfile\\.remove\\s*\\(",
      message = "File deletion detected - verify paths are safe"
    ),
    list(
      pattern = "\\bdownload\\.file\\s*\\(",
      message = "File download detected - verify URL is trusted"
    ),

    # Containers
    list(
      pattern = "docker\\s+run[^\\n]*--privileged|\\bnsenter\\b",
      message = "Privileged container command detected"
    )
  )
}

#' Detect Security Concerns in Diff
#'
#' Scans the lines a diff adds for potential security issues relevant to R and
#' Shiny code.
#'
#' @param diff_text Character string of diff content
#' @param files Character vector of changed files
#' @return Character vector of concern messages
#' @noRd
detect_security_concerns <- function(diff_text, files) {
  concerns <- character()
  code <- added_lines(diff_text)

  for (check in security_patterns()) {
    if (grepl(check$pattern, code, ignore.case = check$ignore_case %||% TRUE, perl = TRUE)) {
      concerns <- c(concerns, check$message)
    }
  }

  # Check for sensitive file modifications
  for (file in files[is_sensitive_file(files)]) {
    concerns <- c(concerns, sprintf("Sensitive file modified: %s", file))
  }

  unique(concerns)
}

#' Is this a file that usually holds credentials?
#' @noRd
is_sensitive_file <- function(files) {
  patterns <- c(
    "(^|/)\\.env(\\.|$)", "\\.Renviron$", "credentials", "secrets?(\\.|$|/)",
    "\\.pem$", "\\.key$", "\\.p12$", "\\.pfx$", "(^|/)id_(rsa|dsa|ecdsa|ed25519)$"
  )
  vapply(files, function(file) {
    any(vapply(patterns, grepl, logical(1), x = file, ignore.case = TRUE))
  }, logical(1), USE.NAMES = FALSE)
}

#' Withhold the contents of sensitive files from a diff
#'
#' Files such as `.env` hold little but secrets, in formats too loose to mask
#' reliably. Their part of the diff is replaced by a one-line note, so the
#' model knows the file changed without seeing what is in it.
#' @noRd
withhold_sensitive_files <- function(diff_text) {
  lines <- strsplit(diff_text, "\n", fixed = TRUE)[[1]]
  starts <- grep("^diff --git ", lines)
  if (length(starts) == 0) {
    return(diff_text)
  }

  ends <- c(starts[-1] - 1, length(lines))
  keep <- rep(TRUE, length(lines))
  for (i in seq_along(starts)) {
    file <- sub("^diff --git a/.* b/", "", lines[starts[i]])
    if (is_sensitive_file(file) && ends[i] > starts[i]) {
      keep[(starts[i] + 1):ends[i]] <- FALSE
      lines[starts[i]] <- paste0(
        lines[starts[i]],
        "\n[contents withheld by counselor: this file usually holds credentials]"
      )
    }
  }
  paste(lines[keep], collapse = "\n")
}

#' Format Diff for LLM Review
#'
#' Creates a structured representation of the diff suitable for LLM context.
#' Secrets are masked with [sanitize_code_for_review()] first, so credentials
#' in a diff are not sent to the model.
#'
#' @param diff_info List returned by get_staged_diff()
#' @param max_chars Diffs longer than this are truncated.
#' @return Character string formatted for LLM review
#' @noRd
format_diff_for_review <- function(diff_info, max_chars = 40000) {
  if (length(diff_info$files) == 0) {
    return("No staged changes.")
  }

  concerns <- diff_info$concerns
  diff_text <- sanitize_code_for_review(withhold_sensitive_files(diff_info$diff_text))

  # Truncate very long diffs, and say so: a partial review must not pass for a
  # full one.
  total_chars <- nchar(diff_text)
  if (total_chars > max_chars) {
    diff_text <- paste0(
      substr(diff_text, 1, max_chars),
      "\n\n... [diff truncated, ", total_chars - max_chars, " more characters]"
    )
    concerns <- c(
      concerns,
      sprintf(
        "Diff truncated: only the first %d of %d characters are shown below. Tell the developer this review is partial.",
        max_chars, total_chars
      )
    )
  }

  concern_text <- if (length(concerns) > 0) {
    paste("CONCERNS DETECTED:", paste("-", concerns, collapse = "\n"), sep = "\n")
  } else {
    "No security concerns detected."
  }

  paste0(
    "SUMMARY:\n", diff_info$summary, "\n\n",
    concern_text, "\n\n",
    "FULL DIFF:\n```\n", diff_text, "\n```"
  )
}
