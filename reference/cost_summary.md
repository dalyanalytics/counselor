# Summarize Session Costs

Provides a summary of costs across review sessions.

## Usage

``` r
cost_summary(months = 1)
```

## Arguments

- months:

  Number of months to summarize.

## Value

A list with usage and cost summary statistics, invisibly, or `NULL` if
no sessions have been logged.

## Examples

``` r
old <- options(counselor.data_dir = tempfile("counselor"))
cost_summary()
#> ℹ No log files found
#> ℹ No sessions logged yet
options(old)
```
