# Remove Git Hooks

Removes counselor git hooks from a repository. Hooks that were not
installed by counselor are left alone.

## Usage

``` r
remove_hooks(path = ".", types = "pre-commit", restore_backup = FALSE)
```

## Arguments

- path:

  Path to the git repository, or a vector of paths.

- types:

  Character vector of hook types to remove.

- restore_backup:

  Logical. If `TRUE` and a backup of an earlier hook exists, restore the
  most recent one.

## Value

`TRUE`, invisibly.

## Examples

``` r
if (FALSE) { # \dontrun{
# Remove hooks from the current repository
remove_hooks()

# Remove and restore the hook that was there before
remove_hooks(restore_backup = TRUE)
} # }
```
