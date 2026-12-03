# Clear Old Logs

Removes session log files older than a specified number of months. This
also runs automatically when a session is logged, keeping the number of
months set by the `counselor.log_keep_months` option (12 by default).

## Usage

``` r
clear_old_logs(keep_months = 6)
```

## Arguments

- keep_months:

  Number of months of logs to keep.

## Value

The number of files removed, invisibly.

## Examples

``` r
old <- options(counselor.data_dir = tempfile("counselor"))

# Keep only the last 3 months
clear_old_logs(keep_months = 3)

options(old)
```
