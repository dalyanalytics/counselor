# Interactive Setup Wizard for counselor

Guides you through configuring API keys for counselor. With your
confirmation, keys are stored in `~/.Renviron` so they work across all
your R projects; the existing file is backed up first. Only the keys
needed for the current text-to-speech provider are requested (see
[counselor_options](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)).

## Usage

``` r
counselor_setup(use_1password = FALSE, check_only = FALSE)
```

## Arguments

- use_1password:

  Logical. If TRUE, shows instructions for 1Password CLI integration
  instead of storing keys directly. Default is FALSE.

- check_only:

  Logical. If TRUE, only checks current configuration without making
  changes. Default is FALSE.

## Value

A list with the configuration status, as returned by
[`api_key_status()`](https://dalyanalytics.github.io/counselor/reference/api_key_status.md),
invisibly.

## Details

The wizard asks questions, so it needs an interactive session unless
`check_only = TRUE`.

## Examples

``` r
# Check what's configured without changing anything
counselor_setup(check_only = TRUE)
#> 
#> ── counselor Setup ─────────────────────────────────────────────────────────────
#> 
#> ── API Key Status ──
#> 
#> ✖ Anthropic (Claude): not configured
#> ✖ Deepgram: not configured
#> ✖ Cartesia: not configured

if (FALSE) { # \dontrun{
# Interactive setup
counselor_setup()

# Setup with 1Password integration
counselor_setup(use_1password = TRUE)
} # }
```
