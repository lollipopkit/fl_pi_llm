import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:flutter/foundation.dart';
import 'package:fl_pi_llm_ui/src/asr/capture.dart';
import 'package:fl_pi_llm_ui/src/asr/engine.dart';
import 'package:fl_pi_llm_ui/src/asr/models.dart';

/// Cross-platform on-device speech recognition powered by vendored TinyASR
/// (Rust FRB + Silero VAD + EOU) with on-demand pack downloads.
final class TinyAsrEngine implements VoiceAsrEngine {
  /// Test hook: custom audio capture factory.
  @visibleForTesting
  static AsrAudioCapture Function() captureFactory = RecordAudioCapture.new;

  @override
  String get id => 'tinyasr';

  @override
  bool get isSystemManaged => false;

  @override
  Future<bool> isAvailableFor(AsrLang lang) async => true;

  @override
  Future<bool> isReadyFor(AsrLang lang) async {
    return await AsrModelManager.installedFiles(lang) != null;
  }

  @override
  Future<void> ensureReady(
    AsrLang lang, {
    required void Function(double? fraction) onProgress,
  }) async {
    void forward() {
      final dl = AsrModelManager.download.value;
      if (dl != null && dl.langCode == lang.code) {
        onProgress(dl.fraction);
      }
    }

    AsrModelManager.download.addListener(forward);
    try {
      await AsrModelManager.ensureInstalled(lang);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        throw const VoiceCancelledException();
      }
      rethrow;
    } finally {
      AsrModelManager.download.removeListener(forward);
    }
  }

  @override
  void cancelInstall() {
    AsrModelManager.cancelDownload();
  }

  @override
  Future<void> deleteAssets(AsrLang lang) async {
    await AsrModelManager.deletePack(lang.pack);
  }

  @override
  Future<VoiceAsrSession> start({
    required AsrLang lang,
    required List<String> hotwords,
  }) async {
    final files = await AsrModelManager.installedFiles(lang);
    if (files == null) {
      throw StateError('TinyASR model pack "${lang.pack}" is not installed');
    }

    final nativeCapture = await LlmAsr.hasNativeCapture();
    AsrAudioCapture? capture;
    if (!nativeCapture) {
      capture = captureFactory();
      final ok = await capture.hasPermission();
      if (!ok) {
        await capture.dispose();
        throw const VoicePermissionDeniedException();
      }
    }

    LlmAsrSession? session;
    _TinyAsrSession? wrapped;
    try {
      session = await LlmAsr.start(
        asrPath: files.asrPath,
        vadPath: files.vadPath,
        paraPath: files.paraPath,
        lang: lang.code,
        hotwords: hotwords,
        nativeCapture: nativeCapture,
      );
      wrapped = _TinyAsrSession(session, capture);
      await wrapped.startCapture();
      return wrapped;
    } catch (_) {
      if (wrapped != null) {
        await wrapped.dispose();
      } else {
        session?.dispose();
        await capture?.dispose();
      }
      rethrow;
    }
  }

  @override
  void cancelPendingStart() {}

  @override
  Future<void> unloadIdle() => LlmAsr.unloadModels();
}

final class _TinyAsrSession implements VoiceAsrSession {
  _TinyAsrSession(this._session, this._capture) {
    _eventSub = _session.events.listen(
      _onAsrEvent,
      onError: (Object e, StackTrace s) {
        Loggers.app.warning('TinyASR event stream error', e, s);
        if (!_controller.isClosed) {
          _controller.add(VoiceEvent(kind: VoiceEventKind.error, error: '$e'));
          _controller.add(const VoiceEvent(kind: VoiceEventKind.done));
          unawaited(_closeAll());
        }
      },
      onDone: () {
        if (!_controller.isClosed) {
          unawaited(_closeAll());
        }
      },
    );
  }

  final LlmAsrSession _session;
  AsrAudioCapture? _capture;
  // Single-subscription controller buffers early ready/error events until attached.
  final _controller = StreamController<VoiceEvent>();
  StreamSubscription<AsrStreamEvent>? _eventSub;
  StreamSubscription<Uint8List>? _audioSub;
  var _disposed = false;

  @override
  Stream<VoiceEvent> get events => _controller.stream;

  Future<void> startCapture() async {
    final cap = _capture;
    if (cap == null) return;
    final stream = await cap.start();
    if (_disposed) {
      await cap.dispose();
      return;
    }
    _audioSub = stream.listen(
      (chunk) {
        if (!_disposed) _session.pushPcm16(chunk);
      },
      onError: (Object e, StackTrace s) {
        Loggers.app.warning('Audio capture error', e, s);
        if (!_disposed && !_controller.isClosed) {
          _controller.add(VoiceEvent(kind: VoiceEventKind.error, error: '$e'));
          _controller.add(const VoiceEvent(kind: VoiceEventKind.done));
          unawaited(_closeAll());
        }
      },
      onDone: () {
        if (!_disposed) {
          unawaited(finish());
        }
      },
    );
  }

  void _onAsrEvent(AsrStreamEvent ev) {
    if (_disposed || _controller.isClosed) return;
    switch (ev.kind) {
      case AsrEventKind.ready:
        _controller.add(const VoiceEvent(kind: VoiceEventKind.ready));
      case AsrEventKind.level:
        _controller.add(VoiceEvent(kind: VoiceEventKind.level, level: ev.level));
      case AsrEventKind.transcript:
        _controller.add(
          VoiceEvent(
            kind: VoiceEventKind.transcript,
            committed: ev.committed,
            text: ev.text,
            isFinal: ev.isFinal,
          ),
        );
      case AsrEventKind.error:
        _controller.add(VoiceEvent(kind: VoiceEventKind.error, error: ev.error));
      case AsrEventKind.done:
        _controller.add(const VoiceEvent(kind: VoiceEventKind.done));
        unawaited(_stopAudioInput());
    }
  }

  Future<void> _stopAudioInput() async {
    final sub = _audioSub;
    _audioSub = null;
    await sub?.cancel();
    final cap = _capture;
    _capture = null;
    await cap?.dispose();
  }

  Future<void> _closeAll() async {
    await _stopAudioInput();
    final sub = _eventSub;
    _eventSub = null;
    await sub?.cancel();
    if (!_controller.isClosed) {
      // Do not await close() on a single-subscription controller: if nobody
      // ever subscribed (e.g. startCapture failed), its Future never completes.
      unawaited(_controller.close());
    }
  }

  @override
  Future<void> finish() async {
    if (_disposed) return;
    await _stopAudioInput();
    _session.finish();
  }

  @override
  Future<void> cancel() async {
    if (_disposed) return;
    _session.cancel();
    await _closeAll();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _session.dispose();
    await _closeAll();
  }
}
