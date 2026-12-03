# Get Staged Changes

Retrieves the staged changes of a git repository, as `git diff --cached`
reports them, and scans the added lines for common security concerns.

## Usage

``` r
get_staged_diff(path = ".")
```

## Arguments

- path:

  Path to the git repository. Default is current directory.

## Value

A list with components:

- `files`: Character vector of changed file paths

- `summary`: Brief text summary of changes

- `diff_text`: Full diff text

- `stats`: List with `lines_added`, `lines_removed`, `files_changed`

- `concerns`: Character vector of detected security concerns

## Examples

``` r
# A throwaway repository with one staged file
repo <- tempfile("repo")
dir.create(repo)
system2("git", c("-C", repo, "init", "--quiet"))
writeLines("result <- eval(parse(text = input))", file.path(repo, "app.R"))
system2("git", c("-C", repo, "add", "app.R"))

changes <- get_staged_diff(repo)
cat(changes$summary)
#> 1 file(s) changed (1 .R)
#> +1 lines added, -0 lines removed
#> 
#> Files:
#> -  app.R
changes$concerns
#> [1] "Use of eval() detected - potential code injection risk" 
#> [2] "Use of parse() detected - potential code injection risk"

unlink(repo, recursive = TRUE)
```
