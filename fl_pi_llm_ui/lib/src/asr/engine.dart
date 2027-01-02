import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:fl_pi_llm_ui/src/asr/apple_engine.dart';
import 'package:fl_pi_llm_ui/src/asr/models.dart';
import 'package:fl_pi_llm_ui/src/asr/tinyasr_engine.dart';

/// Unified event kind emitted by any [VoiceAsrSession] backend.
enum VoiceEventKind {
  ready,
  transcript,
  level,
  error,
  done,
}

/// One streaming event from a [VoiceAsrSession].
final class VoiceEvent {
  const VoiceEvent({
    required this.kind,
    this.committed = '',
    this.text = '',
    this.isFinal = false,
    this.level = 0.0,
    this.error = '',
  });

  final VoiceEventKind kind;
  final String committed;
  final String text;
  final bool isFinal;
  final double level;
  final String error;
}

/// Thrown by [VoiceAsrEngine.start] when microphone access is denied.
final class VoicePermissionDeniedException implements Exception {
  const VoicePermissionDeniedException();

  @override
  String toString() => 'VoicePermissionDeniedException';
}

/// Thrown when an asset install is cancelled by the user.
final class VoiceCancelledException implements Exception {
  const VoiceCancelledException();

  @override
  String toString() => 'VoiceCancelledException';
}

/// Thrown when a backend cannot handle the requested locale at runtime and the
/// router should fall back to the next available backend.
final class VoiceBackendUnsupportedException implements Exception {
  const VoiceBackendUnsupportedException([this.message = '']);

  final String message;

  @override
  String toString() => 'VoiceBackendUnsupportedException($message)';
}

/// Active asset download/install progress across any backend.
final class VoiceInstallProgress {
  const VoiceInstallProgress({
    required this.langCode,
    required this.engineId,
    this.fraction,
  });

  final String langCode;
  final String engineId;

  /// `0.0..1.0`, or null while indeterminate.
  final double? fraction;
}

/// Per-language resolved backend & installation state for UI pickers.
final class VoiceLangStatus {
  const VoiceLangStatus({
    required this.lang,
    required this.engine,
    required this.installed,
  });

  final AsrLang lang;
  final VoiceAsrEngine engine;
  final bool installed;
}

/// One live streaming speech-recognition session owned by a backend.
abstract interface class VoiceAsrSession {
  Stream<VoiceEvent> get events;

  /// Stops capturing audio and flushes any remaining words.
  Future<void> finish();

  /// Aborts immediately without waiting for a final pass.
  Future<void> cancel();

  /// Releases session resources (idempotent).
  Future<void> dispose();
}

/// Pluggable on-device speech recognition backend (Apple SpeechAnalyzer on
/// iOS/macOS 26+, TinyASR fallback everywhere else).
abstract interface class VoiceAsrEngine {
  /// Stable identifier (`'apple_speech'`, `'tinyasr'`, ...).
  String get id;

  /// True when assets are managed by the OS (cannot be deleted by the app and
  /// do not use the TinyASR mirror/pack size).
  bool get isSystemManaged;

  /// Whether this backend supports [lang] on the current OS/device.
  Future<bool> isAvailableFor(AsrLang lang);

  /// Whether assets for [lang] are already installed locally.
  Future<bool> isReadyFor(AsrLang lang);

  /// Downloads/installs assets for [lang], reporting `0..1` (or `null`) via
  /// [onProgress]. Throws [VoiceCancelledException] if cancelled.
  Future<void> ensureReady(
    AsrLang lang, {
    required void Function(double? fraction) onProgress,
  });

  /// Cancels an active [ensureReady] call, if any.
  void cancelInstall();

  /// Deletes locally cached assets for [lang] if supported by this backend.
  Future<void> deleteAssets(AsrLang lang);

  /// Starts live streaming recognition for [lang] with optional [hotwords].
  /// Throws [VoicePermissionDeniedException] if mic permission is denied.
  Future<VoiceAsrSession> start({
    required AsrLang lang,
    required List<String> hotwords,
  });

  /// Aborts an in-flight [start] call before it returns a session.
  void cancelPendingStart();

  /// Releases idle in-memory weights to save RAM.
  Future<void> unloadIdle();
}

/// Resolves the best [VoiceAsrEngine] for each language (Apple SpeechAnalyzer
/// when supported, otherwise TinyASR) and coordinates unified asset installs.
final class VoiceAsrRouter {
  VoiceAsrRouter._();

  static final List<VoiceAsrEngine> _defaultEngines = <VoiceAsrEngine>[
    AppleSpeechEngine(),
    TinyAsrEngine(),
  ];

  /// Test hook to replace the ordered backend list.
  @visibleForTesting
  static List<VoiceAsrEngine>? enginesOverride;

  static List<VoiceAsrEngine> get engines => enginesOverride ?? _defaultEngines;

  /// Notifies listeners when installed assets or active backend state change.
  static final changes = ValueNotifier<int>(0);

  /// Non-null while any backend is installing/downloading assets.
  static final installProgress = ValueNotifier<VoiceInstallProgress?>(null);

  static VoiceAsrEngine? _installingEngine;
  static Future<VoiceAsrEngine>? _inFlightInstall;
  static String? _inFlightLangCode;
  static bool _installCancelled = false;
  static bool _listeningTinyAsr = false;

  static void _ensureTinyAsrBridge() {
    if (_listeningTinyAsr) return;
    _listeningTinyAsr = true;
    AsrModelManager.changes.addListener(notifyChanged);
  }

  static void notifyChanged() {
    changes.value++;
  }

  /// Picks the highest-priority backend that supports [lang].
  static Future<VoiceAsrEngine> resolve(AsrLang lang) async {
    _ensureTinyAsrBridge();
    final list = engines;
    for (final engine in list) {
      if (await engine.isAvailableFor(lang)) {
        return engine;
      }
    }
    return list.last;
  }

  /// Resolves the fallback engine after [failed], if one exists.
  static Future<VoiceAsrEngine?> fallbackAfter(
    VoiceAsrEngine failed,
    AsrLang lang,
  ) async {
    final list = engines;
    final idx = list.indexWhere((e) => e.id == failed.id);
    if (idx < 0) return null;
    for (var i = idx + 1; i < list.length; i++) {
      if (await list[i].isAvailableFor(lang)) {
        return list[i];
      }
    }
    return null;
  }

  /// Resolves backend and installation status for [lang].
  static Future<VoiceLangStatus> statusOf(AsrLang lang) async {
    final engine = await resolve(lang);
    final installed = await engine.isReadyFor(lang);
    return VoiceLangStatus(lang: lang, engine: engine, installed: installed);
  }

  /// Resolves backend and installation status for all [langs] in parallel.
  static Future<Map<String, VoiceLangStatus>> statusForAll(
    Iterable<AsrLang> langs,
  ) async {
    _ensureTinyAsrBridge();
    final entries = await Future.wait(
      langs.map((l) async => MapEntry(l.code, await statusOf(l))),
    );
    return Map<String, VoiceLangStatus>.fromEntries(entries);
  }

  /// Ensures assets for [lang] are installed on the resolved backend, falling
  /// back to the next backend if the primary reports unsupported at runtime.
  static Future<VoiceAsrEngine> ensureReady(AsrLang lang) async {
    _ensureTinyAsrBridge();
    if (_inFlightInstall != null) {
      if (_inFlightLangCode == lang.code) {
        return _inFlightInstall!;
      }
      throw StateError('Another speech model download is already in progress');
    }

    final future = _runEnsureReady(lang);
    _inFlightInstall = future;
    _inFlightLangCode = lang.code;
    try {
      return await future;
    } finally {
      if (identical(_inFlightInstall, future)) {
        _inFlightInstall = null;
        _inFlightLangCode = null;
      }
    }
  }

  static Future<VoiceAsrEngine> _runEnsureReady(AsrLang lang) async {
    _installCancelled = false;
    var engine = await resolve(lang);
    if (_installCancelled) throw const VoiceCancelledException();
    if (await engine.isReadyFor(lang)) {
      return engine;
    }

    try {
      while (true) {
        if (_installCancelled) throw const VoiceCancelledException();
        final current = engine;
        _installingEngine = current;
        installProgress.value = VoiceInstallProgress(
          langCode: lang.code,
          engineId: current.id,
        );
        try {
          await current.ensureReady(
            lang,
            onProgress: (fraction) {
              if (identical(_installingEngine, current)) {
                installProgress.value = VoiceInstallProgress(
                  langCode: lang.code,
                  engineId: current.id,
                  fraction: fraction,
                );
              }
            },
          );
          notifyChanged();
          return current;
        } on VoiceBackendUnsupportedException {
          if (_installCancelled) throw const VoiceCancelledException();
          final next = await fallbackAfter(current, lang);
          if (_installCancelled) throw const VoiceCancelledException();
          if (next == null) rethrow;
          engine = next;
          if (await engine.isReadyFor(lang)) {
            if (_installCancelled) throw const VoiceCancelledException();
            notifyChanged();
            return engine;
          }
        }
      }
    } finally {
      _installCancelled = false;
      _installingEngine = null;
      installProgress.value = null;
    }
  }

  /// Cancels any active asset installation.
  static void cancelInstall() {
    _installCancelled = true;
    _installingEngine?.cancelInstall();
  }

  /// Releases idle cached models across all backends.
  static Future<void> unloadAllIdle() async {
    for (final engine in engines) {
      try {
        await engine.unloadIdle();
      } catch (_) {}
    }
  }
}
