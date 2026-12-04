# Install Git Hooks

Installs a git hook that starts a counselor review before each commit.
The commit goes ahead only if you approve it during the review.

## Usage

``` r
install_hooks(path = ".", types = "pre-commit", force = FALSE)
```

## Arguments

- path:

  Path to the git repository, or a vector of paths to install into
  several repositories at once. Default is current directory.

- types:

  Character vector of hook types to install. Currently supports
  `"pre-commit"`.

- force:

  Logical. If `TRUE`, overwrite existing hooks without backing them up.
  If `FALSE` (default), existing hooks are backed up.

## Value

Character vector of installed hook paths, invisibly.

## Details

An existing hook that is not counselor's is backed up next to it before
being replaced, and
[`remove_hooks()`](https://dalyanalytics.github.io/counselor/reference/remove_hooks.md)
can restore it.

## Examples

``` r
# A throwaway repository
repo <- tempfile("repo")
dir.create(repo)
system2("git", c("-C", repo, "init", "--quiet"))

install_hooks(repo)
#> ✔ Installed 1 git hook
#> • /tmp/RtmpQ0WYKc/repo1b6b486fde36/.git/hooks/pre-commit
hook_status(repo)
#> 
#> ── Git Hook Status 
#> ✔ pre-commit: counselor hook installed
#>   pre-push: not installed
#>   commit-msg: not installed
remove_hooks(repo)
#> ✔ Removed pre-commit hook

unlink(repo, recursive = TRUE)
```
