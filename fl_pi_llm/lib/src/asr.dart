import 'dart:async';
import 'dart:typed_data';

import 'runtime.dart';
import 'rust/api/asr.dart' as rust;

export 'rust/api/asr.dart' show AsrEventKind, AsrStreamEvent;

/// On-device streaming speech recognition powered by `tinyasr` in Rust.
final class LlmAsr {
  const LlmAsr._();

  /// Whether this platform captures microphone audio inside Rust (`miniaudio`
  /// on Linux) instead of expecting PCM chunks pushed from Dart.
  static Future<bool> hasNativeCapture() async {
    await FlPiLlm.loadLibrary();
    return rust.asrHasNativeCapture();
  }

  /// Drops the cached speech recognition model to reclaim its RAM (~45 MiB).
  static Future<void> unloadModels() async {
    await FlPiLlm.loadLibrary();
    await rust.asrUnloadModels();
  }

  /// Starts a live dictation session.
  ///
  /// When [nativeCapture] is false, feed 16 kHz mono signed 16-bit LE PCM
  /// chunks via [LlmAsrSession.pushPcm16].
  static Future<LlmAsrSession> start({
    required String asrPath,
    required String vadPath,
    String? paraPath,
    required String lang,
    List<String> hotwords = const [],
    bool nativeCapture = false,
  }) async {
    await FlPiLlm.loadLibrary();
    final handle = rust.AsrSession();
    try {
      final events = handle.start(
        config: rust.AsrStartConfig(
          asrPath: asrPath,
          vadPath: vadPath,
          paraPath: paraPath,
          lang: lang,
          hotwords: hotwords,
          nativeCapture: nativeCapture,
        ),
      );
      return LlmAsrSession._(handle, events);
    } catch (_) {
      handle.dispose();
      rethrow;
    }
  }
}

/// One live dictation session backed by [rust.AsrSession].
final class LlmAsrSession {
  LlmAsrSession._(this._handle, this.events);

  final rust.AsrSession _handle;

  /// Stream of ready / transcript / level / error / done events.
  final Stream<rust.AsrStreamEvent> events;

  var _disposed = false;

  /// Feeds 16 kHz mono signed 16-bit LE PCM bytes into the session.
  bool pushPcm16(Uint8List bytes) {
    if (_disposed || bytes.isEmpty) return false;
    return _handle.pushPcm16(bytes: bytes);
  }

  /// Ends audio input and flushes the final full-context re-decode.
  bool finish() {
    if (_disposed) return false;
    return _handle.finish();
  }

  /// Aborts recognition immediately without waiting for a final pass.
  void cancel() {
    if (_disposed) return;
    _handle.cancel();
  }

  /// Releases the underlying Rust handle (stops capture and joins worker).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _handle.cancel();
    _handle.dispose();
  }
}
