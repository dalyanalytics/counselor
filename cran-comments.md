## Submission

This is a new submission.

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new release.

## Notes for the reviewer

* Voice features need a microphone, speakers, and API keys for third-party
  services ('Anthropic', 'Deepgram', 'Cartesia'), so their examples are
  wrapped in `\dontrun{}`. Every example that can run without those does run.
* Python is used through 'reticulate' for audio only. The package declares its
  Python requirements with `reticulate::py_require()` in `.onLoad()`; this
  does not initialize Python or install anything. No test, example, or
  vignette initializes Python.
* Tests and examples never call an external API. The conversation, speech, and
  model are replaced by stand-ins in tests.
* The package writes session logs only under `tools::R_user_dir("counselor",
  "data")`, only when a review session is run, and removes logs older than 12
  months. Tests and examples redirect this to the session's temporary
  directory.
* `counselor_setup()` writes API keys to `~/.Renviron` only in an interactive
  session and only after the user confirms. `install_hooks()` writes a hook
  into the repository the user names.
* "Agentic" in the title is not a misspelling: it is the common term for
  software development done with AI coding agents.
