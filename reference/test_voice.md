# Test Voice Setup

Performs a quick test of the voice I/O system by speaking a test message
and optionally listening for a response.

## Usage

``` r
test_voice(test_listen = FALSE)
```

## Arguments

- test_listen:

  Logical. If `TRUE`, also tests speech recognition.

## Value

`TRUE`, invisibly, if the test completed.

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs audio devices and API keys
test_voice()
test_voice(test_listen = TRUE)
} # }
```
