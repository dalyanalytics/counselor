#' Python Environment Setup
#'
#' Functions for managing Python dependencies required by counselor.
#'
#' @name python-setup
#' @keywords internal
NULL

python_packages <- function() {
  "pipecat-ai[cartesia,deepgram,local,silero]>=1.3"
}

.onLoad <- function(libname, pkgname) {
  # Declare Python dependencies. Nothing is installed or initialized here:
  # reticulate provisions them the first time Python is actually used.
  reticulate::py_require(python_packages(), python_version = ">=3.11")
}

#' Check Python Dependencies
#'
#' Verifies that the Python packages behind the voice features can be imported.
#' The first call initializes Python, which may download the packages into an
#' environment managed by 'reticulate'.
#'
#' @return `TRUE`, invisibly, if all dependencies are available. Otherwise an
#'   error describing what is missing.
#' @export
#'
#' @examples
#' \dontrun{
#' # Initializes Python and may download packages
#' ensure_python()
#' }
ensure_python <- function() {
  required <- c("pipecat", "pyaudio", "deepgram")
  missing <- required[!vapply(required, reticulate::py_module_available, logical(1))]

  if (length(missing) > 0) {
    python <- tryCatch(reticulate::py_config()$python, error = function(e) "unknown")
    cli::cli_abort(c(
      "Missing Python dependencies: {.pkg {missing}}",
      "i" = "reticulate is using {.path {python}}.",
      "i" = "{.pkg pyaudio} needs the PortAudio library first (macOS: {.code brew install portaudio}).",
      "i" = "If that is not the Python you expected (an activated virtual environment takes
             priority), set {.envvar RETICULATE_PYTHON} to {.val managed} in {.file ~/.Renviron}
             and restart R so that reticulate manages a dedicated environment.",
      "i" = "If you manage your own environment, install {.val {python_packages()}} into it."
    ))
  }

  invisible(TRUE)
}

api_key_vars <- function() {
  c(
    anthropic = "ANTHROPIC_API_KEY",
    deepgram = "DEEPGRAM_API_KEY",
    cartesia = "CARTESIA_API_KEY"
  )
}

#' Check API Keys
#'
#' Verifies that the API keys for the given services are set as environment
#' variables. See [api_key_status()] for a report that does not raise an error.
#'
#' @param services Character vector of services to check. Options:
#'   `"anthropic"`, `"deepgram"`, `"cartesia"`. By default, the services needed
#'   for a voice review with the current text-to-speech provider (see
#'   [counselor_options]).
#' @return `TRUE`, invisibly, if all keys are present. Otherwise an error naming
#'   the missing environment variables.
#' @export
#'
#' @examples
#' # No services to check, so this always passes
#' check_api_keys(character())
#'
#' # Errors unless ANTHROPIC_API_KEY is set
#' try(check_api_keys("anthropic"))
check_api_keys <- function(services = NULL) {
  services <- services %||% required_services()
  vars <- api_key_vars()[intersect(services, names(api_key_vars()))]
  missing <- vars[!nzchar(Sys.getenv(vars))]

  if (length(missing) > 0) {
    cli::cli_abort(c(
      "Missing API keys: {.envvar {missing}}",
      "i" = "Run {.run counselor::counselor_setup()} to configure them.",
      "i" = "Or set them in your {.file .Renviron} file or shell."
    ))
  }

  invisible(TRUE)
}
