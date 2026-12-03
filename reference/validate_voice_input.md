# Validate Voice Input

Checks voice input for potentially dangerous commands or patterns before
processing. Returns a sanitized version of the input or raises an error
if blocked commands are detected.

## Usage

``` r
validate_voice_input(input, strict = FALSE)
```

## Arguments

- input:

  Character string from voice transcription.

- strict:

  Logical. If TRUE, raises error on denied commands. If FALSE, returns
  NULL and logs a warning.

## Value

The trimmed input string, or `NULL` if it was blocked or was not a
character string.

## Examples

``` r
# Blocked input is recorded in the security log; keep the example's log
# out of your real one
old <- options(counselor.data_dir = tempfile("counselor"))

# Safe input passes through
validate_voice_input("please review the authentication changes")
#> [1] "please review the authentication changes"

# Dangerous input is blocked
validate_voice_input("run sudo rm -rf /")
#> ✖ Blocked potentially dangerous command pattern: rm -rf
#> NULL

options(old)
```
