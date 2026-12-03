# List Available Voices

Lists the voices your text-to-speech provider offers. Pick one and set
it with `options(counselor.voice_id = "<id>")`, or `COUNSELOR_VOICE_ID`
in your `.Renviron` so that the git hook uses it too.

## Usage

``` r
counselor_voices(provider = NULL, language = "en", limit = 100)
```

## Arguments

- provider:

  `"cartesia"` or `"deepgram"`. Defaults to the current text-to-speech
  provider (see
  [counselor_options](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)).

- language:

  Language code to filter by, such as `"en"`. Use `NULL` for all
  languages.

- limit:

  Maximum number of voices to return.

## Value

A data frame with one row per voice and columns `id`, `name`,
`language`, `gender` and `description`.

## Details

The list is fetched from the provider, so this needs `CARTESIA_API_KEY`
or `DEEPGRAM_API_KEY` and a network connection.

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs an API key for the provider
voices <- counselor_voices()
options(counselor.voice_id = voices$id[1])

counselor_voices("deepgram")
} # }
```
