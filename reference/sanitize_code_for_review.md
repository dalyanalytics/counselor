# Sanitize Code for Review

Masks credentials in code so that they are not sent to the language
model or written to session logs.
[`review_commit()`](https://dalyanalytics.github.io/counselor/reference/review_commit.md)
applies this to the staged diff automatically.

## Usage

``` r
sanitize_code_for_review(code)
```

## Arguments

- code:

  Character vector containing code to sanitize.

## Value

`code` with sensitive values replaced by `[REDACTED]` markers. Anything
that is not a character vector is returned unchanged.

## Details

Masked patterns include values assigned to names that contain words such
as `key`, `password`, `secret` or `token` (quoted values with `=`, `:`
or `<-`, and unquoted `KEY=value` or `key: value` lines), authorization
headers, well-known token formats ('AWS', 'GitHub', 'Anthropic',
'OpenAI', 'Stripe', 'Slack', 'Google'), private key blocks, passwords
embedded in connection strings, and long quoted strings.
[`review_commit()`](https://dalyanalytics.github.io/counselor/reference/review_commit.md)
also withholds the contents of files that usually hold credentials, such
as `.env` and `.Renviron`, altogether.

Pattern matching cannot catch every secret, so treat this as a safety
net and keep credentials out of your code.

## Examples

``` r
sanitize_code_for_review('api_key <- "sk-1234567890abcdef"')
#> [1] "api_key <- \"[REDACTED]\""

sanitize_code_for_review('con <- dbConnect(url = "postgres://app:hunter2@db.internal/prod")')
#> [1] "con <- dbConnect(url = \"postgres://app:[REDACTED]@db.internal/prod\")"
```
