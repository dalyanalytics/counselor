# API Key Status

Shows which API keys are configured for counselor. Unlike
[`check_api_keys()`](https://dalyanalytics.github.io/counselor/reference/check_api_keys.md),
which throws an error, this function displays a friendly status report.
Key values are never printed in full.

## Usage

``` r
api_key_status(verbose = TRUE)
```

## Arguments

- verbose:

  Logical. If `TRUE`, prints status messages. Default is `TRUE`.

## Value

A list with:

- `anthropic`: `TRUE` if `ANTHROPIC_API_KEY` is set

- `deepgram`: `TRUE` if `DEEPGRAM_API_KEY` is set

- `cartesia`: `TRUE` if `CARTESIA_API_KEY` is set

- `all_configured`: `TRUE` if every key the current text-to-speech
  provider needs is set

## Examples

``` r
api_key_status()
#> 
#> ── API Key Status ──
#> 
#> ✖ Anthropic (Claude): not configured
#> ✖ Deepgram: not configured
#> ✖ Cartesia: not configured
#> $anthropic
#> [1] FALSE
#> 
#> $deepgram
#> [1] FALSE
#> 
#> $cartesia
#> [1] FALSE
#> 
#> $all_configured
#> [1] FALSE
#> 
```
