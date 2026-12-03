# Review Staged Commit

Starts a voice conversation to review staged git changes. The AI
summarizes the changes, highlights any concerns, and answers questions
until you approve, reject, or leave. Secrets in the diff are masked with
[`sanitize_code_for_review()`](https://dalyanalytics.github.io/counselor/reference/sanitize_code_for_review.md)
before anything is sent to the model.

## Usage

``` r
review_commit(path = ".", voice = TRUE, model = NULL, timeout_secs = 15)
```

## Arguments

- path:

  Path to the git repository. Default is current directory.

- voice:

  Logical. If `TRUE` (default), use voice I/O. If `FALSE`, use console
  text input/output, which needs no microphone or speech API keys.

- model:

  Character. The Claude model to use. Defaults to the `counselor.model`
  option (see
  [counselor_options](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)).

- timeout_secs:

  Numeric. Seconds to wait for you to start speaking on each turn.

## Value

A list with:

- `approved`: `TRUE` if the commit was approved, `FALSE` if it was not,
  `NULL` if there was nothing staged to review

- `status`: One of `"approved"`, `"rejected"`, `"exited"`,
  `"no_response"`, `"max_turns"` or `"no_changes"`

- `transcript`: The conversation, as a list of `role` and `content`
  pairs

- `diff_info`: The diff information that was reviewed

- `chat`: The ellmer chat object (for inspection/logging)

## Details

Only an explicit approval returns `approved = TRUE`. Rejecting, saying
goodbye, staying silent, or running out of turns all leave the commit
unapproved.

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs API keys; voice mode also needs a microphone and speakers
result <- review_commit()

# Review by typing instead of talking
result <- review_commit(voice = FALSE)

if (isTRUE(result$approved)) {
  message("Commit approved!")
}
} # }
```
