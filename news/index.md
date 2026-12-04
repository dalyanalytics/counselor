# Changelog

## counselor 0.2.0

### Nothing commits without approval

- Saying “goodbye” during a hook-triggered review no longer lets the
  commit through. In 0.1.0 an exited session was treated like “nothing
  staged” and the commit proceeded. Now only an explicit approval does
  ([\#17](https://github.com/dalyanalytics/counselor/issues/17)).
- When a review cannot run at all (a missing API key, no network, no
  microphone), the hook now stops the commit instead of allowing it. Use
  `COUNSELOR_SKIP=1 git commit ...` to commit without a review, or set
  `COUNSELOR_ON_ERROR=allow` to restore the old behavior.
- `git commit -a` and `git commit <file>` are now reviewed. They were
  previously seen as “no staged changes” and passed without a review.
- Approval detection is stricter. The whole utterance has to be an
  approval phrase, so “looks good, but …”, “nothing here looks good”,
  “go ahead and explain that” and “looks good?” continue the
  conversation instead of approving. A question that starts with “wait”
  or “hold on” is no longer taken as a rejection.
- Phrases that are also everyday replies (“go ahead”, “sounds good”, “do
  it”, “proceed”, “all good”) are now confirmed out loud before the
  commit is approved.
- Natural approvals work: “I approve this commit” and “approve the
  changes” are approvals. Something that sounds like one without being
  clear (“just approve and exit”, “I’ll approve this”) gets the same
  spoken confirmation instead of being passed to the model, and the
  model no longer says a commit will proceed when it will not.
- The hook stops the commit when the counselor package cannot be loaded,
  for example in a project library that does not have it. It used to let
  the commit through.
- Three silent turns in a row end the session without committing.
- [`review_commit()`](https://dalyanalytics.github.io/counselor/reference/review_commit.md)
  returns a new `status` element (`"approved"`, `"rejected"`,
  `"exited"`, `"no_response"`, `"max_turns"` or `"no_changes"`), and
  `approved` is now `FALSE`, not `NULL`, for an exited session.

### Privacy

- Credentials in the staged diff are now masked before the diff is sent
  to the model.
  [`sanitize_code_for_review()`](https://dalyanalytics.github.io/counselor/reference/sanitize_code_for_review.md)
  existed in 0.1.0 but was never applied. It also recognizes many more
  formats: unquoted `KEY=value` and `key: value` lines, quoted names as
  in JSON, common token formats, private key blocks, authorization
  headers, and passwords in connection strings.
- The contents of files that usually hold credentials (`.env`,
  `.Renviron`, `.pem`, `.key` and similar) are withheld from the review
  altogether. The counselor is told only that the file changed.
- Session transcripts are masked the same way before they are logged.
- Only lines a diff adds are scanned for security concerns, so removing
  an [`eval()`](https://rdrr.io/r/base/eval.html) no longer raises one.
  New checks cover access tokens, private keys, connection strings,
  privileged containers, and user input passed to ‘Shiny’ custom message
  handlers ([\#7](https://github.com/dalyanalytics/counselor/issues/7)).

### Voice

- The voice layer is rewritten as real ‘Pipecat’ pipelines and works
  with current releases of ‘Pipecat’ (1.3 or later) and the ‘Deepgram’
  SDK. The 0.1.0 code called SDK functions that have since been removed
  ([\#1](https://github.com/dalyanalytics/counselor/issues/1)).
- Listening now ends when you stop talking, using voice activity
  detection, instead of always recording for the full timeout.
  [`voice_listen()`](https://dalyanalytics.github.io/counselor/reference/voice_listen.md)
  gains `silence_secs` to tune how long a pause ends your turn
  ([\#3](https://github.com/dalyanalytics/counselor/issues/3)).
- ‘Deepgram’ can now do text-to-speech as well, so counselor can run
  without a ‘Cartesia’ key: set `options(counselor.tts = "deepgram")`
  ([\#5](https://github.com/dalyanalytics/counselor/issues/5)).
- New
  [`counselor_voices()`](https://dalyanalytics.github.io/counselor/reference/counselor_voices.md)
  lists the voices your provider offers, and the `counselor.voice_id`
  option makes a choice stick
  ([\#2](https://github.com/dalyanalytics/counselor/issues/2)).
- A rejected API key now raises a clear error instead of an empty
  transcript, and speaking a reply times out instead of waiting forever
  on a stalled service.

### Hooks

- The installed hook is now a thin script that calls the new
  [`run_hook()`](https://dalyanalytics.github.io/counselor/reference/run_hook.md),
  so hook behavior improves with the package. Run
  [`install_hooks()`](https://dalyanalytics.github.io/counselor/reference/install_hooks.md)
  again to replace hooks installed by 0.1.0.
- [`install_hooks()`](https://dalyanalytics.github.io/counselor/reference/install_hooks.md),
  [`remove_hooks()`](https://dalyanalytics.github.io/counselor/reference/remove_hooks.md)
  and
  [`hook_status()`](https://dalyanalytics.github.io/counselor/reference/hook_status.md)
  work from a subdirectory, in worktrees, and with `core.hooksPath`.
  [`install_hooks()`](https://dalyanalytics.github.io/counselor/reference/install_hooks.md)
  and
  [`remove_hooks()`](https://dalyanalytics.github.io/counselor/reference/remove_hooks.md)
  accept several repositories at once
  ([\#15](https://github.com/dalyanalytics/counselor/issues/15)).
- Reinstalling over counselor’s own hook no longer creates a backup each
  time.
- [`install_hooks()`](https://dalyanalytics.github.io/counselor/reference/install_hooks.md)
  refuses to install into a hooks directory outside the repository, such
  as a global `core.hooksPath` shared by every repository.
- The hook uses the Python environment that ‘reticulate’ manages unless
  `RETICULATE_PYTHON` is set, so committing from a shell with another
  virtual environment activated works.

### Configuration

- The default model is now Claude Sonnet 5.5. Change it with the `model`
  argument or the `counselor.model` option.
- New options, each with an environment variable the git hook also sees:
  `counselor.model`, `counselor.tts`, `counselor.voice_id`,
  `counselor.on_error`, `counselor.data_dir` and
  `counselor.log_keep_months`. See
  [`?counselor_options`](https://dalyanalytics.github.io/counselor/reference/counselor_options.md).
- [`counselor_setup()`](https://dalyanalytics.github.io/counselor/reference/counselor_setup.md)
  asks before writing to `~/.Renviron`, and only asks for the keys your
  text-to-speech provider needs.

### Logging

- Logs are now written under `tools::R_user_dir("counselor", "data")`
  instead of `~/.local/share/counselor` and `~/.counselor`. Logs already
  in the old locations are still read by
  [`read_logs()`](https://dalyanalytics.github.io/counselor/reference/read_logs.md)
  and
  [`audit_security_logs()`](https://dalyanalytics.github.io/counselor/reference/audit_security_logs.md).
- Session costs are recorded again. 0.1.0 logged every session as \$0
  with current versions of ‘ellmer’.
- Session logs older than 12 months are removed when a new session is
  logged.

### Other changes

- The staged diff is read with the ‘git’ command line, and ‘git2r’ and
  ‘glue’ are no longer dependencies.
- Diffs up to 40,000 characters are reviewed in full (was 8,000). When a
  diff is truncated, the counselor says the review is partial.
- Added vignettes, a ‘pkgdown’ site, and continuous integration
  ([\#16](https://github.com/dalyanalytics/counselor/issues/16),
  [\#18](https://github.com/dalyanalytics/counselor/issues/18),
  [\#20](https://github.com/dalyanalytics/counselor/issues/20)).

## counselor 0.1.0

- Initial release on GitHub.
