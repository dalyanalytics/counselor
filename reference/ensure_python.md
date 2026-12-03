# Check Python Dependencies

Verifies that the Python packages behind the voice features can be
imported. The first call initializes Python, which may download the
packages into an environment managed by 'reticulate'.

## Usage

``` r
ensure_python()
```

## Value

`TRUE`, invisibly, if all dependencies are available. Otherwise an error
describing what is missing.

## Examples

``` r
if (FALSE) { # \dontrun{
# Initializes Python and may download packages
ensure_python()
} # }
```
