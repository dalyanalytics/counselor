# Audit Security Logs

Retrieves and summarizes recent security events.

## Usage

``` r
audit_security_logs(days = 30)
```

## Arguments

- days:

  Number of days of logs to review.

## Value

A data frame of security events with columns `timestamp`, `event_type`,
`input` and `details`, or `NULL` if there are none in the period.

## Examples

``` r
old <- options(counselor.data_dir = tempfile("counselor"))

validate_voice_input("run sudo rm -rf /")
#> ✖ Blocked potentially dangerous command pattern: rm -rf
#> NULL
audit_security_logs(days = 7)
#> ✔ Found 1 security event(s) in the last 7 days.
#>             timestamp      event_type             input details
#> 1 2026-12-04 17:25:25 blocked_command run sudo rm -rf /  rm -rf

options(old)
```
