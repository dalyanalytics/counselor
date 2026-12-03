# Read Session Logs

Reads and parses counselor session logs.

## Usage

``` r
read_logs(months = 1, project = NULL)
```

## Arguments

- months:

  Number of months of logs to read. Default is 1 (current month).

- project:

  Optional project name to filter by.

## Value

A data frame with one row per session, newest first, and columns
`timestamp`, `project`, `approved`, `status`, `files_changed`,
`lines_added`, `lines_removed`, `turns`, `cost_usd` and `concerns` (a
count). Zero rows if nothing has been logged.

## Examples

``` r
# Point counselor at an empty directory so the example is self-contained
old <- options(counselor.data_dir = tempfile("counselor"))

read_logs()
#> ℹ No log files found
#> data frame with 0 columns and 0 rows
read_logs(months = 3, project = "my-project")
#> ℹ No log files found
#> data frame with 0 columns and 0 rows

options(old)
```
