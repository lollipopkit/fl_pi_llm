//! Safe Rust wrapper over `third_party/miniaudio/asr_capture_linux.c`.

use std::ffi::{CStr, c_char, c_int, c_void};

type CaptureCallback = extern "C" fn(samples: *const f32, count: usize, user: *mut c_void);

unsafe extern "C" {
    fn asr_capture_start(
        sample_rate: u32,
        cb: CaptureCallback,
        user: *mut c_void,
        out_handle: *mut *mut c_void,
        err: *mut c_char,
        err_len: usize,
    ) -> c_int;
    fn asr_capture_stop(handle: *mut c_void);
}

type BoxedSink = Box<dyn Fn(&[f32]) + Send + Sync>;

extern "C" fn trampoline(samples: *const f32, count: usize, user: *mut c_void) {
    if samples.is_null() || count == 0 || user.is_null() {
        return;
    }
    let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        // SAFETY: `user` points to a live `BoxedSink` owned by `LinuxCapture`
        // until `asr_capture_stop` joins the audio thread; `samples` is valid
        // for `count` f32 elements during this callback.
        let sink = unsafe { &*(user as *const BoxedSink) };
        let slice = unsafe { std::slice::from_raw_parts(samples, count) };
        sink(slice);
    }));
}

pub(crate) struct LinuxCapture {
    handle: *mut c_void,
    sink: *mut BoxedSink,
}

// SAFETY: `handle` is only touched on start/stop (`asr_capture_stop` joins the
// audio thread) and `sink` is Send + Sync.
unsafe impl Send for LinuxCapture {}

impl LinuxCapture {
    pub(crate) fn start<F>(sample_rate: u32, on_audio: F) -> Result<Self, String>
    where
        F: Fn(&[f32]) + Send + Sync + 'static,
    {
        let sink: Box<BoxedSink> = Box::new(Box::new(on_audio));
        let sink_ptr = Box::into_raw(sink);
        let mut handle: *mut c_void = std::ptr::null_mut();
        let mut err_buf = [0 as c_char; 256];
        let rc = unsafe {
            asr_capture_start(
                sample_rate,
                trampoline,
                sink_ptr as *mut c_void,
                &mut handle,
                err_buf.as_mut_ptr(),
                err_buf.len(),
            )
        };
        if rc != 0 || handle.is_null() {
            // SAFETY: callback was never started or already failed.
            unsafe { drop(Box::from_raw(sink_ptr)) };
            let msg = unsafe { CStr::from_ptr(err_buf.as_ptr()) }
                .to_string_lossy()
                .into_owned();
            return Err(if msg.is_empty() {
                "failed to start Linux audio capture".into()
            } else {
                msg
            });
        }
        Ok(Self { handle, sink: sink_ptr })
    }
}

impl Drop for LinuxCapture {
    fn drop(&mut self) {
        if !self.handle.is_null() {
            // SAFETY: stops and joins the audio thread before freeing `sink`.
            unsafe { asr_capture_stop(self.handle) };
            self.handle = std::ptr::null_mut();
        }
        if !self.sink.is_null() {
            // SAFETY: audio thread is joined; no callback can access `sink`.
            unsafe { drop(Box::from_raw(self.sink)) };
            self.sink = std::ptr::null_mut();
        }
    }
}
