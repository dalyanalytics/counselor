# Security and privacy

``` r

library(counselor)
```

counselor sits at the point where code becomes permanent, so it is built
to fail safe. This vignette explains what that means in practice: when a
commit is allowed, what leaves your machine, what counselor looks for in
a diff, and what it records.

## When a commit is allowed

With the git hook installed, a commit proceeds in exactly two cases: you
approved it during the review, or there was nothing staged.

Everything else stops the commit and leaves your changes staged:

| What happened | Commit |
|----|----|
| You said “approve” | Proceeds |
| You said “reject” | Stopped |
| You said “goodbye” | Stopped |
| You said nothing three times | Stopped |
| The conversation hit its turn limit | Stopped |
| The review could not run (missing key, no network, no microphone, counselor not installed in that R library) | Stopped |

Approval is detected strictly: everything you say in that turn has to be
an approval. “Looks good, but what about the tests?”, “nothing here
looks good” and “looks good?” all continue the conversation.

Some phrases approve a commit in one breath and answer a question in the
next. If the counselor has just offered to explain something, “sure, go
ahead” does not mean “commit”. So “go ahead”, “sounds good”, “do it”,
“proceed” and “all good” are confirmed first: the counselor asks whether
you want to approve the commit, and only a clear yes commits.

Speech recognition is not perfect, and a turn ends about a second after
you stop talking. If you tend to pause mid-sentence, say your
reservations first and “approve” last, on its own.

Two escape hatches exist, and both are yours to use deliberately:

``` bash
# Skip the review for one commit
COUNSELOR_SKIP=1 git commit -m "Quick fix"
```

    # In ~/.Renviron: let commits through when a review cannot run at all
    COUNSELOR_ON_ERROR=allow

`git commit --no-verify` also bypasses the hook, as it does any git
hook. counselor is a checkpoint for you, not an access control: anyone
who can run git in your repository can skip it.

## What leaves your machine

- **Your staged diff** is sent to Anthropic for the review, after
  secrets are masked (see below). Diffs longer than 40,000 characters
  are cut off there, and the counselor tells you the review is partial.
- **Your voice** is sent to Deepgram to be transcribed, and the
  counselor’s replies are sent to Cartesia (or Deepgram) to be spoken.

Each request is made with your own API key and is covered by that
provider’s data policy. counselor keeps no audio.

## Keeping secrets out of the review

Before a diff is sent anywhere, counselor masks values that look like
credentials.
[`review_commit()`](https://dalyanalytics.github.io/counselor/reference/review_commit.md)
does this automatically, and you can see what it does with
[`sanitize_code_for_review()`](https://dalyanalytics.github.io/counselor/reference/sanitize_code_for_review.md):

``` r

code <- c(
  'api_key <- "sk-live-1234567890abcdef"',
  'con <- dbConnect(url = "postgres://app:hunter2@db.internal/prod")',
  'headers <- c(Authorization = "Bearer eyJhbGciOiJIUzI1NiJ9")'
)

sanitize_code_for_review(code)
#> [1] "api_key <- \"[REDACTED]\""                                             
#> [2] "con <- dbConnect(url = \"postgres://app:[REDACTED]@db.internal/prod\")"
#> [3] "headers <- c(Authorization = \"Bearer [REDACTED]\")"
```

It recognizes values assigned to names containing words like `key`,
`password`, `secret` and `token`, whether quoted or written as
`KEY=value` or `key: value`; authorization headers; common token
formats; private key blocks; passwords inside connection strings; and
long quoted strings.

Files that usually hold nothing but credentials, such as `.env`,
`.Renviron`, `.pem` and `.key` files, are treated more strictly: their
contents are withheld from the review altogether. The counselor is told
the file changed, and tells you.

Pattern matching cannot catch every secret. Treat masking as a safety
net, and keep credentials in environment variables, not in code.

## What counselor looks for

[`get_staged_diff()`](https://dalyanalytics.github.io/counselor/reference/get_staged_diff.md)
scans the lines your commit *adds* and reports concerns, which the
counselor then raises in conversation:

``` r

repo <- tempfile("repo")
dir.create(repo)
system2("git", c("-C", repo, "init", "--quiet"))
writeLines(
  c(
    "run_query <- function(con, name) {",
    "  dbGetQuery(con, paste0(\"SELECT * FROM users WHERE name = '\", name, \"'\"))",
    "}",
    "result <- eval(parse(text = input$code))"
  ),
  file.path(repo, "app.R")
)
system2("git", c("-C", repo, "add", "app.R"))

get_staged_diff(repo)$concerns
#> [1] "Use of eval() detected - potential code injection risk"            
#> [2] "Use of parse() detected - potential code injection risk"           
#> [3] "Possible SQL string concatenation - consider parameterized queries"
#> [4] "Database query with string concatenation - SQL injection risk"
```

The checks cover:

- **Code execution**: [`eval()`](https://rdrr.io/r/base/eval.html),
  [`parse()`](https://rdrr.io/r/base/parse.html),
  [`source()`](https://rdrr.io/r/base/source.html),
  [`system()`](https://rdrr.io/r/base/system.html),
  [`system2()`](https://rdrr.io/r/base/system2.html)
- **SQL built from strings**: queries assembled with
  [`paste()`](https://rdrr.io/r/base/paste.html),
  [`sprintf()`](https://rdrr.io/r/base/sprintf.html) or `glue()`
- **Shiny**: `renderUI()`, raw `HTML()`, script tags, and user input
  passed to custom JavaScript handlers
- **Credentials**: hardcoded keys and passwords, access tokens, private
  keys, connection strings with passwords
- **Files**: deletion with
  [`unlink()`](https://rdrr.io/r/base/unlink.html) or
  [`file.remove()`](https://rdrr.io/r/base/files.html), and
  [`download.file()`](https://rdrr.io/r/utils/download.file.html)
- **Sensitive files**: `.env`, `.Renviron`, credentials, `.pem` and
  `.key` files being committed

These are prompts for a conversation, not verdicts. A concern means
“look at this before you commit”, and the model reviewing your diff may
notice things no pattern does.

## Guarding spoken commands

Speech recognition makes mistakes, and a spoken sentence should never be
able to do damage. counselor’s review conversation only ever talks: what
you say is never executed. The helpers below are for anyone building
voice-driven actions on top of counselor.

[`validate_voice_input()`](https://dalyanalytics.github.io/counselor/reference/validate_voice_input.md)
blocks input that contains destructive or credential-exposing commands,
and records the attempt:

``` r

validate_voice_input("please review the authentication changes")
#> [1] "please review the authentication changes"

validate_voice_input("run sudo rm -rf /")
#> ✖ Blocked potentially dangerous command pattern: rm -rf
#> NULL
```

[`check_risky_operation()`](https://dalyanalytics.github.io/counselor/reference/check_risky_operation.md)
flags input that deserves a confirmation, without blocking it:

``` r

check_risky_operation("delete the old test files")$risky
#> [1] TRUE
```

[`safe_eval()`](https://dalyanalytics.github.io/counselor/reference/safe_eval.md)
evaluates an expression only if every function it calls is on an allow
list:

``` r

safe_eval("mean(c(1, 2, 3))")
#> [1] 2

safe_eval("file.remove('data.csv')")
#> ✖ Blocked potentially unsafe function calls: "file.remove"
#> NULL
```

## What is recorded

Review sessions and security events are logged as JSON lines in R’s
per-user data directory:

``` r

tools::R_user_dir("counselor", "data")
```

Set the `COUNSELOR_DATA_DIR` environment variable, or the
`counselor.data_dir` option, to keep them somewhere else.

A session log records when the review happened, the project, the
outcome, the files reviewed, the concerns raised, token usage and cost,
and the transcript with secrets masked. It does not contain the diff
itself.

``` r

read_logs(months = 3)
```

Session logs older than 12 months are removed automatically; change that
with the `counselor.log_keep_months` option, or prune by hand with
[`clear_old_logs()`](https://dalyanalytics.github.io/counselor/reference/clear_old_logs.md).

Blocked commands are recorded separately:

``` r

audit_security_logs(days = 7)
#> ✔ Found 2 security event(s) in the last 7 days.
#>             timestamp      event_type                   input     details
#> 1 2026-12-04 17:25:34 blocked_command       run sudo rm -rf /      rm -rf
#> 2 2026-12-04 17:25:34    blocked_eval file.remove("data.csv") file.remove
```
