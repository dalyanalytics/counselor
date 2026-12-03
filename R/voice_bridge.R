#' Voice Bridge Functions
#'
#' R wrappers for Python voice I/O functionality.
#'
#' @name voice-bridge
#' @keywords internal
NULL

#' Get or Create the Voice I/O Object
#'
#' Returns the cached Python `VoiceIO` object, creating it if the voice or
#' provider changed.
#'
#' @param voice_id Voice ID for text-to-speech.
#' @return A Python `VoiceIO` object.
#' @noRd
get_voice_io <- function(voice_id = NULL) {
  provider <- tts_provider()
  check_api_keys(required_services(llm = FALSE))
  ensure_python()

  voice_id <- voice_id %||% counselor_option("voice_id")
  key <- paste(provider, voice_id %||% "default")

  if (!is.null(pkg_env$voice_io) && identical(pkg_env$voice_key, key)) {
    return(pkg_env$voice_io)
  }

  if (is.null(pkg_env$voice_module)) {
    pkg_env$voice_module <- reticulate::import_from_path(
      "voice_io",
      path = system.file("python", package = "counselor"),
      delay_load = FALSE
    )
  }

  pkg_env$voice_io <- pkg_env$voice_module$create_voice_io(
    deepgram_key = Sys.getenv("DEEPGRAM_API_KEY"),
    cartesia_key = Sys.getenv("CARTESIA_API_KEY"),
    voice_id = voice_id,
    tts_provider = provider
  )
  pkg_env$voice_key <- key

  pkg_env$voice_io
}

#' Listen for Speech
#'
#' Listens on the default microphone and transcribes one spoken turn with
#' 'Deepgram'. Listening ends shortly after you stop talking, so `timeout_secs`
#' only limits how long to wait for you to start.
#'
#' @param timeout_secs Seconds to wait for speech to begin. Default is 15.
#' @param silence_secs Seconds of quiet after speech that end the turn. Raise
#'   this if you are cut off while pausing to think. Default is 1.
#' @param voice_id Optional voice ID, used for subsequent [voice_speak()] calls.
#'
#' @return A character string containing the transcribed speech, or `""` if
#'   nothing was heard.
#' @export
#'
#' @examples
#' \dontrun{
#' # Needs a microphone and a Deepgram API key
#' text <- voice_listen()
#'
#' # Wait longer for speech and tolerate longer pauses
#' text <- voice_listen(timeout_secs = 30, silence_secs = 2)
#' }
voice_listen <- function(timeout_secs = 15, silence_secs = 1, voice_id = NULL) {
  voice_io <- get_voice_io(voice_id)
  transcript <- voice_io$listen(as.numeric(timeout_secs), as.numeric(silence_secs))

  if (!nzchar(transcript)) {
    cli::cli_alert_warning("No speech detected")
  } else {
    cli::cli_alert_info("Heard: {.val {transcript}}")
  }

  transcript
}

#' Speak Text
#'
#' Converts text to speech and plays it through the default speakers. Uses
#' 'Cartesia' unless `options(counselor.tts = "deepgram")` is set.
#'
#' @param text The text to speak.
#' @param voice_id Optional voice ID. If not provided, uses the
#'   `counselor.voice_id` option or the provider's default voice. See
#'   [counselor_voices()].
#'
#' @return `NULL`, invisibly. Called for its side effect.
#' @export
#'
#' @examples
#' \dontrun{
#' # Needs speakers and a text-to-speech API key
#' voice_speak("Hello! I'm ready to review your code changes.")
#' }
voice_speak <- function(text, voice_id = NULL) {
  if (is.null(text) || !nzchar(trimws(text))) {
    return(invisible(NULL))
  }

  voice_io <- get_voice_io(voice_id)
  voice_io$speak(as.character(text))

  invisible(NULL)
}

#' Test Voice Setup
#'
#' Performs a quick test of the voice I/O system by speaking a test message
#' and optionally listening for a response.
#'
#' @param test_listen Logical. If `TRUE`, also tests speech recognition.
#'
#' @return `TRUE`, invisibly, if the test completed.
#' @export
#'
#' @examples
#' \dontrun{
#' # Needs audio devices and API keys
#' test_voice()
#' test_voice(test_listen = TRUE)
#' }
test_voice <- function(test_listen = FALSE) {
  cli::cli_alert_info("Testing voice output...")
  voice_speak("Hello! Voice output is working correctly.")

  if (test_listen) {
    cli::cli_alert_info("Testing voice input - please say something...")
    text <- voice_listen(timeout_secs = 10)
    cli::cli_alert_success("Voice input test complete. You said: {.val {text}}")
  }

  cli::cli_alert_success("Voice setup verified")
  invisible(TRUE)
}

#' List Available Voices
#'
#' Lists the voices your text-to-speech provider offers. Pick one and set it
#' with `options(counselor.voice_id = "<id>")`, or `COUNSELOR_VOICE_ID` in your
#' `.Renviron` so that the git hook uses it too.
#'
#' The list is fetched from the provider, so this needs `CARTESIA_API_KEY` or
#' `DEEPGRAM_API_KEY` and a network connection.
#'
#' @param provider `"cartesia"` or `"deepgram"`. Defaults to the current
#'   text-to-speech provider (see [counselor_options]).
#' @param language Language code to filter by, such as `"en"`. Use `NULL` for
#'   all languages.
#' @param limit Maximum number of voices to return.
#'
#' @return A data frame with one row per voice and columns `id`, `name`,
#'   `language`, `gender` and `description`.
#' @export
#'
#' @examples
#' \dontrun{
#' # Needs an API key for the provider
#' voices <- counselor_voices()
#' options(counselor.voice_id = voices$id[1])
#'
#' counselor_voices("deepgram")
#' }
counselor_voices <- function(provider = NULL, language = "en", limit = 100) {
  provider <- match.arg(provider %||% tts_provider(), c("cartesia", "deepgram"))

  voices <- if (provider == "deepgram") deepgram_voices() else cartesia_voices(limit)

  if (!is.null(language)) {
    voices <- voices[!is.na(voices$language) & startsWith(voices$language, language), ]
  }
  voices <- utils::head(voices, limit)
  rownames(voices) <- NULL
  voices
}

voice_request <- function(url) {
  httr2::request(url) |>
    httr2::req_user_agent("counselor (https://github.com/dalyanalytics/counselor)") |>
    httr2::req_timeout(30)
}

voice_field <- function(voices, get) {
  vapply(voices, function(v) as.character(get(v) %||% NA_character_)[1], character(1))
}

deepgram_voices <- function() {
  check_api_keys("deepgram")

  resp <- voice_request("https://api.deepgram.com/v1/models") |>
    httr2::req_headers(
      Authorization = paste("Token", Sys.getenv("DEEPGRAM_API_KEY")),
      .redact = "Authorization"
    ) |>
    httr2::req_perform()

  voices <- httr2::resp_body_json(resp)$tts
  tags <- lapply(voices, function(v) unlist(v$metadata$tags))

  data.frame(
    id = voice_field(voices, function(v) v$canonical_name),
    name = tools::toTitleCase(voice_field(voices, function(v) v$metadata$display_name %||% v$name)),
    language = voice_field(voices, function(v) v$languages[[1]]),
    gender = vapply(tags, function(t) {
      intersect(c("feminine", "masculine"), t)[1]
    }, character(1)),
    description = vapply(seq_along(voices), function(i) {
      paste(c(voices[[i]]$metadata$accent, setdiff(tags[[i]], c("feminine", "masculine"))),
        collapse = ", "
      )
    }, character(1)),
    stringsAsFactors = FALSE
  )
}

cartesia_voices <- function(limit = 100) {
  check_api_keys("cartesia")

  resp <- voice_request("https://api.cartesia.ai/voices") |>
    httr2::req_url_query(limit = min(limit, 100)) |>
    httr2::req_headers(
      "X-API-Key" = Sys.getenv("CARTESIA_API_KEY"),
      "Cartesia-Version" = "2025-04-16",
      .redact = "X-API-Key"
    ) |>
    httr2::req_perform()

  voices <- httr2::resp_body_json(resp)$data

  data.frame(
    id = voice_field(voices, function(v) v$id),
    name = voice_field(voices, function(v) v$name),
    language = voice_field(voices, function(v) v$language),
    gender = voice_field(voices, function(v) v$gender),
    description = voice_field(voices, function(v) v$description),
    stringsAsFactors = FALSE
  )
}
