# Check for Risky Operations

Scans input for patterns that warrant user confirmation before
proceeding. Does not block the operation, but flags it for confirmation.

## Usage

``` r
check_risky_operation(input)
```

## Arguments

- input:

  Character string to check.

## Value

A list with:

- `risky`: Logical indicating if risky patterns were found

- `patterns`: Character vector of matched risky patterns

- `message`: Human-readable warning message

## Examples

``` r
check_risky_operation("please delete the old test files")
#> $risky
#> [1] TRUE
#> 
#> $patterns
#> [1] "delete|remove|rm\\s"
#> 
#> $message
#> [1] "This operation may be risky. Detected: delete|remove|rm\\s"
#> 
check_risky_operation("explain the new function")
#> $risky
#> [1] FALSE
#> 
#> $patterns
#> character(0)
#> 
#> $message
#> NULL
#> 
```
