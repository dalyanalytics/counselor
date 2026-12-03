# Check Hook Status

Reports on the status of counselor hooks in a repository.

## Usage

``` r
hook_status(path = ".")
```

## Arguments

- path:

  Path to the git repository.

## Value

A data frame, invisibly, with one row per hook type and columns `hook`,
`installed`, `counselor` (is it counselor's hook?) and `executable`.

## Examples

``` r
if (FALSE) { # \dontrun{
hook_status()
} # }
```
