# Configuring voice

``` r

library(counselor)
```

## How voice works

R runs the review. Audio is handled by two small
[Pipecat](https://www.pipecat.ai/) pipelines, which counselor runs in
Python through ‘reticulate’:

- **Listening**: microphone, then voice activity detection, then
  Deepgram speech-to-text.
- **Speaking**: text, then Cartesia or Deepgram text-to-speech, then
  your speakers.

Voice activity detection is what lets counselor notice that you have
finished a sentence, so a turn ends when you do.

## Setting options so the git hook sees them

The git hook runs in its own R process, so settings made with
[`options()`](https://rdrr.io/r/base/options.html) in your R session do
not reach it. Every counselor setting can also be an environment
variable. Put those in `~/.Renviron` and they apply everywhere:

    COUNSELOR_TTS=deepgram
    COUNSELOR_VOICE_ID=aura-2-thalia-en
    COUNSELOR_MODEL=claude-sonnet-5-5

[`?counselor_options`](https://dalyanalytics.github.io/counselor/reference/counselor_options.md)
lists them all.

## Choosing a provider

By default counselor listens with Deepgram and speaks with Cartesia.
Deepgram can do both, which means one fewer account and API key:

``` r

options(counselor.tts = "deepgram")

api_key_status()
```

## Choosing a voice

[`counselor_voices()`](https://dalyanalytics.github.io/counselor/reference/counselor_voices.md)
lists what your provider offers:

``` r

voices <- counselor_voices()
head(voices[c("id", "name", "gender", "description")])
```

Try one, then keep it:

``` r

voice_speak("Good morning, my neighbors!", voice_id = voices$id[3])

options(counselor.voice_id = voices$id[3])
```

By default only English voices are listed. Pass `language = NULL` to see
every voice, though the review conversation itself is in English.

## Timing

Two settings control the rhythm of a conversation.

`timeout_secs` is how long counselor waits for you to *start* speaking.
If you like to read the diff alongside the review, give yourself longer:

``` r

review_commit(timeout_secs = 45)
```

`silence_secs` is how long a pause ends your turn. The default is one
second. If you are being cut off while you think, experiment with a
longer pause:

``` r

voice_listen(silence_secs = 2)
```

After three turns with no speech at all, the review ends without
committing.

## Choosing a model

Reviews use Claude Sonnet 5.5, which is quick enough for conversation.
For a deeper read of a large or delicate change, use a more capable
model for that one review:

``` r

review_commit(model = "claude-opus-5-5")
```

## Troubleshooting

### Check the pieces one at a time

``` r

api_key_status() # Are the keys set?
ensure_python() # Can the Python packages be loaded?
test_voice() # Can you hear the counselor?
test_voice(test_listen = TRUE) # Can the counselor hear you?
```

### “No speech detected”

- Check that your terminal or IDE has permission to use the microphone.
  On macOS this is under System Settings, Privacy & Security,
  Microphone.
- Check that the microphone you expect is the system’s default input
  device.
- Background noise can keep a turn open. Try a quieter spot or a
  headset.

### The audio library will not install

The audio library, PyAudio, needs PortAudio:

``` bash
# macOS
brew install portaudio

# Debian or Ubuntu
sudo apt-get install portaudio19-dev
```

Then restart R so that ‘reticulate’ can set up the environment again.

### I manage my own Python environment

counselor declares its requirements with
[`reticulate::py_require()`](https://rstudio.github.io/reticulate/reference/py_require.html),
which only takes effect when ‘reticulate’ manages the environment. If
you point ‘reticulate’ at your own, install the requirements there:

``` bash
pip install "pipecat-ai[cartesia,deepgram,local,silero]"
```

### Seeing what the pipeline is doing

Pipeline logging is quiet by default. Turn it up before loading
counselor:

``` r

Sys.setenv(COUNSELOR_LOG_LEVEL = "DEBUG")
```
