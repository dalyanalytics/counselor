# Check API Keys

Verifies that the API keys for the given services are set as environment
variables. See
[`api_key_status()`](https://dalyanalytics.github.io/counselor/reference/api_key_status.md)
for a report that does not raise an error.

## Usage

``` r
check_api_keys(services = NULL)
```

## Arguments

- services:

  Character vector of services to check. Options: `"anthropic"`,
  `"deepgram"`, `"cartesia"`. By default, the services needed for a
  voice review with the current text-to-speech provider (see
  [counselor_options](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)).

## Value

`TRUE`, invisibly, if all keys are present. Otherwise an error naming
the missing environment variables.

## Examples

``` r
# No services to check, so this always passes
check_api_keys(character())

# Errors unless ANTHROPIC_API_KEY is set
try(check_api_keys("anthropic"))
#> Error in check_api_keys("anthropic") : 
#>   Missing API keys: `ANTHROPIC_API_KEY`
#> ℹ Run `counselor::counselor_setup()` to configure them.
#> ℹ Or set them in your .Renviron file or shell.
```
