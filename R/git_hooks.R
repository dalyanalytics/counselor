#' Git Hook Management
#'
#' Functions for installing and managing git hooks that trigger code reviews.
#'
#' @name git-hooks
#' @keywords internal
NULL

#' Locate a repository's hooks directory
#'
#' Asks git, so that worktrees, submodules and `core.hooksPath` are respected.
#' @noRd
hooks_dir <- function(path, for_install = FALSE) {
  path <- normalizePath(path, mustWork = TRUE)

  if (!is_git_repo(path)) {
    cli::cli_abort(c(
      "Not a git repository: {.path {path}}",
      "i" = "Run {.code git init} first to create a repository."
    ))
  }

  # --git-path answers relative to the directory git ran in, which for a
  # subdirectory is not the repository root, so resolve it from there.
  dir <- git_run(c("rev-parse", "--git-path", "hooks"), path)
  if (!grepl("^(/|[A-Za-z]:|~)", dir)) {
    dir <- file.path(path, dir)
  }
  dir <- normalizePath(dir, mustWork = FALSE)

  # core.hooksPath can point at a directory shared by every repository on the
  # machine. Installing there would put the review on all of them.
  if (for_install) {
    # Compare with one separator and, on Windows, without regard to case:
    # git answers with forward slashes there and normalizePath() does not.
    comparable <- function(p) {
      p <- sub("/+$", "", normalizePath(p, winslash = "/", mustWork = FALSE))
      if (.Platform$OS.type == "windows") tolower(p) else p
    }
    inside <- function(parent) {
      startsWith(paste0(comparable(dir), "/"), paste0(comparable(parent), "/"))
    }
    common <- git_run(c("rev-parse", "--git-common-dir"), path)
    if (!grepl("^(/|[A-Za-z]:|~)", common)) {
      common <- file.path(path, common)
    }
    top <- git_run(c("rev-parse", "--show-toplevel"), path)
    if (!inside(common) && !inside(top)) {
      cli::cli_abort(c(
        "This repository's hooks live outside it, in {.path {dir}}.",
        "i" = "git's {.code core.hooksPath} setting points there, usually for every repository on this machine.",
        "i" = "counselor will not install into a shared hooks directory. Call {.code counselor::run_hook()} from your own hook there instead."
      ))
    }
  }

  dir
}

is_counselor_hook <- function(hook_path) {
  if (!file.exists(hook_path)) {
    return(FALSE)
  }
  lines <- readLines(hook_path, warn = FALSE)
  any(grepl("^# counselor pre-commit hook|counselor::(run_hook|review_commit)\\(", lines))
}

#' Install Git Hooks
#'
#' Installs a git hook that starts a counselor review before each commit. The
#' commit goes ahead only if you approve it during the review.
#'
#' An existing hook that is not counselor's is backed up next to it before
#' being replaced, and [remove_hooks()] can restore it.
#'
#' @param path Path to the git repository, or a vector of paths to install
#'   into several repositories at once. Default is current directory.
#' @param types Character vector of hook types to install. Currently supports
#'   `"pre-commit"`.
#' @param force Logical. If `TRUE`, overwrite existing hooks without backing
#'   them up. If `FALSE` (default), existing hooks are backed up.
#'
#' @return Character vector of installed hook paths, invisibly.
#' @export
#'
#' @examplesIf nzchar(Sys.which("git"))
#' # A throwaway repository
#' repo <- tempfile("repo")
#' dir.create(repo)
#' system2("git", c("-C", repo, "init", "--quiet"))
#'
#' install_hooks(repo)
#' hook_status(repo)
#' remove_hooks(repo)
#'
#' unlink(repo, recursive = TRUE)
install_hooks <- function(path = ".", types = "pre-commit", force = FALSE) {
  installed <- character()

  for (repo in path) {
    hook_dir <- hooks_dir(repo, for_install = TRUE)
    dir.create(hook_dir, showWarnings = FALSE, recursive = TRUE)

    for (hook_type in types) {
      installed <- c(installed, install_single_hook(hook_dir, hook_type, force))
    }
  }

  if (length(installed) > 0) {
    cli::cli_alert_success("Installed {length(installed)} git hook{?s}")
    cli::cli_bullets(setNames(installed, rep("*", length(installed))))
  }

  invisible(installed)
}

#' Install a Single Git Hook
#'
#' @param hook_dir Path to the hooks directory
#' @param hook_type Type of hook (e.g., "pre-commit")
#' @param force Whether to force overwrite
#' @return Path to installed hook
#' @noRd
install_single_hook <- function(hook_dir, hook_type, force) {
  hook_content <- generate_hook_content(hook_type)
  hook_path <- file.path(hook_dir, hook_type)

  # Keep someone else's hook; our own is simply refreshed.
  if (file.exists(hook_path) && !force && !is_counselor_hook(hook_path)) {
    backup_path <- paste0(hook_path, ".backup.", format(Sys.time(), "%Y%m%d%H%M%S"))
    file.copy(hook_path, backup_path)
    cli::cli_alert_info("Backed up existing {hook_type} hook to {.path {basename(backup_path)}}")
  }

  # Binary mode keeps Unix line endings on Windows, where a CRLF would break
  # the script's first line.
  con <- file(hook_path, open = "wb")
  writeLines(hook_content, con, sep = "\n")
  close(con)
  Sys.chmod(hook_path, mode = "0755")

  hook_path
}

#' Generate Hook Script Content
#'
#' @param hook_type Type of hook
#' @return Character vector of hook script lines
#' @noRd
generate_hook_content <- function(hook_type) {
  switch(hook_type,
    "pre-commit" = generate_precommit_hook(),
    cli::cli_abort("Unknown hook type: {.val {hook_type}}")
  )
}

#' Generate Pre-commit Hook Script
#'
#' The script is deliberately thin: the logic lives in [run_hook()], so it
#' improves with the package without reinstalling hooks.
#'
#' @return Character vector of script lines
#' @noRd
generate_precommit_hook <- function() {
  c(
    "#!/usr/bin/env Rscript",
    "",
    "# counselor pre-commit hook",
    "# Starts a voice code review before a commit is allowed.",
    "# Installed by counselor::install_hooks(); remove with counselor::remove_hooks().",
    "# Skip once with: COUNSELOR_SKIP=1 git commit ...",
    "",
    "if (nzchar(Sys.getenv('COUNSELOR_SKIP'))) {",
    "  message('COUNSELOR_SKIP is set, skipping the review.')",
    "  quit(status = 0)",
    "}",
    "",
    "if (!requireNamespace('counselor', quietly = TRUE)) {",
    "  message('The counselor package is not installed in this R library, so the commit could not be reviewed.')",
    "  if (identical(tolower(Sys.getenv('COUNSELOR_ON_ERROR')), 'allow')) quit(status = 0)",
    "  message('The commit was stopped. Install counselor here, or commit without a review:')",
    "  message('  COUNSELOR_SKIP=1 git commit ...')",
    "  quit(status = 1)",
    "}",
    "",
    "quit(status = counselor::run_hook('pre-commit'))"
  )
}

#' Run a Git Hook
#'
#' The entry point the installed git hook calls. It reviews the staged changes
#' with [review_commit()] and turns the outcome into an exit status for git.
#' You do not normally call this yourself.
#'
#' The commit is allowed only when the review ends in an explicit approval, or
#' when there is nothing staged. Rejecting, saying goodbye, or staying silent
#' all block it. If the review cannot run at all (a missing API key, no
#' network, no microphone) the commit is blocked too, unless the
#' `counselor.on_error` option or `COUNSELOR_ON_ERROR` environment variable is
#' `"allow"` (see [counselor_options]).
#'
#' Set the `COUNSELOR_SKIP` environment variable to any value to skip the
#' review for one commit.
#'
#' Unless `RETICULATE_PYTHON` or `RETICULATE_PYTHON_ENV` is set, the hook uses
#' the Python environment that 'reticulate' manages, so that committing from a
#' shell with another virtual environment activated still works.
#'
#' @param type The hook type. Currently only `"pre-commit"`.
#'
#' @return An integer exit status, invisibly: `0` to let the commit proceed,
#'   `1` to stop it.
#' @export
#'
#' @examples
#' # With COUNSELOR_SKIP set, the review is skipped and the commit allowed
#' Sys.setenv(COUNSELOR_SKIP = "1")
#' run_hook()
#' Sys.unsetenv("COUNSELOR_SKIP")
run_hook <- function(type = "pre-commit") {
  type <- match.arg(type)

  if (nzchar(Sys.getenv("COUNSELOR_SKIP"))) {
    message("COUNSELOR_SKIP is set, skipping the review.")
    return(invisible(0L))
  }

  # A commit made from a shell with an activated virtual environment would
  # otherwise run the review in that environment, which lacks the voice
  # packages. Unless Python was chosen explicitly, use reticulate's own.
  if (!nzchar(Sys.getenv("RETICULATE_PYTHON")) && !nzchar(Sys.getenv("RETICULATE_PYTHON_ENV"))) {
    Sys.setenv(RETICULATE_PYTHON = "managed")
  }

  result <- tryCatch(review_commit(), error = function(e) e)

  if (inherits(result, "error")) {
    message("counselor could not run the review: ", conditionMessage(result))
    if (identical(tolower(counselor_option("on_error", "block")), "allow")) {
      message("COUNSELOR_ON_ERROR is 'allow', so the commit proceeds without review.")
      return(invisible(0L))
    }
    message(
      "The commit was stopped because it was not reviewed.\n",
      "To commit without a review: COUNSELOR_SKIP=1 git commit ..."
    )
    return(invisible(1L))
  }

  if (identical(result$status, "no_changes") || isTRUE(result$approved)) {
    return(invisible(0L))
  }

  message(switch(result$status %||% "rejected",
    exited = "Review ended without a decision. Nothing was committed; your changes are still staged.",
    no_response = "No response heard. Nothing was committed; your changes are still staged.",
    max_turns = "The review ran out of turns. Nothing was committed; your changes are still staged.",
    "Commit rejected during review."
  ))
  invisible(1L)
}

#' Remove Git Hooks
#'
#' Removes counselor git hooks from a repository. Hooks that were not installed
#' by counselor are left alone.
#'
#' @param path Path to the git repository, or a vector of paths.
#' @param types Character vector of hook types to remove.
#' @param restore_backup Logical. If `TRUE` and a backup of an earlier hook
#'   exists, restore the most recent one.
#'
#' @return `TRUE`, invisibly.
#' @export
#'
#' @examples
#' \dontrun{
#' # Remove hooks from the current repository
#' remove_hooks()
#'
#' # Remove and restore the hook that was there before
#' remove_hooks(restore_backup = TRUE)
#' }
remove_hooks <- function(path = ".", types = "pre-commit", restore_backup = FALSE) {
  for (repo in path) {
    hook_dir <- hooks_dir(repo)

    for (hook_type in types) {
      hook_path <- file.path(hook_dir, hook_type)

      if (!file.exists(hook_path)) {
        cli::cli_alert_info("No {hook_type} hook found")
        next
      }

      if (!is_counselor_hook(hook_path)) {
        cli::cli_alert_warning("{hook_type} hook doesn't appear to be from counselor, skipping")
        next
      }

      file.remove(hook_path)
      cli::cli_alert_success("Removed {hook_type} hook")

      # Companion file written by counselor 0.1.0 on Windows
      bat_path <- paste0(hook_path, ".bat")
      if (file.exists(bat_path)) {
        file.remove(bat_path)
      }

      if (restore_backup) {
        backups <- list.files(
          hook_dir,
          pattern = paste0("^", hook_type, "\\.backup\\."),
          full.names = TRUE
        )
        if (length(backups) > 0) {
          newest <- backups[order(file.info(backups)$mtime, decreasing = TRUE)[1]]
          file.copy(newest, hook_path)
          Sys.chmod(hook_path, mode = "0755")
          cli::cli_alert_info("Restored backup: {.path {basename(newest)}}")
        }
      }
    }
  }

  invisible(TRUE)
}

#' Check Hook Status
#'
#' Reports on the status of counselor hooks in a repository.
#'
#' @param path Path to the git repository.
#'
#' @return A data frame, invisibly, with one row per hook type and columns
#'   `hook`, `installed`, `counselor` (is it counselor's hook?) and
#'   `executable`.
#' @export
#'
#' @examples
#' \dontrun{
#' hook_status()
#' }
hook_status <- function(path = ".") {
  hook_dir <- hooks_dir(path)
  hook_types <- c("pre-commit", "pre-push", "commit-msg")

  status <- lapply(hook_types, function(hook_type) {
    hook_path <- file.path(hook_dir, hook_type)
    installed <- file.exists(hook_path)

    data.frame(
      hook = hook_type,
      installed = installed,
      counselor = installed && is_counselor_hook(hook_path),
      executable = installed && file.access(hook_path, 1) == 0,
      stringsAsFactors = FALSE
    )
  })

  result <- do.call(rbind, status)

  cli::cli_h3("Git Hook Status")
  for (i in seq_len(nrow(result))) {
    row <- result[i, ]
    if (!row$installed) {
      cli::cli_bullets(c(" " = "{row$hook}: not installed"))
    } else if (row$counselor) {
      cli::cli_bullets(c("v" = "{row$hook}: counselor hook installed"))
    } else {
      cli::cli_bullets(c("!" = "{row$hook}: other hook present"))
    }
  }

  invisible(result)
}
