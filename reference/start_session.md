# Start Manual Voice Session

Starts a general-purpose voice conversation session without git context.
Useful for testing or having freeform discussions about code.

## Usage

``` r
start_session(system_prompt = NULL, model = NULL, timeout_secs = 15)
```

## Arguments

- system_prompt:

  Optional custom system prompt.

- model:

  Character. The Claude model to use. Defaults to the `counselor.model`
  option (see
  [counselor_options](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)).

- timeout_secs:

  Seconds to wait for you to start speaking on each turn.

## Value

The ellmer chat object, invisibly, for further interaction.

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs API keys, a microphone and speakers
chat <- start_session()

# Custom system prompt
chat <- start_session(system_prompt = "You are a helpful R programming assistant.")
} # }
```
