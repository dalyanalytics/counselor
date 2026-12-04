# counselor <img src="man/figures/logo.png" align="right" height="160" alt="counselor hex sticker: a crowned developer thinking beside a laptop and a microphone" />

<!-- badges: start -->
[![R-CMD-check](https://github.com/dalyanalytics/counselor/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/dalyanalytics/counselor/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

<!-- The trailing spaces inside <pre> are deliberate: every line of the art is
     padded to the same width so that centring keeps it aligned. -->
<div align="center">

<pre>
                    o     o     o                     
                    |\   / \   /|                     
                    | \_/   \_/ |                     
                    |___________|                     
                                       _              
  ___   ___   _   _  _ __   ___   ___ | |  ___   _ __ 
 / __| / _ \ | | | || '_ \ / __| / _ \| | / _ \ | '__|
| (__ | (_) || |_| || | | |\__ \|  __/| || (_) || |   
 \___| \___/  \__,_||_| |_||___/ \___||_| \___/ |_|   

voice AI code review for agentic development
</pre>

</div>

<img src="https://media1.giphy.com/media/v1.Y2lkPTc5MGI3NjExOW90cmx6d3M0MXhhYjZ5MjMxZjJyNWxqZ2pxdXMzdHl5bnoyOG9ybyZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/Kxzh8JurnisGhzsyk5/giphy.gif" alt="Good morning my neighbors - Coming to America" width="280" align="right"/>

### 🍟 The McDowell's Approach

They have the Golden Arches. We have the Golden Arcs.

They auto-commit AI-generated code without review. We engage in thoughtful voice conversation first.

{counselor} intercepts git commits and engages you in a voice conversation to review code changes before they proceed. Built for developers who use AI coding assistants (like Claude Code, Copilot, Cursor) and want to maintain meaningful human control over what gets committed.

**The developer always has final say.** Nothing commits without your explicit voice approval. You are the ruler of your codebase — *as Prince Akeem would say, you must choose for yourself.*

<br clear="both"/>

## 🎬 Demo

> Check out a demonstration of `counselor` in action reviewing a commit from a development session of the [Setback Card Game](https://github.com/dalyanalytics/setback).


<p align="center"><video src="https://github.com/user-attachments/assets/c246a8d0-8a8c-412b-af63-96904b7c5257" width="500" controls></video></p>



## ✨ What's New in 0.2.0

- **Listens like a person**: counselor hears when you stop talking instead of running out a fixed timer, powered by real [Pipecat](https://www.pipecat.ai/) pipelines.
- **One key for voice**: Deepgram can now do both the listening and the talking, so Cartesia is optional.
- **A stricter gate**: only a clear approval commits. Goodbyes, silence, hedged answers and errors all leave your changes staged.
- **Secrets stay home**: credentials are masked before the diff reaches Claude or your logs, and `.env`-style files are never sent.
- **`git commit -a` is covered**: the review sees exactly what git is about to commit.
- **Pick your voice**: `counselor_voices()` lists what your provider offers.
- **Real cost tracking**: token usage and dollars per session, from `cost_summary()`.

The full list is in [NEWS.md](NEWS.md).

## 🎤 Why Voice?

- **Hands stay on keyboard** — no context switching to review UIs
- **Natural conversation** — ask questions, get clarification, discuss concerns
- **Forced attention** — you can't just click "approve" without engaging
- **Audit trail** — every session is logged with its transcript (secrets masked)

Think of it as your royal counselor — the one who actually tells you the truth, not just what you want to hear.

## 📦 Installation

```r
# Install from GitHub
pak::pak("dalyanalytics/counselor")

# Or with devtools
devtools::install_github("dalyanalytics/counselor")
```

## ⚙️ Setup

### 1. Configure API Keys 🔑

Run the interactive setup wizard:

```r
counselor::counselor_setup()
```

This will guide you through getting and configuring your API keys:

| Service | Purpose | Get it at |
|---------|---------|-----------|
| Anthropic | Claude for conversation intelligence | [platform.claude.com](https://platform.claude.com/) |
| Deepgram | Speech-to-text | [console.deepgram.com](https://console.deepgram.com/) |
| Cartesia | Text-to-speech (optional, see below) | [cartesia.ai](https://cartesia.ai/) |

With your confirmation, keys are stored in `~/.Renviron` so they work across all your R projects.

**Want one fewer key?** Deepgram can do the talking too. Add `COUNSELOR_TTS=deepgram` to your `~/.Renviron` (or set `options(counselor.tts = "deepgram")`) and you can skip Cartesia entirely.

**Using 1Password?** Run `counselor_setup(use_1password = TRUE)` for secure credential management via 1Password CLI.

**Check your configuration anytime:**

```r
counselor::api_key_status()
```

### 2. Install Git Hook 🪝

In any project where you want voice reviews:

```r
counselor::install_hooks()
```

Now every `git commit` will trigger a voice review session. Setting up several projects? Pass them all at once: `install_hooks(c("~/project-a", "~/project-b"))`.

## 👑 Usage

### Automatic (via git hook)

```bash
git add .
git commit -m "Add new feature"
# Voice review starts automatically
# Say "approve" to proceed, "reject" to abort, or "goodbye" to exit gracefully
```

The commit goes through **only** when you approve. Rejecting, saying goodbye, staying silent, or a review that can't run (no network, missing key) all stop it, and your changes stay staged.

While a review is in progress your R console (or the terminal running the commit) is busy with the conversation. That is on purpose: you wouldn't answer email while your counselor is talking to you, would you? The session ends the moment you approve, reject, or say goodbye.

### Manual Review

```r
# Review currently staged changes
counselor::review_commit()

# Review by typing instead of talking (no microphone or speech keys needed)
counselor::review_commit(voice = FALSE)
```

### Freeform Voice Session

```r
# Start a voice chat (no git context)
counselor::start_session()
```

### Skip Review When Needed

```bash
# Skip for a single commit (the royal court will be disappointed)
COUNSELOR_SKIP=1 git commit -m "Quick fix"
```

If you would rather commits go ahead when a review can't run at all, add `COUNSELOR_ON_ERROR=allow` to your `~/.Renviron`.

## 🧩 Positron Extension

Prefer the command palette? The [Counselor extension for Positron](https://github.com/dalyanalytics/counselor/tree/main/positron) wraps this package: start a voice or typed review, test your microphone, or install the hook from `Cmd/Ctrl+Shift+P`, and see your last review, its transcript and your recent sessions in a Counselor panel next to the Console.

The package stays the engine. The extension runs it in your R session and shows what it logged. It is not on Open VSX yet; until then, build it from the [`positron/`](https://github.com/dalyanalytics/counselor/tree/main/positron) folder.

## 🗣️ Voice Commands

During a review session:

| Say | Effect |
|-----|--------|
| "approve", "looks good", "ship it", "lgtm" | ✅ Approve and proceed with commit |
| "reject", "abort", "cancel", "wait" | ❌ Abort the commit |
| "goodbye", "exit", "bye", "I'm done" | 👋 End session gracefully (nothing commits, changes stay staged) |
| Any question | 💬 AI explains that part of the diff |

The "goodbye" option is perfect for when you need to step away or want to review manually without making a decision yet.

You don't have to wait out a timer: counselor stops listening about a second after you stop talking. And approval is deliberately strict: "Looks good, but what about the tests?" keeps the conversation going instead of committing, and a casual "sure, go ahead" gets a quick "do you want to approve the commit?" first.

## 🔍 What Gets Reviewed

The AI analyzes your staged changes and highlights:

- **Security concerns**: SQL injection, eval/parse usage, hardcoded credentials
- **Shiny-specific issues**: Reactive dependencies, renderUI risks
- **Risky operations**: File deletion, system commands, external downloads
- **Sensitive files**: .env, credentials, keys being modified

Credentials in the diff (API keys, passwords, tokens, private keys, connection strings) are masked before anything is sent to Claude, and the counselor tells you it spotted one. The contents of files like `.env` and `.Renviron` are never sent at all.

## 🛡️ Security Module

{counselor} includes a comprehensive security module to protect against potentially dangerous operations triggered by voice input:

```r
# Validate voice input against command denylist
counselor::validate_voice_input("please review the auth changes")  # OK
counselor::validate_voice_input("run sudo rm -rf /")  # Blocked!

# Check if an operation needs confirmation
counselor::check_risky_operation("delete the old test files")
# Returns: list(risky = TRUE, patterns = "delete|remove|rm\\s", ...)

# Request voice confirmation for risky operations
if (counselor::request_voice_confirmation("delete all test files")) {
  # User confirmed verbally
}

# Mask secrets (review_commit() does this to every diff automatically)
counselor::sanitize_code_for_review('api_key <- "sk-1234567890"')
# Returns: 'api_key <- "[REDACTED]"'

# Safe eval wrapper with function allow list
counselor::safe_eval("1 + 1")  # OK
counselor::safe_eval("system('ls')")  # Blocked!

# Audit security events
counselor::audit_security_logs(days = 30)
```

**Blocked patterns include**: `rm -rf`, `sudo`, `system()`, `eval($())`, credential exposure, and more.

**Risky patterns that request confirmation**: file deletion, `git push --force`, `DROP TABLE`, package installations.

All security events are logged locally for auditing (see [Where things are stored](#-where-things-are-stored)).

## 💰 Cost Tracking

Sessions are logged with token usage and cost:

```r
# See your usage
counselor::cost_summary()

# View detailed logs
counselor::read_logs(months = 3)
```

A typical session costs a few cents of Claude usage, plus speech-to-text and text-to-speech at your providers' rates.

## 🎛️ Configuration

### Change Voice 🔊

Browse the voices your provider offers and pick one:

```r
voices <- counselor::counselor_voices()
counselor::voice_speak("Good morning, my neighbors!", voice_id = voices$id[1])
```

To keep it, add `COUNSELOR_VOICE_ID=<id>` to your `~/.Renviron`.

### Use Different Model

Reviews use Claude Sonnet 5.5 by default. Change it for one review, or for all of them with `COUNSELOR_MODEL` in your `~/.Renviron`:

```r
counselor::review_commit(model = "claude-opus-5-5")
```

### All Options

Every setting works as an R option or as an environment variable (which the git hook also sees). See `?counselor_options` for the full list.

### Hook Management

```r
# Check hook status
counselor::hook_status()

# Remove hooks
counselor::remove_hooks()

# Restore backup hook
counselor::remove_hooks(restore_backup = TRUE)
```

## 🐆 Technical Stack

- **R**: Package interface, git integration, conversation via {ellmer}
- **Python** (via {reticulate}): Voice I/O as [Pipecat](https://www.pipecat.ai/) pipelines, with voice activity detection so listening ends when you do
- **Deepgram**: Speech-to-text (and, optionally, text-to-speech)
- **Cartesia**: Text-to-speech
- **Claude**: Conversation intelligence via {ellmer}

Pipecat is the open-source voice AI framework created by Daily. Deepgram announced in October 2026 that it is acquiring Daily, with Pipecat staying open source under an independent Pipecat Foundation. For {counselor} that means the voice stack is one well-supported family, and you can run it on a single Deepgram key.

## 📚 Learn More

- [Getting started](https://dalyanalytics.github.io/counselor/articles/counselor.html): from install to your first reviewed commit
- [Voice configuration](https://dalyanalytics.github.io/counselor/articles/voice-config.html): providers, voices, and timing
- [Security model](https://dalyanalytics.github.io/counselor/articles/security.html): what is masked, what is blocked, and what is not covered
- [Function reference](https://dalyanalytics.github.io/counselor/reference/)

## 📋 Requirements

- R >= 4.1.0
- Python >= 3.11 (installed and managed for you by {reticulate})
- git
- Working microphone and speakers
- PortAudio for microphone access (macOS: `brew install portaudio`)
- macOS, Linux, or Windows

## 🔧 Troubleshooting

### "No speech detected"

- Check your microphone permissions
- Ensure your mic is set as default input device
- Try `counselor::test_voice(test_listen = TRUE)`

### Python dependency errors

```r
# Check Python config
reticulate::py_config()

# Check that the voice dependencies can be loaded
counselor::ensure_python()
```

{counselor} declares its Python packages with `reticulate::py_require()`, so they are installed into a managed environment the first time you use voice. If you manage your own Python environment instead, install `pipecat-ai[cartesia,deepgram,local,silero]`.

### PyAudio installation issues (macOS)

```bash
brew install portaudio
```

Then restart R so {reticulate} can finish building its environment.

### I keep getting cut off mid-thought

Listening ends after about a second of silence. For a longer pause, try `counselor::voice_listen(silence_secs = 2)` to find what suits you.

### Hook not triggering

```r
# Verify installation
counselor::hook_status()

# Check hook is executable
# In terminal: ls -la .git/hooks/pre-commit
```

## 🔒 Privacy & Security

- **What leaves your machine**: Your staged diff (with secrets masked) goes to Anthropic, and your audio goes to Deepgram and Cartesia, each under your own account and that provider's data policy. {counselor} itself keeps no audio.
- **Logs are local**: Session transcripts stay on your machine, with secrets masked
- **Keys are yours**: You control your own API keys
- **Security auditing**: All blocked commands are logged for review

### 📁 Where things are stored

Session and security logs live in R's per-user data directory: run `tools::R_user_dir("counselor", "data")` to see where that is on your system, or set `COUNSELOR_DATA_DIR` to choose your own. Session logs older than 12 months are removed automatically.

## 💇 Philosophy

Prince Akeem didn't want an arranged marriage. He wanted to find someone who would challenge him, question him, and choose him for who he really was.

Your codebase deserves the same consideration. Don't just accept whatever the AI assistant gives you. Engage with it. Question it. Understand it. Then — and only then — commit.

{counselor} is your barbershop moment. The place where real talk happens before you make your move.

## 📜 License

MIT

## 🌹 Author

Jasmine Daly ([@dalyanalytics](https://github.com/dalyanalytics))

Built for the 2026 RainbowR conference talk on maintaining human oversight in AI-assisted development.

> *"Zamunda, Wakanda, Connecticut — I don't know where you from..."*
> — Tracy Morgan, Coming 2 America

Well, this one's from Connecticut. And unlike the fictional kingdoms of Zamunda and Wakanda, we don't have vibranium or royal rose bearers — but we do have {counselor}.

---

*"Just let your Soul Glo!"* ✨
