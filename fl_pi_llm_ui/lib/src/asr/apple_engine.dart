import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:fl_pi_llm_ui/src/asr/engine.dart';
import 'package:fl_pi_llm_ui/src/asr/models.dart';

/// iOS 26+ / macOS 26+ on-device speech recognition powered by Apple's
/// `SpeechAnalyzer` + `SpeechTranscriber` + `SpeechDetector`.
final class AppleSpeechEngine implements VoiceAsrEngine {
  static const _method = MethodChannel('fl_pi_llm_ui/apple_speech');
  static const _events = EventChannel('fl_pi_llm_ui/apple_speech/events');

  static int _nextSessionId = 0;

  final Map<String, bool> _availabilityCache = {};
  Stream<Map<Object?, Object?>>? _sharedEvents;
  int? _pendingStartSessionId;

  @override
  String get id => 'apple_speech';

  @override
  bool get isSystemManaged => true;

  bool get _isDarwin => Platform.isIOS || Platform.isMacOS;

  Stream<Map<Object?, Object?>> get _eventStream {
    return _sharedEvents ??= _events
        .receiveBroadcastStream()
        .where((e) => e is Map)
        .cast<Map<Object?, Object?>>();
  }

  @override
  Future<bool> isAvailableFor(AsrLang lang) async {
    if (!_isDarwin) return false;
    final cached = _availabilityCache[lang.code];
    if (cached != null) return cached;
    try {
      final ok = await _method.invokeMethod<bool>(
        'isAvailable',
        {'locale': lang.code},
      );
      final available = ok ?? false;
      _availabilityCache[lang.code] = available;
      return available;
    } on MissingPluginException {
      _availabilityCache[lang.code] = false;
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> isReadyFor(AsrLang lang) async {
    if (!_isDarwin) return false;
    try {
      final ok = await _method.invokeMethod<bool>(
        'isInstalled',
        {'locale': lang.code},
      );
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> ensureReady(
    AsrLang lang, {
    required void Function(double? fraction) onProgress,
  }) async {
    if (!_isDarwin) {
      throw const VoiceBackendUnsupportedException('non-darwin');
    }
    StreamSubscription<Map<Object?, Object?>>? sub;
    try {
      sub = _eventStream.listen(
        (ev) {
          if (ev['kind'] == 'installProgress') {
            final raw = ev['fraction'];
            if (raw is num) {
              onProgress(raw >= 0 ? raw.toDouble().clamp(0.0, 1.0) : null);
            }
          }
        },
        onError: (Object _, StackTrace _) {},
      );
      await _method.invokeMethod<void>('installAsset', {'locale': lang.code});
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') {
        throw const VoiceCancelledException();
      }
      if (e.code == 'unavailable' || e.code == 'unsupported_locale') {
        _availabilityCache[lang.code] = false;
        throw VoiceBackendUnsupportedException(e.message ?? e.code);
      }
      rethrow;
    } on MissingPluginException {
      _availabilityCache[lang.code] = false;
      throw const VoiceBackendUnsupportedException('missing plugin');
    } finally {
      await sub?.cancel();
    }
  }

  @override
  void cancelInstall() {
    if (!_isDarwin) return;
    unawaited(_method.invokeMethod<void>('cancelInstall').catchError((_) {}));
  }

  @override
  Future<void> deleteAssets(AsrLang lang) async {
    // System-managed SpeechAnalyzer assets are shared across apps.
  }

  @override
  Future<VoiceAsrSession> start({
    required AsrLang lang,
    required List<String> hotwords,
  }) async {
    if (!_isDarwin) {
      throw const VoiceBackendUnsupportedException('non-darwin');
    }
    final sessionId = ++_nextSessionId;
    final session = _AppleSpeechSession(sessionId, _method, _eventStream);
    _pendingStartSessionId = sessionId;
    try {
      await _method.invokeMethod<void>('start', {
        'sessionId': sessionId,
        'locale': lang.code,
        'hotwords': hotwords,
      });
      return session;
    } on PlatformException catch (e) {
      await session.dispose();
      if (e.code == 'cancelled') {
        throw const VoiceCancelledException();
      }
      if (e.code == 'permission_denied') {
        throw const VoicePermissionDeniedException();
      }
      if (e.code == 'unavailable' || e.code == 'unsupported_locale') {
        _availabilityCache[lang.code] = false;
        throw VoiceBackendUnsupportedException(e.message ?? e.code);
      }
      rethrow;
    } on MissingPluginException {
      await session.dispose();
      _availabilityCache[lang.code] = false;
      throw const VoiceBackendUnsupportedException('missing plugin');
    } catch (_) {
      await session.dispose();
      rethrow;
    } finally {
      if (_pendingStartSessionId == sessionId) {
        _pendingStartSessionId = null;
      }
    }
  }

  @override
  void cancelPendingStart() {
    final pending = _pendingStartSessionId;
    if (!_isDarwin || pending == null) return;
    unawaited(
      _method.invokeMethod<void>('cancel', {'sessionId': pending}).catchError((_) {}),
    );
  }

  @override
  Future<void> unloadIdle() async {
    if (!_isDarwin) return;
    try {
      await _method.invokeMethod<void>('unloadIdle');
    } on MissingPluginException {
      // Ignore in test environments.
    } on PlatformException {
      // Ignore best-effort cleanup errors.
    }
  }
}

final class _AppleSpeechSession implements VoiceAsrSession {
  _AppleSpeechSession(
    this._sessionId,
    this._method,
    Stream<Map<Object?, Object?>> rawEvents,
  ) {
    _sub = rawEvents.listen(
      _onRawEvent,
      onError: (Object e, StackTrace s) {
        if (!_ended && !_controller.isClosed) {
          _ended = true;
          _controller.add(VoiceEvent(kind: VoiceEventKind.error, error: '$e'));
          _controller.add(const VoiceEvent(kind: VoiceEventKind.done));
          unawaited(_closeStream());
        }
      },
    );
  }

  final int _sessionId;
  final MethodChannel _method;
  // Single-subscription controller buffers early events (e.g. ready/error)
  // emitted before VoiceDictation attaches its listener.
  final _controller = StreamController<VoiceEvent>();
  StreamSubscription<Map<Object?, Object?>>? _sub;
  var _disposed = false;
  var _ended = false;

  @override
  Stream<VoiceEvent> get events => _controller.stream;

  void _onRawEvent(Map<Object?, Object?> ev) {
    if (_disposed || _ended || _controller.isClosed) return;
    final evSession = (ev['sessionId'] as num?)?.toInt();
    if (evSession != null && evSession != _sessionId) return;

    switch (ev['kind']) {
      case 'ready':
        _controller.add(const VoiceEvent(kind: VoiceEventKind.ready));
      case 'level':
        final lvl = (ev['level'] as num?)?.toDouble() ?? 0.0;
        _controller.add(VoiceEvent(kind: VoiceEventKind.level, level: lvl));
      case 'transcript':
        _controller.add(
          VoiceEvent(
            kind: VoiceEventKind.transcript,
            committed: (ev['committed'] as String?) ?? '',
            text: (ev['text'] as String?) ?? '',
            isFinal: (ev['isFinal'] as bool?) ?? false,
          ),
        );
      case 'error':
        _controller.add(
          VoiceEvent(
            kind: VoiceEventKind.error,
            error: (ev['error'] as String?) ?? 'Speech recognition failed',
          ),
        );
      case 'done':
        _ended = true;
        _controller.add(const VoiceEvent(kind: VoiceEventKind.done));
        unawaited(_closeStream());
    }
  }

  Future<void> _closeStream() async {
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    if (!_controller.isClosed) {
      // Do not await close() on a single-subscription controller: if nobody
      // ever subscribed (e.g. startup failed), its Future never completes.
      unawaited(_controller.close());
    }
  }

  @override
  Future<void> finish() async {
    if (_disposed || _ended) return;
    try {
      await _method.invokeMethod<void>('finish', {'sessionId': _sessionId});
    } on PlatformException {
      // Ignore if already ended.
    } on MissingPluginException {
      // Ignore in test environments.
    }
  }

  @override
  Future<void> cancel() async {
    if (_disposed) return;
    final shouldNotifyNative = !_ended;
    _ended = true;
    await _closeStream();
    if (shouldNotifyNative) {
      try {
        await _method.invokeMethod<void>('cancel', {'sessionId': _sessionId});
      } catch (_) {}
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final shouldNotifyNative = !_ended;
    _ended = true;
    await _closeStream();
    if (shouldNotifyNative) {
      try {
        await _method.invokeMethod<void>('cancel', {'sessionId': _sessionId});
      } catch (_) {}
    }
  }
}
