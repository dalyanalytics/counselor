# Run a Git Hook

The entry point the installed git hook calls. It reviews the staged
changes with
[`review_commit()`](https://dalyanalytics.github.io/counselor/reference/review_commit.md)
and turns the outcome into an exit status for git. You do not normally
call this yourself.

## Usage

``` r
run_hook(type = "pre-commit")
```

## Arguments

- type:

  The hook type. Currently only `"pre-commit"`.

## Value

An integer exit status, invisibly: `0` to let the commit proceed, `1` to
stop it.

## Details

The commit is allowed only when the review ends in an explicit approval,
or when there is nothing staged. Rejecting, saying goodbye, or staying
silent all block it. If the review cannot run at all (a missing API key,
no network, no microphone) the commit is blocked too, unless the
`counselor.on_error` option or `COUNSELOR_ON_ERROR` environment variable
is `"allow"` (see
[counselor_options](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)).

Set the `COUNSELOR_SKIP` environment variable to any value to skip the
review for one commit.

Unless `RETICULATE_PYTHON` or `RETICULATE_PYTHON_ENV` is set, the hook
uses the Python environment that 'reticulate' manages, so that
committing from a shell with another virtual environment activated still
works.

## Examples

``` r
# With COUNSELOR_SKIP set, the review is skipped and the commit allowed
Sys.setenv(COUNSELOR_SKIP = "1")
run_hook()
#> COUNSELOR_SKIP is set, skipping the review.
Sys.unsetenv("COUNSELOR_SKIP")
```
