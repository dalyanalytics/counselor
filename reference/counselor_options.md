# Package Options

counselor reads these options, each with an environment variable
fallback so that they can also be set for the git hook, which runs in
its own R process.

## Details

|  |  |  |  |
|----|----|----|----|
| Option | Environment variable | Default | Purpose |
| `counselor.model` | `COUNSELOR_MODEL` | `"claude-sonnet-5-5"` | Claude model used for the review conversation |
| `counselor.effort` | `COUNSELOR_EFFORT` | `"low"` | How much the model thinks before each reply (`"low"`, `"medium"`, `"high"`); lower is faster |
| `counselor.tts` | `COUNSELOR_TTS` | `"cartesia"` | Text-to-speech provider: `"cartesia"` or `"deepgram"` |
| `counselor.voice_id` | `COUNSELOR_VOICE_ID` | provider default | Voice used for speech; see [`counselor_voices()`](https://dalyanalytics.github.io/counselor/reference/counselor_voices.md) |
| `counselor.on_error` | `COUNSELOR_ON_ERROR` | `"block"` | What the git hook does when a review cannot run: `"block"` or `"allow"` |
| `counselor.data_dir` | `COUNSELOR_DATA_DIR` | `tools::R_user_dir("counselor", "data")` | Where session and security logs are written |
| `counselor.log_keep_months` |  | `12` | Logs older than this are removed when a new session is logged |

Setting `counselor.tts` to `"deepgram"` uses Deepgram for both
speech-to-text and text-to-speech, so no Cartesia key is needed.

## Examples

``` r
# Use Deepgram for both directions and a different Claude model
old <- options(counselor.tts = "deepgram", counselor.model = "claude-haiku-5-5")
options(old)
```
