# A throwaway git repository for tests. Removed when the calling test ends.
local_repo <- function(env = parent.frame()) {
  testthat::skip_if(!nzchar(Sys.which("git")), "git is not available")

  repo <- withr::local_tempdir("counselor-repo", .local_envir = env)
  git <- function(...) {
    args <- vapply(c("-C", repo, ...), counselor:::quote_arg, character(1))
    out <- suppressWarnings(system2("git", args, stdout = TRUE, stderr = TRUE))
    if (!is.null(attr(out, "status"))) stop(paste(out, collapse = "\n"))
    invisible(out)
  }
  git("init", "--quiet")
  git("config", "user.email", "test@example.com")
  git("config", "user.name", "Test")
  git("config", "commit.gpgsign", "false")
  # A global core.hooksPath would send hooks somewhere else
  git("config", "core.hooksPath", ".git/hooks")

  list(path = repo, git = git)
}

stage_file <- function(repo, name, lines) {
  writeLines(lines, file.path(repo$path, name))
  repo$git("add", name)
}

# A stand-in for an ellmer chat
fake_chat <- function(reply = "Here is what I see.") {
  asked <- character()
  list(
    chat = function(message, echo = FALSE) {
      asked <<- c(asked, message)
      reply
    },
    asked = function() asked
  )
}
