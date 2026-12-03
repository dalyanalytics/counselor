# Listen for Speech

Listens on the default microphone and transcribes one spoken turn with
'Deepgram'. Listening ends shortly after you stop talking, so
`timeout_secs` only limits how long to wait for you to start.

## Usage

``` r
voice_listen(timeout_secs = 15, silence_secs = 1, voice_id = NULL)
```

## Arguments

- timeout_secs:

  Seconds to wait for speech to begin. Default is 15.

- silence_secs:

  Seconds of quiet after speech that end the turn. Raise this if you are
  cut off while pausing to think. Default is 1.

- voice_id:

  Optional voice ID, used for subsequent
  [`voice_speak()`](https://dalyanalytics.github.io/counselor/reference/voice_speak.md)
  calls.

## Value

A character string containing the transcribed speech, or `""` if nothing
was heard.

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs a microphone and a Deepgram API key
text <- voice_listen()

# Wait longer for speech and tolerate longer pauses
text <- voice_listen(timeout_secs = 30, silence_secs = 2)
} # }
```
