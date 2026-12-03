# Tests for git utilities
# Tests for pure helper functions and security concern detection

test_that("calculate_diff_stats counts additions and deletions", {
  diff_text <- "--- a/file.R
+++ b/file.R
@@ -1,3 +1,4 @@
 unchanged line
+added line 1
+added line 2
-removed line"

  stats <- counselor:::calculate_diff_stats(diff_text)
  expect_equal(stats$lines_added, 2)
  expect_equal(stats$lines_removed, 1)
})

test_that("calculate_diff_stats handles empty diff", {
  stats <- counselor:::calculate_diff_stats("")
  expect_equal(stats$lines_added, 0)
  expect_equal(stats$lines_removed, 0)
})

test_that("calculate_diff_stats ignores file headers", {
  # File headers start with --- or +++ and should not be counted
  diff_text <- "--- a/file.R
+++ b/file.R
@@ -1,3 +1,3 @@
 context
+real addition
-real deletion"

  stats <- counselor:::calculate_diff_stats(diff_text)
  expect_equal(stats$lines_added, 1)  # Only the real addition
  expect_equal(stats$lines_removed, 1)  # Only the real deletion
})

test_that("build_diff_summary creates readable summary", {
  files <- c("R/app.R", "R/utils.R", "tests/test-app.R")
  stats <- list(lines_added = 50, lines_removed = 10, files_changed = 3)

  summary <- counselor:::build_diff_summary(files, stats)

  expect_true(grepl("3 file", summary))
  expect_true(grepl("\\+50", summary))
  expect_true(grepl("-10", summary))
  expect_true(grepl("R/app.R", summary))
})

test_that("build_diff_summary handles single file", {
  files <- c("README.md")
  stats <- list(lines_added = 5, lines_removed = 0, files_changed = 1)

  summary <- counselor:::build_diff_summary(files, stats)

  expect_true(grepl("1 file", summary))
})

test_that("detect_security_concerns finds eval() usage", {
  diff_text <- "+  result <- eval(parse(text = user_input))"
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  expect_true(any(grepl("eval", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns finds parse() usage", {
  diff_text <- "+  expr <- parse(text = input)"
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  expect_true(any(grepl("parse", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns finds system() usage", {
  diff_text <- "+  system(paste('ls', user_dir))"
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  expect_true(any(grepl("System command", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns finds SQL injection risks", {
  # The pattern detects dbSendQuery/dbExecute with paste
  diff_text <- '+  dbSendQuery(con, paste("SELECT * FROM", table_name))'
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  # Should detect SQL concatenation
  expect_true(length(concerns) > 0)
  expect_true(any(grepl("SQL|Database", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns finds Shiny renderUI", {
  diff_text <- "+  output$dynamic <- renderUI({ HTML(user_content) })"
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  expect_true(any(grepl("Dynamic UI|renderUI", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns finds hardcoded credentials", {
  diff_text <- '+api_key = "sk-1234567890abcdef"'
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  expect_true(any(grepl("credential", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns finds file deletion", {
  diff_text <- "+  unlink(temp_file)"
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  expect_true(any(grepl("File deletion", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns finds download.file", {
  diff_text <- '+  download.file("http://example.com/data.csv", "data.csv")'
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  expect_true(any(grepl("download", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns flags sensitive files", {
  diff_text <- "+ some change"
  files <- c(".env", "config/secrets.yml", "credentials.json")
  concerns <- counselor:::detect_security_concerns(diff_text, files)

  expect_true(any(grepl("\\.env", concerns)))
  expect_true(any(grepl("secrets", concerns, ignore.case = TRUE)))
  expect_true(any(grepl("credentials", concerns, ignore.case = TRUE)))
})

test_that("detect_security_concerns flags key files", {
  diff_text <- "+ some change"
  files <- c("server.pem", "private.key")
  concerns <- counselor:::detect_security_concerns(diff_text, files)

  expect_true(any(grepl("\\.pem", concerns)))
  expect_true(any(grepl("\\.key", concerns)))
})

test_that("detect_security_concerns returns empty for safe code", {
  diff_text <- "+  x <- 1 + 2
+  y <- mean(c(1, 2, 3))
+  print(y)"
  files <- c("R/math.R")
  concerns <- counselor:::detect_security_concerns(diff_text, files)

  expect_equal(length(concerns), 0)
})

test_that("detect_security_concerns deduplicates concerns", {
  # Multiple eval() uses should only show one concern
  diff_text <- "+  eval(a)
+  eval(b)
+  eval(c)"
  concerns <- counselor:::detect_security_concerns(diff_text, character())

  eval_concerns <- concerns[grepl("eval", concerns, ignore.case = TRUE)]
  expect_equal(length(eval_concerns), 1)
})

test_that("format_diff_for_review handles empty diff", {
  diff_info <- list(
    files = character(),
    summary = "",
    diff_text = "",
    stats = list(lines_added = 0, lines_removed = 0, files_changed = 0),
    concerns = character()
  )

  result <- counselor:::format_diff_for_review(diff_info)
  expect_equal(result, "No staged changes.")
})

test_that("format_diff_for_review includes concerns", {
  diff_info <- list(
    files = c("R/app.R"),
    summary = "1 file changed",
    diff_text = "+ eval(x)",
    stats = list(lines_added = 1, lines_removed = 0, files_changed = 1),
    concerns = c("Use of eval() detected - potential code injection risk")
  )

  result <- counselor:::format_diff_for_review(diff_info)
  expect_true(grepl("CONCERNS DETECTED", result))
  expect_true(grepl("eval", result))
})

test_that("format_diff_for_review truncates long diffs", {
  # Create a diff longer than the 40000 character limit
  long_diff <- paste(rep("+ this is a long line of code\n", 2000), collapse = "")

  diff_info <- list(
    files = c("R/app.R"),
    summary = "1 file changed",
    diff_text = long_diff,
    stats = list(lines_added = 2000, lines_removed = 0, files_changed = 1),
    concerns = character()
  )

  result <- counselor:::format_diff_for_review(diff_info)
  expect_true(grepl("truncated", result))
  # The model is told the review is partial
  expect_true(grepl("review is partial", result))
  expect_lt(nchar(result), 45000)
})

test_that("format_diff_for_review masks secrets before they reach the model", {
  diff_info <- list(
    files = "R/app.R",
    summary = "1 file changed",
    diff_text = '+api_key <- "sk-live-do-not-leak"\n+password = "hunter2"',
    stats = list(lines_added = 2, lines_removed = 0, files_changed = 1),
    concerns = character()
  )

  result <- counselor:::format_diff_for_review(diff_info)
  expect_false(grepl("sk-live-do-not-leak", result))
  expect_false(grepl("hunter2", result))
  expect_true(grepl("REDACTED", result))
})

test_that("detect_security_concerns only looks at added lines of a diff", {
  removing <- "--- a/R/app.R\n+++ b/R/app.R\n@@ -1,2 +1,2 @@\n-result <- eval(parse(text = x))\n+result <- as.numeric(x)"
  expect_length(counselor:::detect_security_concerns(removing, "R/app.R"), 0)

  adding <- "--- a/R/app.R\n+++ b/R/app.R\n@@ -1,2 +1,2 @@\n-result <- as.numeric(x)\n+result <- eval(parse(text = x))"
  expect_true(any(grepl("eval", counselor:::detect_security_concerns(adding, "R/app.R"))))
})

test_that("detect_security_concerns finds tokens, keys and connection strings", {
  concerns <- function(code) counselor:::detect_security_concerns(code, character())

  expect_true(any(grepl("access token", concerns('+key <- "AKIAIOSFODNN7EXAMPLE"'))))
  expect_true(any(grepl("Private key", concerns("+-----BEGIN RSA PRIVATE KEY-----"))))
  expect_true(any(grepl("connection string", concerns('+url <- "postgres://app:s3cret@db/prod"'))))
  expect_true(any(grepl("JavaScript handler", concerns("+session$sendCustomMessage('go', input$name)"))))
  expect_true(any(grepl("container", concerns("+docker run --privileged ubuntu"))))
})

test_that("build_diff_summary handles files without an extension", {
  summary <- counselor:::build_diff_summary(
    c("Makefile", "R/app.R"),
    list(lines_added = 1, lines_removed = 0)
  )
  expect_match(summary, "without extension")
  expect_match(summary, "1 \\.R")
})

# Tests that use a real (temporary) git repository

test_that("get_staged_diff errors outside a git repository", {
  skip_if(!nzchar(Sys.which("git")), "git is not available")
  not_repo <- withr::local_tempdir()
  expect_error(get_staged_diff(not_repo), "Not a git repository")
})

test_that("get_staged_diff reports nothing when nothing is staged", {
  repo <- local_repo()
  result <- get_staged_diff(repo$path)

  expect_length(result$files, 0)
  expect_equal(result$diff_text, "")
  expect_equal(result$stats$files_changed, 0)
})

test_that("get_staged_diff returns staged changes and concerns", {
  repo <- local_repo()
  stage_file(repo, "app.R", c("x <- 1", "result <- eval(parse(text = input))"))
  writeLines("not staged", file.path(repo$path, "untracked.txt"))

  result <- get_staged_diff(repo$path)

  expect_equal(result$files, "app.R")
  expect_equal(result$stats$lines_added, 2)
  expect_equal(result$stats$lines_removed, 0)
  expect_equal(result$stats$files_changed, 1)
  expect_match(result$diff_text, "+x <- 1", fixed = TRUE)
  expect_match(result$summary, "1 file")
  expect_true(any(grepl("eval", result$concerns)))
})

test_that("get_staged_diff handles file names with spaces", {
  repo <- local_repo()
  stage_file(repo, "my notes.md", "hello")

  expect_equal(get_staged_diff(repo$path)$files, "my notes.md")
})

test_that("get_staged_diff reads the index git hands to a hook", {
  # `git commit -a` stages into a temporary index and passes it to the hook in
  # GIT_INDEX_FILE. The review must read that index, not the one on disk.
  repo <- local_repo()
  stage_file(repo, "app.R", "x <- 1")
  repo$git("commit", "--quiet", "-m", "first")
  # A different size, so git cannot take the file for unchanged when both
  # writes land in the same second.
  writeLines(c("x <- 2", "y <- 3"), file.path(repo$path, "app.R"))

  expect_length(get_staged_diff(repo$path)$files, 0)

  temp_index <- file.path(repo$path, ".git", "temp-index")
  file.copy(file.path(repo$path, ".git", "index"), temp_index)
  withr::local_envvar(GIT_INDEX_FILE = temp_index)
  repo$git("add", "app.R")

  result <- get_staged_diff(repo$path)
  expect_equal(result$files, "app.R")
  expect_match(result$diff_text, "+x <- 2", fixed = TRUE)
})

test_that("the contents of credential files are withheld from the review", {
  repo <- local_repo()
  stage_file(repo, ".env", c("STRIPE=whsec_do_not_leak", "PLAIN=also-private"))
  stage_file(repo, "app.R", "x <- 1")

  diff_info <- get_staged_diff(repo$path)
  result <- counselor:::format_diff_for_review(diff_info)

  expect_false(grepl("whsec_do_not_leak", result))
  expect_false(grepl("also-private", result))
  expect_match(result, "contents withheld by counselor")
  expect_match(result, "Sensitive file modified: .env", fixed = TRUE)
  # Other files are still shown
  expect_match(result, "+x <- 1", fixed = TRUE)
})

test_that("is_sensitive_file recognizes credential files but not look-alikes", {
  expect_true(all(counselor:::is_sensitive_file(c(
    ".env", "config/.env.production", ".Renviron", "aws/credentials",
    "secrets.yml", "server.pem", "id_rsa"
  ))))
  expect_false(any(counselor:::is_sensitive_file(c(
    "R/environment.R", "R/app.R", "README.md", "keyboard.R"
  ))))
})

test_that("git warnings are not mistaken for output", {
  repo <- local_repo()
  stage_file(repo, "app.R", "x <- 1")
  withr::local_envvar(GIT_TRACE = "1")

  expect_equal(get_staged_diff(repo$path)$files, "app.R")
})
