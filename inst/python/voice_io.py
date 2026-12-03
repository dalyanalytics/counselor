"""
Voice I/O for the counselor R package.

Two small Pipecat pipelines, each run once per call from R via reticulate:

* listen: microphone -> Silero VAD -> Deepgram speech-to-text -> transcript.
  Listening ends when the speaker stops talking, not after a fixed time.
* speak:  text -> text-to-speech (Cartesia or Deepgram) -> speakers.

R owns the conversation (ellmer); this module only moves audio.
"""

import asyncio
import contextlib
import os
import sys

from loguru import logger

# Pipecat logs at DEBUG by default, which would bury the review conversation.
logger.remove()
logger.add(sys.stderr, level=os.getenv("COUNSELOR_LOG_LEVEL", "ERROR"))

from pipecat.audio.vad.silero import SileroVADAnalyzer  # noqa: E402
from pipecat.audio.vad.vad_analyzer import VADParams  # noqa: E402
from pipecat.frames.frames import (  # noqa: E402
    EndFrame,
    Frame,
    TranscriptionFrame,
    TTSSpeakFrame,
    VADUserStartedSpeakingFrame,
    VADUserStoppedSpeakingFrame,
)
from pipecat.pipeline.pipeline import Pipeline  # noqa: E402
from pipecat.pipeline.worker import PipelineParams, PipelineWorker  # noqa: E402
from pipecat.processors.audio.vad_processor import VADProcessor  # noqa: E402
from pipecat.workers.runner import WorkerRunner  # noqa: E402
from pipecat.processors.frame_processor import (  # noqa: E402
    FrameDirection,
    FrameProcessor,
)

INPUT_SAMPLE_RATE = 16000
OUTPUT_SAMPLE_RATE = 24000

DEFAULT_CARTESIA_VOICE = "a0e99841-438c-4a64-b679-ae501e7d6091"
DEFAULT_DEEPGRAM_VOICE = "aura-2-helena-en"

# How long to wait for a final transcript after the speaker has stopped.
TRANSCRIPT_GRACE_SECS = 2.0

# Upper bound on speaking one reply, so a stalled service or audio device
# cannot hold a commit open forever.
SPEAK_TIMEOUT_SECS = 180.0


class TurnCollector(FrameProcessor):
    """Collects one spoken turn: final transcripts between speech start and end.

    The turn is done once the speaker has been quiet for ``silence_secs`` after
    they stopped talking. Starting to talk again inside that window (a pause to
    think) keeps the turn open.
    """

    def __init__(self, silence_secs: float = 1.0, **kwargs):
        super().__init__(**kwargs)
        self._silence_secs = silence_secs
        self._parts: list[str] = []
        self._finish_task: asyncio.Task | None = None
        self.started = asyncio.Event()
        self.done = asyncio.Event()
        self.error: str | None = None

    @property
    def text(self) -> str:
        return " ".join(p for p in self._parts if p).strip()

    async def process_frame(self, frame: Frame, direction: FrameDirection):
        await super().process_frame(frame, direction)

        if isinstance(frame, VADUserStartedSpeakingFrame):
            self.started.set()
            self._cancel_finish()
        elif isinstance(frame, VADUserStoppedSpeakingFrame):
            self._cancel_finish()
            self._finish_task = asyncio.create_task(self._finish_after_silence())
        elif isinstance(frame, TranscriptionFrame):
            self._parts.append(frame.text.strip())

        await self.push_frame(frame, direction)

    def fail(self, error: str):
        """End the turn because the pipeline cannot continue."""
        self.error = error
        self.started.set()
        self.done.set()

    def _cancel_finish(self):
        if self._finish_task and not self._finish_task.done():
            self._finish_task.cancel()
        self._finish_task = None

    async def _finish_after_silence(self):
        await asyncio.sleep(self._silence_secs)
        # Speech was detected, so give a late final transcript a moment to land.
        waited = 0.0
        while not self._parts and waited < TRANSCRIPT_GRACE_SECS:
            await asyncio.sleep(0.1)
            waited += 0.1
        self.done.set()

    async def cleanup(self):
        self._cancel_finish()
        await super().cleanup()


class VoiceIO:
    """Voice input and output through Pipecat services."""

    def __init__(
        self,
        deepgram_api_key: str | None = None,
        cartesia_api_key: str | None = None,
        voice_id: str | None = None,
        tts_provider: str = "cartesia",
        stt_model: str | None = None,
        tts_model: str | None = None,
    ):
        self.deepgram_key = deepgram_api_key or os.getenv("DEEPGRAM_API_KEY")
        self.cartesia_key = cartesia_api_key or os.getenv("CARTESIA_API_KEY")
        self.tts_provider = tts_provider
        self.stt_model = stt_model or None
        self.tts_model = tts_model or None

        if tts_provider not in ("cartesia", "deepgram"):
            raise ValueError(f"Unknown text-to-speech provider: {tts_provider}")
        if not self.deepgram_key:
            raise ValueError("DEEPGRAM_API_KEY not set")
        if tts_provider == "cartesia" and not self.cartesia_key:
            raise ValueError("CARTESIA_API_KEY not set")

        self.voice_id = voice_id or (
            DEFAULT_CARTESIA_VOICE if tts_provider == "cartesia" else DEFAULT_DEEPGRAM_VOICE
        )

    # -- Pipeline pieces (overridden in tests to avoid real audio devices) ----

    def _make_transport(self, audio_in: bool, audio_out: bool):
        from pipecat.transports.local.audio import (
            LocalAudioTransport,
            LocalAudioTransportParams,
        )

        return LocalAudioTransport(
            LocalAudioTransportParams(
                audio_in_enabled=audio_in,
                audio_out_enabled=audio_out,
                # Without this the output pads every utterance with 2s of silence.
                audio_out_end_silence_secs=0,
            )
        )

    def _make_stt(self):
        from pipecat.services.deepgram.stt import DeepgramSTTService

        settings = {"smart_format": True}
        if self.stt_model:
            settings["model"] = self.stt_model
        return DeepgramSTTService(
            api_key=self.deepgram_key,
            settings=DeepgramSTTService.Settings(**settings),
        )

    def _make_tts(self):
        settings = {"voice": self.voice_id}
        if self.tts_model:
            settings["model"] = self.tts_model

        if self.tts_provider == "deepgram":
            from pipecat.services.deepgram.tts import DeepgramTTSService

            return DeepgramTTSService(
                api_key=self.deepgram_key,
                settings=DeepgramTTSService.Settings(**settings),
            )

        from pipecat.services.cartesia.tts import CartesiaTTSService

        return CartesiaTTSService(
            api_key=self.cartesia_key,
            settings=CartesiaTTSService.Settings(**settings),
        )

    @staticmethod
    def _make_task(processors) -> PipelineWorker:
        return PipelineWorker(
            Pipeline(processors),
            params=PipelineParams(
                audio_in_sample_rate=INPUT_SAMPLE_RATE,
                audio_out_sample_rate=OUTPUT_SAMPLE_RATE,
            ),
            idle_timeout_secs=None,
            enable_rtvi=False,
        )

    # -- Listening -----------------------------------------------------------

    async def _listen(self, timeout_secs: float, silence_secs: float, max_secs: float) -> str:
        transport = self._make_transport(audio_in=True, audio_out=False)
        vad = VADProcessor(vad_analyzer=SileroVADAnalyzer(params=VADParams(stop_secs=0.4)))
        collector = TurnCollector(silence_secs=silence_secs)
        task = self._make_task([transport.input(), vad, self._make_stt(), collector])

        problems: list[str] = []

        @task.event_handler("on_pipeline_error")
        async def on_pipeline_error(_task, frame):
            problems.append(str(frame.error))
            # A service that cannot recover (bad key, no network) ends the turn.
            if not getattr(frame.processor, "is_usable", True):
                collector.fail(str(frame.error))

        runner = WorkerRunner(handle_sigint=False)
        await runner.add_workers(task)
        run = asyncio.create_task(runner.run())

        try:
            # Wait for the speaker to start, then for them to finish.
            started = asyncio.create_task(collector.started.wait())
            await asyncio.wait({started, run}, timeout=timeout_secs, return_when="FIRST_COMPLETED")
            if collector.started.is_set() and not run.done():
                finished = asyncio.create_task(collector.done.wait())
                await asyncio.wait({finished, run}, timeout=max_secs, return_when="FIRST_COMPLETED")
                finished.cancel()
            started.cancel()
        finally:
            if not run.done():
                await task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await run

        # Silence and a failed service must not look the same to the caller.
        if not collector.text and (collector.error or problems):
            raise RuntimeError(f"Speech-to-text failed: {collector.error or problems[0]}")
        return collector.text

    def listen(
        self,
        timeout_secs: float = 15.0,
        silence_secs: float = 1.0,
        max_secs: float = 120.0,
    ) -> str:
        """Listen for one spoken turn and return its transcript.

        Args:
            timeout_secs: How long to wait for speech to begin.
            silence_secs: Quiet time after speech that ends the turn.
            max_secs: Upper bound on the length of one turn.

        Returns:
            The transcript, or "" if nothing was said in time.
        """
        return asyncio.run(self._listen(float(timeout_secs), float(silence_secs), float(max_secs)))

    # -- Speaking ------------------------------------------------------------

    async def _speak(self, text: str) -> None:
        transport = self._make_transport(audio_in=False, audio_out=True)
        task = self._make_task([self._make_tts(), transport.output()])
        fatal: list[str] = []

        @task.event_handler("on_pipeline_error")
        async def on_pipeline_error(_task, frame):
            # A passing error (a retried connection) is not a reason to fail a
            # reply that was spoken; a service that cannot continue is.
            if not getattr(frame.processor, "is_usable", True):
                fatal.append(str(frame.error))
                await task.cancel()

        await task.queue_frames([TTSSpeakFrame(text), EndFrame()])
        runner = WorkerRunner(handle_sigint=False)
        await runner.add_workers(task)
        run = asyncio.create_task(runner.run())

        _done, pending = await asyncio.wait({run}, timeout=SPEAK_TIMEOUT_SECS)
        if pending:
            await task.cancel()
        with contextlib.suppress(asyncio.CancelledError):
            await run

        if fatal:
            raise RuntimeError(f"Text-to-speech failed: {fatal[0]}")
        if pending:
            raise RuntimeError(f"Text-to-speech did not finish within {SPEAK_TIMEOUT_SECS:.0f} seconds")

    def speak(self, text: str) -> None:
        """Synthesize ``text`` and play it through the default output device."""
        if not text or not text.strip():
            return
        asyncio.run(self._speak(text))


# Convenience functions for the R interface


def create_voice_io(
    deepgram_key: str | None = None,
    cartesia_key: str | None = None,
    voice_id: str | None = None,
    tts_provider: str = "cartesia",
    stt_model: str | None = None,
    tts_model: str | None = None,
) -> VoiceIO:
    """Create a VoiceIO instance."""
    return VoiceIO(deepgram_key, cartesia_key, voice_id, tts_provider, stt_model, tts_model)


def listen_once(
    voice_io: VoiceIO,
    timeout_secs: float = 15.0,
    silence_secs: float = 1.0,
    max_secs: float = 120.0,
) -> str:
    """Listen for one spoken turn and return the transcript."""
    return voice_io.listen(timeout_secs, silence_secs, max_secs)


def speak_text(voice_io: VoiceIO, text: str) -> None:
    """Speak the given text."""
    voice_io.speak(text)
