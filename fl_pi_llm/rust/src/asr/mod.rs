//! On-device streaming speech recognition powered by `tinyasr`.
//!
//! Keeps one cached `tinyasr::Models` instance for fast warm starts, runs all
//! loading, Linux native capture, and inference on a dedicated worker thread so
//! Dart/UI threads never block, and bounds queued audio while preserving the
//! newest speech frames.

#[cfg(target_os = "linux")]
mod capture_linux;

use std::collections::VecDeque;
use std::path::Path;
use std::sync::{Arc, Condvar, Mutex};
use std::thread;
use std::time::{Duration, Instant};

use tinyasr::{DEFAULT_BEAM, DEFAULT_CONTEXT_SCORE, Event, Models, Options, SAMPLE_RATE, Session, Word};

/// Maximum queued audio (~10 s at 16 kHz); oldest samples are dropped when full.
const MAX_QUEUED_SAMPLES: usize = SAMPLE_RATE as usize * 10;
/// Maximum samples fed per `Session::push` call (~250 ms) so cancel/level/auto-stop stay responsive.
const DECODE_CHUNK_SAMPLES: usize = SAMPLE_RATE as usize / 4;
/// Minimum interval between emitted RMS level updates.
const LEVEL_INTERVAL: Duration = Duration::from_millis(60);
/// Trailing silence (seconds) after an utterance closes (EOU committed) before auto-stopping.
const AUTO_STOP_AFTER_EOU_SECS: f32 = 1.6;
/// Fallback trailing silence (seconds) after recognized text even if EOU stayed open.
const AUTO_STOP_AFTER_SPEECH_SECS: f32 = 3.5;
/// Maximum initial silence (seconds) with no recognized text before auto-stopping.
const AUTO_STOP_INITIAL_SILENCE_SECS: f32 = 8.0;

#[derive(Clone, Debug, PartialEq)]
pub enum AsrOutbound {
    Ready,
    Transcript {
        committed: String,
        text: String,
        is_final: bool,
    },
    Level {
        rms: f32,
    },
    Error {
        message: String,
    },
    Done,
}

#[derive(Clone, PartialEq, Eq)]
struct CacheKey {
    asr_path: String,
    vad_path: String,
    para_path: Option<String>,
    threads: usize,
}

struct CachedModels {
    key: CacheKey,
    models: Arc<Models>,
}

struct ModelCacheState {
    generation: u64,
    cached: Option<CachedModels>,
}

static MODEL_CACHE: Mutex<ModelCacheState> = Mutex::new(ModelCacheState {
    generation: 0,
    cached: None,
});

fn default_threads() -> usize {
    thread::available_parallelism()
        .map(|n| n.get())
        .unwrap_or(2)
        .clamp(1, 4)
}

pub fn has_native_capture() -> bool {
    cfg!(target_os = "linux")
}

pub fn unload_models() {
    if let Ok(mut guard) = MODEL_CACHE.lock() {
        guard.generation = guard.generation.wrapping_add(1);
        guard.cached = None;
    }
}

fn load_or_cached(
    asr_path: &str,
    vad_path: &str,
    para_path: Option<&str>,
    threads: usize,
) -> Result<Arc<Models>, String> {
    let resolved_para = para_path
        .filter(|p| !p.is_empty() && Path::new(p).exists())
        .map(str::to_string);
    let key = CacheKey {
        asr_path: asr_path.to_string(),
        vad_path: vad_path.to_string(),
        para_path: resolved_para.clone(),
        threads,
    };
    let load_gen = {
        let guard = MODEL_CACHE.lock().map_err(|_| "model cache poisoned".to_string())?;
        if let Some(cached) = guard.cached.as_ref()
            && cached.key == key
        {
            return Ok(Arc::clone(&cached.models));
        }
        guard.generation
    };

    let mut models = Models::load_file(Path::new(asr_path), Path::new(vad_path))
        .map_err(|e| format!("load asr model: {e}"))?;
    if let Some(ref p) = resolved_para {
        models
            .set_para_file(Some(Path::new(p)))
            .map_err(|e| format!("load para model: {e}"))?;
    }
    models.set_threads(threads);
    let models = Arc::new(models);
    if let Ok(mut guard) = MODEL_CACHE.lock()
        && guard.generation == load_gen
    {
        guard.cached = Some(CachedModels { key, models: Arc::clone(&models) });
    }
    Ok(models)
}

pub struct StartConfig {
    pub asr_path: String,
    pub vad_path: String,
    pub para_path: Option<String>,
    pub lang: String,
    pub hotwords: Vec<String>,
    pub native_capture: bool,
}

#[derive(Default)]
struct AudioQueue {
    samples: VecDeque<f32>,
    finished: bool,
    cancelled: bool,
}

impl AudioQueue {
    fn push_samples(&mut self, incoming: &[f32]) -> bool {
        if self.finished || self.cancelled || incoming.is_empty() {
            return !self.finished && !self.cancelled;
        }
        if incoming.len() >= MAX_QUEUED_SAMPLES {
            self.samples.clear();
            let tail = &incoming[incoming.len() - MAX_QUEUED_SAMPLES..];
            self.samples.extend(tail.iter().copied());
        } else {
            let overflow = (self.samples.len() + incoming.len()).saturating_sub(MAX_QUEUED_SAMPLES);
            if overflow > 0 {
                self.samples.drain(..overflow);
            }
            self.samples.extend(incoming.iter().copied());
        }
        true
    }

    fn take_chunk(&mut self, max_len: usize) -> Vec<f32> {
        let n = self.samples.len().min(max_len);
        self.samples.drain(..n).collect()
    }
}

struct SharedQueue {
    state: Mutex<AudioQueue>,
    cv: Condvar,
}

impl SharedQueue {
    fn new() -> Self {
        Self {
            state: Mutex::new(AudioQueue::default()),
            cv: Condvar::new(),
        }
    }

    fn push(&self, samples: &[f32]) -> bool {
        let Ok(mut q) = self.state.lock() else {
            return false;
        };
        let ok = q.push_samples(samples);
        if ok && !samples.is_empty() {
            self.cv.notify_one();
        }
        ok
    }

    fn finish(&self) -> bool {
        let Ok(mut q) = self.state.lock() else {
            return false;
        };
        if q.finished || q.cancelled {
            return false;
        }
        q.finished = true;
        self.cv.notify_one();
        true
    }

    /// Atomically marks the queue finished only if it is still empty, so newly
    /// arrived audio during inference is never discarded by auto-stop.
    fn finish_if_empty(&self) -> bool {
        let Ok(mut q) = self.state.lock() else {
            return false;
        };
        if q.finished || q.cancelled || !q.samples.is_empty() {
            return false;
        }
        q.finished = true;
        self.cv.notify_one();
        true
    }

    fn cancel(&self) {
        if let Ok(mut q) = self.state.lock() {
            q.cancelled = true;
            q.samples.clear();
            self.cv.notify_one();
        }
    }

    fn is_cancelled(&self) -> bool {
        self.state.lock().map(|q| q.cancelled).unwrap_or(true)
    }
}

pub struct Runner {
    queue: Arc<SharedQueue>,
    pcm_carry: Mutex<Option<u8>>,
}

impl Runner {
    pub fn spawn(
        config: StartConfig,
        emit: Arc<dyn Fn(AsrOutbound) + Send + Sync>,
    ) -> Result<Self, String> {
        #[cfg(not(target_os = "linux"))]
        if config.native_capture {
            return Err("native capture is only available on Linux".into());
        }

        let queue = Arc::new(SharedQueue::new());
        let worker_queue = Arc::clone(&queue);
        thread::Builder::new()
            .name("fl-pi-asr".into())
            .spawn(move || run_worker(config, worker_queue, emit))
            .map_err(|e| format!("spawn asr worker: {e}"))?;

        Ok(Self {
            queue,
            pcm_carry: Mutex::new(None),
        })
    }

    pub fn push_pcm16(&self, bytes: &[u8]) -> bool {
        if bytes.is_empty() {
            return true;
        }
        let Ok(mut carry) = self.pcm_carry.lock() else {
            return false;
        };
        let samples = pcm16le_stream_to_f32(bytes, &mut carry);
        drop(carry);
        if samples.is_empty() {
            return true;
        }
        self.queue.push(&samples)
    }

    pub fn finish(&self) -> bool {
        self.queue.finish()
    }

    pub fn cancel(&self) {
        self.queue.cancel();
    }
}

impl Drop for Runner {
    fn drop(&mut self) {
        // Non-blocking: signal the detached worker to stop capture and exit so
        // Dart's UI isolate is never stalled on model loading or inference.
        self.queue.cancel();
    }
}

fn run_worker(
    config: StartConfig,
    queue: Arc<SharedQueue>,
    emit: Arc<dyn Fn(AsrOutbound) + Send + Sync>,
) {
    // Open native capture on the worker thread (before loading models) so audio
    // hardware init never blocks the UI thread and initial syllables are queued.
    #[cfg(target_os = "linux")]
    let mut capture = if config.native_capture {
        let cap_queue = Arc::clone(&queue);
        match capture_linux::LinuxCapture::start(SAMPLE_RATE, move |samples| {
            let _ = cap_queue.push(samples);
        }) {
            Ok(c) => Some(c),
            Err(message) => {
                emit(AsrOutbound::Error { message });
                emit(AsrOutbound::Done);
                return;
            }
        }
    } else {
        None
    };

    if queue.is_cancelled() {
        #[cfg(target_os = "linux")]
        drop(capture.take());
        emit(AsrOutbound::Done);
        return;
    }

    let threads = default_threads();
    let models = match load_or_cached(
        &config.asr_path,
        &config.vad_path,
        config.para_path.as_deref(),
        threads,
    ) {
        Ok(m) => m,
        Err(message) => {
            #[cfg(target_os = "linux")]
            drop(capture.take());
            emit(AsrOutbound::Error { message });
            emit(AsrOutbound::Done);
            return;
        }
    };

    if queue.is_cancelled() {
        #[cfg(target_os = "linux")]
        drop(capture.take());
        emit(AsrOutbound::Done);
        return;
    }

    let t0 = Instant::now();
    let mut session = match Session::new(
        &models,
        &config.lang,
        Options {
            clock: Some(Box::new(move || t0.elapsed().as_secs_f64())),
            beam: DEFAULT_BEAM,
            ..Options::default()
        },
    ) {
        Ok(s) => s,
        Err(message) => {
            #[cfg(target_os = "linux")]
            drop(capture.take());
            emit(AsrOutbound::Error { message });
            emit(AsrOutbound::Done);
            return;
        }
    };

    if !config.hotwords.is_empty() {
        let refs: Vec<&str> = config
            .hotwords
            .iter()
            .map(String::as_str)
            .filter(|s| !s.trim().is_empty())
            .collect();
        if !refs.is_empty() {
            session.set_context_phrases(&refs, DEFAULT_CONTEXT_SCORE);
        }
    }

    emit(AsrOutbound::Ready);

    let mut committed: Vec<Word> = Vec::new();
    let mut partial: Vec<Word> = Vec::new();
    let mut last_emitted: Option<(String, String)> = None;
    let mut last_level_at = Instant::now()
        .checked_sub(LEVEL_INTERVAL)
        .unwrap_or_else(Instant::now);

    let mut handle_events = |events: Vec<Event>, is_final: bool| -> bool {
        let mut changed = is_final;
        if is_final {
            partial.clear();
        }
        for ev in events {
            match ev {
                Event::Commit(ws) => {
                    committed.extend(ws);
                    partial.clear();
                    changed = true;
                }
                Event::Replace(ws) => {
                    committed = ws;
                    partial.clear();
                    changed = true;
                }
                Event::Partial { open, tail } => {
                    partial.clear();
                    partial.extend(open);
                    partial.extend(tail);
                    changed = true;
                }
                Event::Eou { .. } => {}
            }
        }
        let has_text = !committed.is_empty() || !partial.is_empty();
        if !changed {
            return has_text;
        }
        let committed_text = render_words(&committed);
        let full_text = render_joined(&committed, &partial);
        let key = (committed_text.clone(), full_text.clone());
        if is_final || last_emitted.as_ref() != Some(&key) {
            last_emitted = Some(key);
            emit(AsrOutbound::Transcript {
                committed: committed_text,
                text: full_text,
                is_final,
            });
        }
        has_text
    };

    'worker: loop {
        let (chunk, mut should_finish, should_cancel) = {
            let Ok(mut q) = queue.state.lock() else {
                break 'worker;
            };
            while !q.cancelled && !q.finished && q.samples.is_empty() {
                let Ok(guard) = queue.cv.wait(q) else {
                    break 'worker;
                };
                q = guard;
            }
            if q.cancelled {
                (Vec::new(), false, true)
            } else if !q.samples.is_empty() {
                let chunk = q.take_chunk(DECODE_CHUNK_SAMPLES);
                let done_draining = q.finished && q.samples.is_empty();
                (chunk, done_draining, false)
            } else {
                (Vec::new(), q.finished, false)
            }
        };

        if should_cancel {
            #[cfg(target_os = "linux")]
            drop(capture.take());
            emit(AsrOutbound::Done);
            return;
        }

        if !chunk.is_empty() {
            if last_level_at.elapsed() >= LEVEL_INTERVAL {
                last_level_at = Instant::now();
                emit(AsrOutbound::Level { rms: compute_rms(&chunk) });
            }
            let events = session.push(&chunk);
            if queue.is_cancelled() {
                #[cfg(target_os = "linux")]
                drop(capture.take());
                emit(AsrOutbound::Done);
                return;
            }
            let has_text = handle_events(events, false);
            if !should_finish
                && should_auto_stop(has_text, session.in_utterance(), session.quiet_secs())
                && queue.finish_if_empty()
            {
                should_finish = true;
            }
        }

        if should_finish {
            // Stop hardware capture before running the final pass.
            #[cfg(target_os = "linux")]
            drop(capture.take());
            let events = session.finish();
            if !queue.is_cancelled() {
                let _ = handle_events(events, true);
            }
            emit(AsrOutbound::Done);
            return;
        }
    }

    #[cfg(target_os = "linux")]
    drop(capture.take());
    emit(AsrOutbound::Done);
}

pub(crate) fn should_auto_stop(has_text: bool, in_utterance: bool, quiet_secs: f32) -> bool {
    if has_text {
        (!in_utterance && quiet_secs >= AUTO_STOP_AFTER_EOU_SECS)
            || quiet_secs >= AUTO_STOP_AFTER_SPEECH_SECS
    } else {
        quiet_secs >= AUTO_STOP_INITIAL_SILENCE_SECS
    }
}

pub(crate) fn pcm16le_stream_to_f32(bytes: &[u8], carry: &mut Option<u8>) -> Vec<f32> {
    let mut out = Vec::with_capacity((bytes.len() + usize::from(carry.is_some())) / 2);
    let mut slice = bytes;
    if let Some(prev) = carry.take() {
        if let Some((&first, rest)) = slice.split_first() {
            let s = i16::from_le_bytes([prev, first]);
            out.push(f32::from(s) / 32768.0);
            slice = rest;
        } else {
            *carry = Some(prev);
            return out;
        }
    }
    let (chunks, rem) = slice.as_chunks::<2>();
    for chunk in chunks {
        let s = i16::from_le_bytes(*chunk);
        out.push(f32::from(s) / 32768.0);
    }
    if let Some(&odd) = rem.first() {
        *carry = Some(odd);
    }
    out
}

pub(crate) fn compute_rms(samples: &[f32]) -> f32 {
    if samples.is_empty() {
        return 0.0;
    }
    let sum_sq: f64 = samples.iter().map(|&s| f64::from(s) * f64::from(s)).sum();
    let rms = (sum_sq / samples.len() as f64).sqrt() as f32;
    rms.clamp(0.0, 1.0)
}

pub(crate) fn render_words(words: &[Word]) -> String {
    let mut out = String::new();
    append_words(&mut out, words);
    out
}

pub(crate) fn render_joined(committed: &[Word], partial: &[Word]) -> String {
    let mut out = String::new();
    append_words(&mut out, committed);
    append_words(&mut out, partial);
    out
}

fn append_words(out: &mut String, words: &[Word]) {
    for w in words {
        if !w.join && !out.is_empty() && !out.ends_with('\n') {
            out.push(' ');
        }
        out.push_str(&w.text);
    }
}

#[cfg(test)]
mod tests {
    use std::sync::mpsc;

    use super::*;

    fn word(text: &str, join: bool) -> Word {
        Word { text: text.into(), start: 0.0, end: 0.1, join }
    }

    #[test]
    fn pcm16le_conversion_handles_extremes_and_odd_chunk_boundaries() {
        let mut carry = None;
        let first = pcm16le_stream_to_f32(&[0x00, 0x00, 0x00, 0x80, 0xff], &mut carry);
        assert_eq!(first, vec![0.0, -1.0]);
        assert_eq!(carry, Some(0xff));
        let second = pcm16le_stream_to_f32(&[0x7f], &mut carry);
        assert_eq!(second.len(), 1);
        assert!((second[0] - 32767.0 / 32768.0).abs() < 1e-6);
        assert_eq!(carry, None);
    }

    #[test]
    fn render_joined_respects_join_flag_for_cjk_and_latin() {
        let committed = [word("Hello,", false)];
        let partial = [word("world.", false)];
        assert_eq!(render_joined(&committed, &partial), "Hello, world.");

        let zh_c = [word("你", true), word("好", true)];
        let zh_p = [word("世", true), word("界", true)];
        assert_eq!(render_joined(&zh_c, &zh_p), "你好世界");

        let with_nl = [word("First.", false), word("\n\n", true)];
        let next = [word("Second.", false)];
        assert_eq!(render_joined(&with_nl, &next), "First.\n\nSecond.");
    }

    #[test]
    fn rms_is_bounded() {
        assert_eq!(compute_rms(&[]), 0.0);
        assert_eq!(compute_rms(&[0.0; 16]), 0.0);
        assert!((compute_rms(&[0.5, -0.5, 0.5, -0.5]) - 0.5).abs() < 1e-6);
        assert_eq!(compute_rms(&[2.0, -2.0]), 1.0);
    }

    #[test]
    fn audio_queue_drops_oldest_and_keeps_newest_when_full() {
        let mut q = AudioQueue::default();
        let first = vec![1.0_f32; MAX_QUEUED_SAMPLES - 10];
        let second = vec![2.0_f32; 50];
        assert!(q.push_samples(&first));
        assert!(q.push_samples(&second));
        assert_eq!(q.samples.len(), MAX_QUEUED_SAMPLES);
        // Last 50 samples must be the newest ones (2.0).
        let tail: Vec<f32> = q.samples.iter().rev().take(50).copied().collect();
        assert!(tail.iter().all(|&s| s == 2.0));
        assert_eq!(q.samples.front().copied(), Some(1.0));
    }

    #[test]
    fn auto_stop_respects_eou_and_initial_silence() {
        // Closed utterance with text stops once EOU silence threshold is met.
        assert!(!should_auto_stop(true, false, 1.5));
        assert!(should_auto_stop(true, false, 1.6));
        // Open utterance (speaker pausing mid-thought) waits for fallback threshold.
        assert!(!should_auto_stop(true, true, 1.6));
        assert!(!should_auto_stop(true, true, 3.4));
        assert!(should_auto_stop(true, true, 3.5));
        // No text yet gives a longer window before timing out.
        assert!(!should_auto_stop(false, false, 5.0));
        assert!(should_auto_stop(false, false, 8.0));
    }

    #[test]
    fn missing_model_emits_error_and_done() {
        let (tx, rx) = mpsc::channel();
        let runner = Runner::spawn(
            StartConfig {
                asr_path: "/nonexistent/model.tzf".into(),
                vad_path: "/nonexistent/silero_vad.onnx".into(),
                para_path: None,
                lang: "en".into(),
                hotwords: vec![],
                native_capture: false,
            },
            Arc::new(move |ev| {
                let _ = tx.send(ev);
            }),
        )
        .unwrap();

        let mut events = Vec::new();
        while let Ok(ev) = rx.recv_timeout(Duration::from_secs(2)) {
            let done = matches!(ev, AsrOutbound::Done);
            events.push(ev);
            if done {
                break;
            }
        }
        drop(runner);
        assert!(events.iter().any(|e| matches!(e, AsrOutbound::Error { .. })));
        assert!(matches!(events.last(), Some(AsrOutbound::Done)));
    }
}
