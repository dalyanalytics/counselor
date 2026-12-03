# Getting started with counselor

AI coding assistants write code faster than anyone can read it, and it
is tempting to commit what they produce without looking. counselor puts
a short conversation between you and that commit. When you run
`git commit`, it reads your staged changes, tells you out loud what it
sees, answers your questions, and waits for you to say “approve”.

Nothing is committed without your explicit approval.

## What you need

- A microphone and speakers.
- [git](https://git-scm.com/).
- API keys for the services counselor talks to:

| Service | Used for | Required? |
|----|----|----|
| [Anthropic](https://platform.claude.com/) | Claude, which reviews the diff | Yes |
| [Deepgram](https://console.deepgram.com/) | Turning your speech into text | Yes |
| [Cartesia](https://cartesia.ai/) | Turning the review into speech | Only with the default voice provider |

Python is used for audio, but you do not need to set it up. counselor
declares what it needs and ‘reticulate’ installs it into a managed
environment the first time you use voice. On macOS the audio library
needs PortAudio first: `brew install portaudio`.

## Set up your keys

``` r

library(counselor)

counselor_setup()
```

The wizard asks for each missing key and, once you confirm, saves them
to `~/.Renviron` so that every project and the git hook can see them. To
check what is configured at any time:

``` r

api_key_status()
```

To use Deepgram for both listening and speaking, and skip the Cartesia
key, add this line to `~/.Renviron` before running the wizard:

    COUNSELOR_TTS=deepgram

## Check that voice works

``` r

test_voice(test_listen = TRUE)
```

You should hear a greeting, then see what you said printed back.

## Review a commit

Stage some changes and start a review yourself:

``` r

review_commit()
```

The counselor summarizes the staged changes and raises anything that
looks risky. From there it is a conversation:

| Say | What happens |
|----|----|
| A question, such as “why did the hook change?” | The counselor answers from the diff |
| “approve”, “looks good”, “ship it” | The review ends as approved |
| “reject”, “abort”, “cancel” | The review ends as rejected |
| “goodbye”, “I’m done” | The review ends with no decision |

counselor stops listening about a second after you stop talking, so
there is no timer to wait out.

No microphone handy? You can hold the same conversation by typing:

``` r

review_commit(voice = FALSE)
```

[`review_commit()`](https://dalyanalytics.github.io/counselor/reference/review_commit.md)
returns the outcome, the transcript, and the diff that was reviewed:

``` r

result <- review_commit()
result$status
#> [1] "approved"
```

## Review every commit

Install the git hook in a project, and every `git commit` there starts a
review:

``` r

install_hooks()
```

``` bash
git add .
git commit -m "Add new feature"
# The review starts. Say "approve" and the commit goes through.
```

The commit goes ahead only if you approve. If you reject it, say
goodbye, stay silent, or the review cannot run (no network, a missing
key), the commit is stopped and your changes stay staged.

When you need to commit without a review:

``` bash
COUNSELOR_SKIP=1 git commit -m "Quick fix"
```

Several projects can be set up in one call, and the hook is easy to
inspect or remove:

``` r

install_hooks(c("~/project-a", "~/project-b"))

hook_status()
remove_hooks()
```

## What a review costs

Each session is logged with its token usage, so you can see what you are
spending:

``` r

cost_summary()
read_logs(months = 3)
```

## Where to next

- [`vignette("security")`](https://dalyanalytics.github.io/counselor/articles/security.md)
  covers what counselor checks for, how secrets are kept out of the
  review, and what is logged.
- [`vignette("voice-config")`](https://dalyanalytics.github.io/counselor/articles/voice-config.md)
  covers voices, providers, timing, and troubleshooting audio.
- [`?counselor_options`](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)
  lists every setting.
