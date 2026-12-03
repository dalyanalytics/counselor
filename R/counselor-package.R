#' @keywords internal
"_PACKAGE"

## usethis namespace: start
#' @importFrom stats setNames
## usethis namespace: end
NULL

# Package environment for caching the Python voice module
pkg_env <- new.env(parent = emptyenv())

# Null coalescing operator (base R only has this from 4.4.0)
`%||%` <- function(x, y) if (is.null(x)) y else x

#' Package Options
#'
#' counselor reads these options, each with an environment variable fallback
#' so that they can also be set for the git hook, which runs in its own R
#' process.
#'
#' | Option | Environment variable | Default | Purpose |
#' |---|---|---|---|
#' | `counselor.model` | `COUNSELOR_MODEL` | `"claude-sonnet-5-5"` | Claude model used for the review conversation |
#' | `counselor.effort` | `COUNSELOR_EFFORT` | `"low"` | How much the model thinks before each reply (`"low"`, `"medium"`, `"high"`); lower is faster |
#' | `counselor.tts` | `COUNSELOR_TTS` | `"cartesia"` | Text-to-speech provider: `"cartesia"` or `"deepgram"` |
#' | `counselor.voice_id` | `COUNSELOR_VOICE_ID` | provider default | Voice used for speech; see [counselor_voices()] |
#' | `counselor.on_error` | `COUNSELOR_ON_ERROR` | `"block"` | What the git hook does when a review cannot run: `"block"` or `"allow"` |
#' | `counselor.data_dir` | `COUNSELOR_DATA_DIR` | `tools::R_user_dir("counselor", "data")` | Where session and security logs are written |
#' | `counselor.log_keep_months` | | `12` | Logs older than this are removed when a new session is logged |
#'
#' Setting `counselor.tts` to `"deepgram"` uses Deepgram for both speech-to-text
#' and text-to-speech, so no Cartesia key is needed.
#'
#' @examples
#' # Use Deepgram for both directions and a different Claude model
#' old <- options(counselor.tts = "deepgram", counselor.model = "claude-haiku-5-5")
#' options(old)
#'
#' @name counselor_options
#' @aliases counselor-options
NULL

#' Read a counselor option with an environment variable fallback
#' @noRd
counselor_option <- function(name, default = NULL) {
  value <- getOption(paste0("counselor.", name))
  if (!is.null(value)) {
    return(value)
  }
  env <- Sys.getenv(paste0("COUNSELOR_", toupper(name)), unset = "")
  if (nzchar(env)) env else default
}

#' Directory for counselor's own files
#' @noRd
counselor_dir <- function(...) {
  base <- counselor_option("data_dir", tools::R_user_dir("counselor", "data"))
  file.path(base, ...)
}

# Wrapped so that tests can stand in for an interactive session
is_interactive <- function() interactive()

default_model <- function() {
  counselor_option("model", "claude-sonnet-5-5")
}

tts_provider <- function() {
  provider <- tolower(counselor_option("tts", "cartesia"))
  if (!provider %in% c("cartesia", "deepgram")) {
    cli::cli_abort(c(
      "Unknown text-to-speech provider {.val {provider}}.",
      "i" = "Set {.code options(counselor.tts = )} to {.val cartesia} or {.val deepgram}."
    ))
  }
  provider
}

#' Services whose API keys are needed
#' @noRd
required_services <- function(voice = TRUE, llm = TRUE) {
  c(
    if (llm) "anthropic",
    if (voice) "deepgram",
    if (voice && tts_provider() == "cartesia") "cartesia"
  )
}
