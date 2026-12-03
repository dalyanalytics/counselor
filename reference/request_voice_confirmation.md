# Request Voice Confirmation

Asks the user to verbally confirm a risky operation.

## Usage

``` r
request_voice_confirmation(operation, timeout_secs = 10)
```

## Arguments

- operation:

  Description of the operation to confirm.

- timeout_secs:

  Seconds to wait for voice response.

## Value

Logical. `TRUE` if the user confirmed, `FALSE` otherwise.

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs audio devices and API keys
if (request_voice_confirmation("delete all test files")) {
  # Proceed with deletion
}
} # }
```
