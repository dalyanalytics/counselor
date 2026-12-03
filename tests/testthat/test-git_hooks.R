# Tests for hook installation and the hook entry point

test_that("install_hooks writes an executable counselor hook", {
  repo <- local_repo()

  installed <- suppressMessages(install_hooks(repo$path))
  hook <- file.path(repo$path, ".git", "hooks", "pre-commit")

  expect_equal(normalizePath(installed), normalizePath(hook))
  expect_true(file.exists(hook))
  expect_match(readLines(hook)[1], "^#!/usr/bin/env Rscript")
  expect_true(any(grepl("counselor::run_hook", readLines(hook), fixed = TRUE)))
  skip_on_os("windows")
  expect_equal(unname(file.access(hook, 1)), 0)
})

test_that("the generated hook is valid R", {
  expect_silent(parse(text = counselor:::generate_precommit_hook()))
  expect_error(counselor:::generate_hook_content("post-merge"), "Unknown hook type")
})

test_that("install_hooks backs up someone else's hook and remove_hooks restores it", {
  repo <- local_repo()
  hook <- file.path(repo$path, ".git", "hooks", "pre-commit")
  writeLines(c("#!/bin/sh", "echo lint"), hook)

  suppressMessages(install_hooks(repo$path))
  backups <- list.files(dirname(hook), pattern = "^pre-commit\\.backup\\.")
  expect_length(backups, 1)

  # Reinstalling over our own hook does not pile up backups
  suppressMessages(install_hooks(repo$path))
  expect_length(list.files(dirname(hook), pattern = "^pre-commit\\.backup\\."), 1)

  suppressMessages(remove_hooks(repo$path, restore_backup = TRUE))
  expect_equal(readLines(hook), c("#!/bin/sh", "echo lint"))
})

test_that("remove_hooks leaves hooks it did not install", {
  repo <- local_repo()
  hook <- file.path(repo$path, ".git", "hooks", "pre-commit")
  writeLines(c("#!/bin/sh", "echo lint"), hook)

  expect_message(remove_hooks(repo$path), "doesn't appear to be from")
  expect_true(file.exists(hook))
})

test_that("remove_hooks removes a counselor hook", {
  repo <- local_repo()
  suppressMessages(install_hooks(repo$path))
  suppressMessages(remove_hooks(repo$path))
  expect_false(file.exists(file.path(repo$path, ".git", "hooks", "pre-commit")))
  expect_message(remove_hooks(repo$path), "No pre-commit hook found")
})

test_that("install_hooks accepts several repositories and works from a subdirectory", {
  one <- local_repo()
  two <- local_repo()
  dir.create(file.path(two$path, "R"))

  installed <- suppressMessages(install_hooks(c(one$path, file.path(two$path, "R"))))

  expect_length(installed, 2)
  expect_true(file.exists(file.path(one$path, ".git", "hooks", "pre-commit")))
  expect_true(file.exists(file.path(two$path, ".git", "hooks", "pre-commit")))
})

test_that("install_hooks refuses a directory that is not a repository", {
  skip_if(!nzchar(Sys.which("git")), "git is not available")
  expect_error(install_hooks(withr::local_tempdir()), "Not a git repository")
})

test_that("hook_status reports what is installed", {
  repo <- local_repo()
  writeLines(c("#!/bin/sh", "exit 0"), file.path(repo$path, ".git", "hooks", "pre-push"))

  before <- suppressMessages(hook_status(repo$path))
  expect_equal(before$hook, c("pre-commit", "pre-push", "commit-msg"))
  expect_equal(before$installed, c(FALSE, TRUE, FALSE))
  expect_equal(before$counselor, c(FALSE, FALSE, FALSE))

  suppressMessages(install_hooks(repo$path))
  after <- suppressMessages(hook_status(repo$path))
  expect_equal(after$counselor, c(TRUE, FALSE, FALSE))
})

# run_hook(): the exit status git acts on

local_review <- function(result, env = parent.frame()) {
  local_mocked_bindings(
    review_commit = function(...) if (inherits(result, "condition")) stop(result) else result,
    .env = env
  )
}

test_that("run_hook lets a commit through only when approved or nothing is staged", {
  local_review(list(approved = TRUE, status = "approved"))
  expect_equal(run_hook(), 0L)

  local_review(list(approved = NULL, status = "no_changes"))
  expect_equal(run_hook(), 0L)
})

test_that("run_hook blocks rejection, goodbye, silence and running out of turns", {
  local_review(list(approved = FALSE, status = "rejected"))
  expect_message(expect_equal(run_hook(), 1L), "rejected")

  local_review(list(approved = FALSE, status = "exited"))
  expect_message(expect_equal(run_hook(), 1L), "Nothing was committed")

  local_review(list(approved = FALSE, status = "no_response"))
  expect_message(expect_equal(run_hook(), 1L), "No response")

  local_review(list(approved = FALSE, status = "max_turns"))
  expect_message(expect_equal(run_hook(), 1L), "ran out of turns")
})

test_that("run_hook never treats a missing decision as approval", {
  # What counselor 0.1.0 returned when the developer said goodbye
  local_review(list(approved = NULL, exited = TRUE))
  expect_equal(suppressMessages(run_hook()), 1L)
})

test_that("run_hook blocks by default when the review cannot run", {
  local_review(simpleError("Missing API keys"))
  expect_message(status <- run_hook(), "could not run the review: Missing API keys")
  expect_equal(status, 1L)
})

test_that("run_hook can be told to allow commits when the review cannot run", {
  local_review(simpleError("no microphone"))

  withr::local_envvar(COUNSELOR_ON_ERROR = "allow")
  expect_equal(suppressMessages(run_hook()), 0L)

  withr::local_envvar(COUNSELOR_ON_ERROR = NA)
  withr::local_options(counselor.on_error = "allow")
  expect_equal(suppressMessages(run_hook()), 0L)
})

test_that("COUNSELOR_SKIP skips the review", {
  local_review(simpleError("should not be called"))
  withr::local_envvar(COUNSELOR_SKIP = "1")
  expect_message(expect_equal(run_hook(), 0L), "skipping the review")
})

test_that("the installed hook stops a real commit that is not approved", {
  skip_on_cran()
  skip_on_os("windows")
  skip_if(!nzchar(Sys.which("Rscript")), "Rscript is not on the PATH")
  # The hook runs in its own R process, which needs this version installed
  installed <- suppressWarnings(system2(
    "Rscript",
    c("-e", shQuote("cat('run_hook' %in% getNamespaceExports('counselor'))")),
    stdout = TRUE, stderr = FALSE
  ))
  skip_if_not(identical(installed, "TRUE"), "this version of counselor is not installed")

  repo <- local_repo()
  suppressMessages(install_hooks(repo$path))
  stage_file(repo, "app.R", "x <- 1")

  # No API keys: the review cannot run, so the commit must not happen. The
  # hook's R process must not pick keys up from the user's own .Renviron.
  withr::local_envvar(
    ANTHROPIC_API_KEY = "", DEEPGRAM_API_KEY = "", CARTESIA_API_KEY = "",
    R_ENVIRON_USER = withr::local_tempfile()
  )
  expect_error(repo$git("commit", "--quiet", "-m", "should be blocked"), "not reviewed")
  expect_error(repo$git("rev-parse", "HEAD"))

  withr::local_envvar(COUNSELOR_SKIP = "1")
  repo$git("commit", "--quiet", "-m", "skipped review")
  expect_length(repo$git("rev-parse", "HEAD"), 1)
})

test_that("install_hooks refuses a hooks directory shared between repositories", {
  repo <- local_repo()
  shared <- withr::local_tempdir("shared-hooks")
  existing <- file.path(shared, "pre-commit")
  writeLines(c("#!/bin/sh", "echo everyone"), existing)
  repo$git("config", "core.hooksPath", shared)

  expect_error(install_hooks(repo$path), "will not install into a shared hooks directory")
  expect_equal(readLines(existing), c("#!/bin/sh", "echo everyone"))
})

test_that("a hook that only mentions counselor is not taken for counselor's", {
  repo <- local_repo()
  hook <- file.path(repo$path, ".git", "hooks", "pre-commit")
  writeLines(c("#!/bin/sh", "# ask the school counselor", "echo lint"), hook)

  expect_message(remove_hooks(repo$path), "doesn't appear to be from")
  suppressMessages(install_hooks(repo$path))
  expect_length(list.files(dirname(hook), pattern = "^pre-commit\\.backup\\."), 1)
})

test_that("the hook script blocks when counselor cannot be loaded", {
  script <- paste(counselor:::generate_precommit_hook(), collapse = "\n")
  expect_match(script, "quit(status = 1)", fixed = TRUE)
  # The only unconditional exits with status 0 are the explicit skips
  expect_match(script, "COUNSELOR_SKIP", fixed = TRUE)
  expect_match(script, "COUNSELOR_ON_ERROR", fixed = TRUE)
})

test_that("the hook is written with Unix line endings", {
  repo <- local_repo()
  suppressMessages(install_hooks(repo$path))
  hook <- file.path(repo$path, ".git", "hooks", "pre-commit")
  bytes <- readBin(hook, "raw", file.size(hook))
  expect_false(any(bytes == as.raw(13)))
})
