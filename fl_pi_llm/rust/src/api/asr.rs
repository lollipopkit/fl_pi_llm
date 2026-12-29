//! On-device speech recognition exposed to Dart.

use std::sync::{Arc, OnceLock};

use flutter_rust_bridge::frb;

use crate::asr::{AsrOutbound, Runner, StartConfig};
use crate::frb_generated::StreamSink;

/// Whether this platform captures microphone audio inside Rust (`miniaudio` on
/// Linux) instead of expecting PCM chunks from Dart.
#[frb(sync)]
pub fn asr_has_native_capture() -> bool {
    crate::asr::has_native_capture()
}

/// Drops the cached speech recognition model to reclaim its RAM (~45 MiB).
pub fn asr_unload_models() {
    crate::asr::unload_models();
}

/// What an [AsrStreamEvent] carries.
pub enum AsrEventKind {
    /// Models loaded and session ready to decode.
    Ready,
    /// Updated transcript ([AsrStreamEvent::committed] and full [AsrStreamEvent::text]).
    Transcript,
    /// Input loudness ([AsrStreamEvent::level], 0..1) for waveform feedback.
    Level,
    /// Fatal error ([AsrStreamEvent::error]).
    Error,
    /// Stream finished; no further events will arrive.
    Done,
}

/// One event from a live [AsrSession]. Flat struct so Dart needs no sealed classes.
pub struct AsrStreamEvent {
    pub kind: AsrEventKind,
    pub committed: String,
    pub text: String,
    pub is_final: bool,
    pub level: f32,
    pub error: String,
}

impl From<AsrOutbound> for AsrStreamEvent {
    fn from(o: AsrOutbound) -> Self {
        let mut e = Self {
            kind: AsrEventKind::Done,
            committed: String::new(),
            text: String::new(),
            is_final: false,
            level: 0.0,
            error: String::new(),
        };
        match o {
            AsrOutbound::Ready => e.kind = AsrEventKind::Ready,
            AsrOutbound::Transcript { committed, text, is_final } => {
                e.kind = AsrEventKind::Transcript;
                e.committed = committed;
                e.text = text;
                e.is_final = is_final;
            }
            AsrOutbound::Level { rms } => {
                e.kind = AsrEventKind::Level;
                e.level = rms;
            }
            AsrOutbound::Error { message } => {
                e.kind = AsrEventKind::Error;
                e.error = message;
            }
            AsrOutbound::Done => e.kind = AsrEventKind::Done,
        }
        e
    }
}

/// Configuration for [AsrSession::start].
pub struct AsrStartConfig {
    pub asr_path: String,
    pub vad_path: String,
    pub para_path: Option<String>,
    pub lang: String,
    pub hotwords: Vec<String>,
    pub native_capture: bool,
}

/// One live dictation session. Dropped, it stops capture and exits its worker.
#[frb(opaque)]
pub struct AsrSession {
    inner: OnceLock<Runner>,
}

impl AsrSession {
    #[frb(sync)]
    pub fn new() -> AsrSession {
        Self { inner: OnceLock::new() }
    }

    /// Starts streaming recognition using uncompressed model paths in [config].
    /// When `config.native_capture` is true (Linux), audio is captured in Rust
    /// via miniaudio; otherwise feed 16 kHz mono signed-16-bit LE chunks with
    /// [AsrSession::push_pcm16].
    #[frb(sync)]
    pub fn start(
        &self,
        config: AsrStartConfig,
        sink: StreamSink<AsrStreamEvent>,
    ) -> anyhow::Result<()> {
        if self.inner.get().is_some() {
            return Err(anyhow::anyhow!("asr session already started"));
        }
        let config = StartConfig {
            asr_path: config.asr_path,
            vad_path: config.vad_path,
            para_path: config.para_path,
            lang: config.lang,
            hotwords: config.hotwords,
            native_capture: config.native_capture,
        };
        let runner = Runner::spawn(
            config,
            Arc::new(move |o: AsrOutbound| {
                let _ = sink.add(o.into());
            }),
        )
        .map_err(anyhow::Error::msg)?;
        self.inner
            .set(runner)
            .map_err(|_| anyhow::anyhow!("asr session already started"))
    }

    /// Feeds 16 kHz mono signed 16-bit little-endian PCM bytes into the session.
    #[frb(sync)]
    pub fn push_pcm16(&self, bytes: Vec<u8>) -> bool {
        self.inner.get().is_some_and(|r| r.push_pcm16(&bytes))
    }

    /// Ends audio input and flushes the final full-context re-decode.
    #[frb(sync)]
    pub fn finish(&self) -> bool {
        self.inner.get().is_some_and(|r| r.finish())
    }

    /// Aborts recognition immediately without waiting for a final pass.
    #[frb(sync)]
    pub fn cancel(&self) {
        if let Some(r) = self.inner.get() {
            r.cancel();
        }
    }
}
