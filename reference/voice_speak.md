# Speak Text

Converts text to speech and plays it through the default speakers. Uses
'Cartesia' unless `options(counselor.tts = "deepgram")` is set.

## Usage

``` r
voice_speak(text, voice_id = NULL)
```

## Arguments

- text:

  The text to speak.

- voice_id:

  Optional voice ID. If not provided, uses the `counselor.voice_id`
  option or the provider's default voice. See
  [`counselor_voices()`](https://dalyanalytics.github.io/counselor/reference/counselor_voices.md).

## Value

`NULL`, invisibly. Called for its side effect.

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs speakers and a text-to-speech API key
voice_speak("Hello! I'm ready to review your code changes.")
} # }
```
