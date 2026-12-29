import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

/// Platform microphone PCM stream (16 kHz mono signed 16-bit little-endian).
///
/// Used on iOS, macOS, Android and Windows via `record`. Linux captures audio
/// directly inside Rust via miniaudio (`LlmAsr.hasNativeCapture()`).
abstract interface class AsrAudioCapture {
  /// Checks (and requests on mobile/macOS) microphone recording permission.
  Future<bool> hasPermission();

  /// Starts streaming 16 kHz mono PCM16 LE chunks.
  Future<Stream<Uint8List>> start();

  /// Stops capturing audio. Safe to call multiple times.
  Future<void> stop();

  /// Releases underlying recorder resources.
  Future<void> dispose();
}

/// Default [AsrAudioCapture] backed by `package:record`.
final class RecordAudioCapture implements AsrAudioCapture {
  final _recorder = AudioRecorder();
  var _recording = false;
  var _disposed = false;

  static const _config = RecordConfig(
    encoder: AudioEncoder.pcm16bits,
    sampleRate: 16000,
    numChannels: 1,
    echoCancel: true,
    noiseSuppress: true,
  );

  @override
  Future<bool> hasPermission() async {
    if (_disposed) return false;
    return _recorder.hasPermission();
  }

  @override
  Future<Stream<Uint8List>> start() async {
    if (_disposed) {
      throw StateError('RecordAudioCapture has been disposed');
    }
    final stream = await _recorder.startStream(_config);
    if (_disposed) {
      try {
        await _recorder.stop();
      } catch (_) {}
      try {
        await _recorder.dispose();
      } catch (_) {}
      throw StateError('RecordAudioCapture disposed while starting');
    }
    _recording = true;
    return stream;
  }

  @override
  Future<void> stop() async {
    if (!_recording) return;
    _recording = false;
    try {
      await _recorder.stop();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}
