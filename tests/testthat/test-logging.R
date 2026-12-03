# Tests for session logging and cost tracking

local_data_dir <- function(env = parent.frame()) {
  dir <- withr::local_tempdir("counselor-data", .local_envir = env)
  withr::local_options(counselor.data_dir = dir, .local_envir = env)
  dir
}

session_result <- function(status = "approved") {
  list(
    approved = status == "approved",
    status = status,
    transcript = list(
      list(role = "assistant", content = "I see one file."),
      list(role = "user", content = 'my password = "hunter2" is in there'),
      list(role = "user", content = "approve")
    )
  )
}

diff_info <- list(
  files = c("R/app.R", "README.md"),
  stats = list(lines_added = 12, lines_removed = 3, files_changed = 2),
  concerns = "Use of eval() detected - potential code injection risk"
)

test_that("logs go to the configured data directory", {
  dir <- local_data_dir()
  expect_equal(counselor:::get_log_dir(), file.path(dir, "logs"))

  withr::local_options(counselor.data_dir = NULL)
  withr::local_envvar(COUNSELOR_DATA_DIR = file.path(dir, "from-env"))
  expect_equal(counselor:::get_log_dir(), file.path(dir, "from-env", "logs"))

  withr::local_envvar(COUNSELOR_DATA_DIR = NA)
  expect_equal(counselor:::get_log_dir(), file.path(tools::R_user_dir("counselor", "data"), "logs"))
})

test_that("a logged session can be read back", {
  local_data_dir()

  file <- counselor:::log_session(NULL, session_result(), diff_info, path = tempdir())
  expect_true(file.exists(file))
  expect_length(readLines(file), 1)

  counselor:::log_session(NULL, session_result("exited"), diff_info, path = tempdir())
  logs <- read_logs()

  expect_equal(nrow(logs), 2)
  expect_setequal(logs$status, c("approved", "exited"))
  expect_equal(sum(logs$approved), 1)
  expect_equal(logs$files_changed, c(2L, 2L))
  expect_equal(logs$lines_added, c(12L, 12L))
  expect_equal(logs$concerns, c(1L, 1L))
  expect_equal(logs$project, rep(basename(tempdir()), 2))
})

test_that("secrets spoken during a review are masked in the log", {
  local_data_dir()
  file <- counselor:::log_session(NULL, session_result(), diff_info)
  expect_false(any(grepl("hunter2", readLines(file))))
})

test_that("read_logs filters by project and copes with no or bad logs", {
  dir <- local_data_dir()
  expect_message(logs <- read_logs(), "No log files found")
  expect_equal(nrow(logs), 0)

  counselor:::log_session(NULL, session_result(), diff_info, path = tempdir())
  log_file <- list.files(file.path(dir, "logs"), full.names = TRUE)
  cat("this is not json\n\n", file = log_file, append = TRUE)

  expect_equal(nrow(read_logs()), 1)
  expect_equal(nrow(read_logs(project = "some-other-project")), 0)
})

test_that("cost_summary totals sessions", {
  local_data_dir()
  expect_message(expect_null(cost_summary()), "No sessions logged yet")

  counselor:::log_session(NULL, session_result(), diff_info)
  counselor:::log_session(NULL, session_result("rejected"), diff_info)

  summary <- suppressMessages(cost_summary())
  expect_equal(summary$total_sessions, 2)
  expect_equal(summary$approved_sessions, 1)
  expect_equal(summary$rejected_sessions, 1)
  expect_equal(summary$total_files_reviewed, 4)
})

test_that("clear_old_logs removes only logs past the cutoff", {
  dir <- local_data_dir()
  log_dir <- file.path(dir, "logs")
  dir.create(log_dir, recursive = TRUE)
  old <- file.path(log_dir, "2001-01.jsonl")
  current <- file.path(log_dir, format(Sys.Date(), "%Y-%m.jsonl"))
  other <- file.path(log_dir, "notes.txt")
  file.create(old, current, other)

  expect_equal(suppressMessages(clear_old_logs(keep_months = 6)), 1L)
  expect_false(file.exists(old))
  expect_true(file.exists(current))
  expect_true(file.exists(other))
  expect_equal(clear_old_logs(), 0L)
})

test_that("logging a session prunes logs past the retention window", {
  dir <- local_data_dir()
  log_dir <- file.path(dir, "logs")
  dir.create(log_dir, recursive = TRUE)
  old <- file.path(log_dir, "2001-01.jsonl")
  file.create(old)

  withr::local_options(counselor.log_keep_months = Inf)
  counselor:::log_session(NULL, session_result(), diff_info)
  expect_true(file.exists(old))

  withr::local_options(counselor.log_keep_months = 12)
  counselor:::log_session(NULL, session_result(), diff_info)
  expect_false(file.exists(old))
})

test_that("extract_cost reads usage from an ellmer chat", {
  chat <- list(
    get_tokens = function() data.frame(input = c(1000, 2000), output = c(100, 200), cached_input = c(0, 500)),
    get_cost = function() structure(0.0123, class = "ellmer_dollars"),
    get_model = function() "claude-sonnet-5-5",
    get_turns = function() list(1, 2, 3, 4)
  )

  cost <- counselor:::extract_cost(chat)
  expect_equal(cost$input_tokens, 3500)
  expect_equal(cost$output_tokens, 300)
  expect_equal(cost$cost_usd, 0.0123)
  expect_equal(counselor:::count_turns(chat), 4L)
})

test_that("extract_cost estimates the cost when ellmer cannot price the model", {
  chat <- list(
    get_tokens = function() data.frame(input = 1e6, output = 1e5, cached_input = 0),
    get_cost = function() NA_real_,
    get_model = function() "claude-sonnet-5-5"
  )
  expect_equal(counselor:::extract_cost(chat)$cost_usd, 3)

  chat$get_model <- function() "some-future-model"
  expect_true(is.na(counselor:::extract_cost(chat)$cost_usd))
})

test_that("extract_cost and count_turns are safe without a usable chat", {
  expect_equal(counselor:::extract_cost(NULL)$cost_usd, 0)
  expect_equal(counselor:::extract_cost(list())$input_tokens, 0)
  expect_equal(counselor:::count_turns(NULL), 0L)
  expect_equal(counselor:::count_turns(list()), 0L)
})
