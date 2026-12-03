# Safe Eval Wrapper

Wraps eval() with safety checks. Should be used instead of direct eval()
when processing any input that could be influenced by voice commands.

## Usage

``` r
safe_eval(expr, envir = parent.frame(), allow_list = NULL)
```

## Arguments

- expr:

  Expression to evaluate (as string or expression).

- envir:

  Environment for evaluation.

- allow_list:

  Character vector of allowed function names. If NULL, uses a default
  safe list.

## Value

The result of the evaluation, or `NULL` if the expression was blocked,
could not be parsed, or raised an error.

## Examples

``` r
old <- options(counselor.data_dir = tempfile("counselor"))

# Safe operation
safe_eval("1 + 1")
#> [1] 2

# Blocked operation: returns NULL and records a security event
safe_eval("file.remove('data.csv')")
#> ✖ Blocked potentially unsafe function calls: "file.remove"
#> NULL

options(old)
```
