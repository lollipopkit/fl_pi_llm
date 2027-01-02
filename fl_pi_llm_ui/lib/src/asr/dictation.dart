import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/widgets.dart';
import 'package:fl_pi_llm_ui/src/asr/engine.dart';
import 'package:fl_pi_llm_ui/src/asr/models.dart';
import 'package:fl_pi_llm_ui/src/config.dart';

enum DictationPhase {
  idle,
  starting,
  listening,
  finishing,
}

final class DictationSnapshot {
  const DictationSnapshot({
    this.phase = DictationPhase.idle,
    this.level = 0.0,
    this.target,
  });

  final DictationPhase phase;
  final double level;

  /// The composer's controller currently receiving dictated text, if any.
  final TextEditingController? target;

  bool isActiveFor(TextEditingController controller) =>
      phase != DictationPhase.idle && identical(target, controller);
}

/// Inserts dictated [spoken] text between [prefix] and [suffix], adding a
/// space only when spaced-script tokens or trailing Western punctuation would
/// otherwise run together.
@visibleForTesting
TextEditingValue mergeDictatedText({
  required String prefix,
  required String suffix,
  required String spoken,
}) {
  if (spoken.isEmpty) {
    final full = '$prefix$suffix';
    return TextEditingValue(
      text: full,
      selection: TextSelection.collapsed(offset: prefix.length),
    );
  }
  final needBefore = _needsSpaceBetween(prefix, spoken);
  final needAfter = _needsSpaceBetween(spoken, suffix);
  final before = needBefore ? '$prefix ' : prefix;
  final insertedEnd = before.length + spoken.length;
  final after = needAfter ? ' $suffix' : suffix;
  return TextEditingValue(
    text: '$before$spoken$after',
    selection: TextSelection.collapsed(offset: insertedEnd),
  );
}

bool _needsSpaceBetween(String left, String right) {
  if (left.isEmpty || right.isEmpty) return false;
  final l = left.runes.last;
  final r = right.runes.first;
  if (_isWhitespace(l) || _isWhitespace(r)) return false;
  if (_isSpacedWord(l) && _isSpacedWord(r)) return true;
  if (_isWesternClosingPunct(l) && _isSpacedWord(r)) return true;
  return false;
}

bool _isWhitespace(int rune) =>
    rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D || rune == 0x3000;

bool _isWesternClosingPunct(int rune) =>
    rune == 0x2E || // .
    rune == 0x2C || // ,
    rune == 0x21 || // !
    rune == 0x3F || // ?
    rune == 0x3B || // ;
    rune == 0x3A || // :
    rune == 0x29 || // )
    rune == 0x5D; // ]

/// Letters and digits in spaced scripts (Latin incl. accents, Cyrillic, Greek,
/// Arabic/Hebrew/Devanagari, ASCII digits); excludes CJK/Kana/Thai/Lao/Khmer.
bool _isSpacedWord(int rune) {
  if ((rune >= 0x30 && rune <= 0x39) ||
      (rune >= 0x41 && rune <= 0x5A) ||
      (rune >= 0x61 && rune <= 0x7A)) {
    return true;
  }
  // Latin-1 Supplement / Latin Extended, Greek, Cyrillic, Armenian, Hebrew, Arabic, Devanagari.
  return (rune >= 0x00C0 && rune <= 0x024F) ||
      (rune >= 0x0370 && rune <= 0x058F) ||
      (rune >= 0x0590 && rune <= 0x06FF) ||
      (rune >= 0x0900 && rune <= 0x097F);
}

/// Coordinates live streaming dictation into one [TextEditingController] at a
/// time across pluggable [VoiceAsrEngine] backends, automatically unloading
/// cached weights after an idle timeout.
final class VoiceDictation {
  VoiceDictation._();

  /// Idle period after dictation ends before releasing cached ASR weights.
  static const idleUnloadAfter = Duration(seconds: 60);

  /// Live state observed by composer microphone buttons.
  static final state = ValueNotifier<DictationSnapshot>(const DictationSnapshot());

  static VoiceAsrSession? _session;
  static VoiceAsrEngine? _startingEngine;
  static StreamSubscription<VoiceEvent>? _eventSub;
  static Completer<void>? _doneCompleter;
  static Timer? _idleTimer;

  static TextEditingController? _controller;
  static String _prefix = '';
  static String _suffix = '';
  static String _lastWrittenText = '';
  static bool _hasSpoken = false;
  static void Function(String message)? _onError;
  static int _runId = 0;
  static int _startTicket = 0;

  /// Starts live dictation into [controller] using [engine] for [lang].
  /// Returns false if permission was denied, cancelled, or startup failed.
  static Future<bool> start({
    required TextEditingController controller,
    required AsrLang lang,
    required VoiceAsrEngine engine,
    void Function(String message)? onError,
    String? permissionDeniedMessage,
  }) async {
    final ticket = ++_startTicket;
    if (state.value.phase != DictationPhase.idle) {
      await stop();
      if (ticket != _startTicket) return false;
    }
    _idleTimer?.cancel();
    _idleTimer = null;

    final runId = ++_runId;
    _onError = onError;
    _controller = controller;
    _captureSelection(controller);

    state.value = DictationSnapshot(
      phase: DictationPhase.starting,
      target: controller,
    );

    VoiceAsrSession? session;
    try {
      final hotwords = LlmUi.asrHotwords();
      _startingEngine = engine;
      try {
        session = await _startWithFallback(
          engine: engine,
          lang: lang,
          hotwords: hotwords,
        );
      } finally {
        if (runId == _runId) _startingEngine = null;
      }
      if (runId != _runId) {
        await session.dispose();
        return false;
      }

      _session = session;
      _doneCompleter = Completer<void>();

      _eventSub = session.events.listen(
        (ev) => _handleEvent(runId, ev),
        onError: (Object e, StackTrace s) {
          Loggers.app.warning('ASR event stream error', e, s);
          if (runId == _runId) {
            _onError?.call('$e');
            unawaited(cancel());
          }
        },
        onDone: () {
          if (runId == _runId) {
            _completeDone();
            if (state.value.phase != DictationPhase.idle) {
              unawaited(_teardownIfCurrent(runId));
            }
          }
        },
      );

      if (runId == _runId && state.value.phase == DictationPhase.starting) {
        state.value = DictationSnapshot(
          phase: DictationPhase.listening,
          target: controller,
        );
      }
      return runId == _runId;
    } on VoiceCancelledException {
      if (runId == _runId) {
        _resetToIdle();
        _scheduleIdleUnload();
      }
      return false;
    } on VoicePermissionDeniedException {
      if (runId == _runId) {
        _resetToIdle();
        _scheduleIdleUnload();
        if (permissionDeniedMessage != null) {
          onError?.call(permissionDeniedMessage);
        }
      }
      return false;
    } catch (e, s) {
      Loggers.app.warning('Start voice dictation', e, s);
      if (runId == _runId) {
        await _teardownActive();
        onError?.call('$e');
      } else {
        await session?.dispose();
      }
      return false;
    }
  }

  static Future<VoiceAsrSession> _startWithFallback({
    required VoiceAsrEngine engine,
    required AsrLang lang,
    required List<String> hotwords,
  }) async {
    try {
      return await engine.start(lang: lang, hotwords: hotwords);
    } on VoiceBackendUnsupportedException {
      final fallback = await VoiceAsrRouter.fallbackAfter(engine, lang);
      if (fallback != null && await fallback.isReadyFor(lang)) {
        return fallback.start(lang: lang, hotwords: hotwords);
      }
      rethrow;
    }
  }

  /// Stops capturing audio and flushes the final transcript pass.
  static Future<void> stop() async {
    final runId = _runId;
    if (state.value.phase == DictationPhase.idle) return;
    if (state.value.phase == DictationPhase.starting && _session == null) {
      await cancel();
      return;
    }
    if (state.value.phase == DictationPhase.finishing) {
      await _doneCompleter?.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
      return;
    }
    state.value = DictationSnapshot(
      phase: DictationPhase.finishing,
      target: _controller,
    );

    final session = _session;
    try {
      if (session != null) {
        await session.finish();
        await _doneCompleter?.future.timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        );
      }
    } catch (e, s) {
      Loggers.app.warning('Stop voice dictation', e, s);
    } finally {
      if (runId == _runId) {
        await _teardownActive();
      }
    }
  }

  /// Aborts dictation immediately without waiting for a final pass.
  ///
  /// Invalidates any in-flight [start] call so microphone capture cannot open
  /// after cancellation.
  static Future<void> cancel() async {
    final pendingEngine = _startingEngine;
    _startingEngine = null;
    if (state.value.phase == DictationPhase.idle &&
        _session == null &&
        pendingEngine == null) {
      return;
    }
    _startTicket++;
    _runId++;
    pendingEngine?.cancelPendingStart();
    await _teardownActive();
  }

  /// Stops dictation if [controller] is being detached or disposed.
  static void detach(TextEditingController controller) {
    if (identical(_controller, controller)) {
      _controller = null;
      unawaited(cancel());
    }
  }

  static void _captureSelection(TextEditingController controller) {
    final text = controller.text;
    final sel = controller.selection;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(start, text.length) : text.length;
    _prefix = text.substring(0, start);
    _suffix = text.substring(end);
    _lastWrittenText = text;
    _hasSpoken = false;
  }

  static void _handleEvent(int runId, VoiceEvent ev) {
    if (runId != _runId) return;
    switch (ev.kind) {
      case VoiceEventKind.ready:
        if (state.value.phase == DictationPhase.starting) {
          state.value = DictationSnapshot(
            phase: DictationPhase.listening,
            target: _controller,
          );
        }
      case VoiceEventKind.level:
        if (state.value.phase == DictationPhase.listening) {
          state.value = DictationSnapshot(
            phase: DictationPhase.listening,
            level: ev.level,
            target: _controller,
          );
        }
      case VoiceEventKind.transcript:
        _applyTranscript(ev.text);
      case VoiceEventKind.error:
        final notify = _onError;
        _completeDone();
        unawaited(_teardownIfCurrent(runId).then((_) => notify?.call(ev.error)));
      case VoiceEventKind.done:
        _completeDone();
        if (state.value.phase == DictationPhase.listening ||
            state.value.phase == DictationPhase.starting) {
          unawaited(_teardownIfCurrent(runId));
        }
    }
  }

  static void _applyTranscript(String spoken) {
    final ctrl = _controller;
    if (ctrl == null) return;
    // Never wipe selected text when silence timeout emits an empty final transcript.
    if (spoken.isEmpty && !_hasSpoken) return;
    // If the user manually edited the field while dictating, yield to their
    // edits and stop overwriting rather than duplicating prior spoken text.
    if (ctrl.text != _lastWrittenText) {
      unawaited(cancel());
      return;
    }
    if (spoken.isNotEmpty) _hasSpoken = true;
    final next = mergeDictatedText(
      prefix: _prefix,
      suffix: _suffix,
      spoken: spoken,
    );
    _lastWrittenText = next.text;
    ctrl.value = next;
  }

  static void _completeDone() {
    final c = _doneCompleter;
    if (c != null && !c.isCompleted) c.complete();
  }

  static Future<void> _teardownIfCurrent(int runId) async {
    if (runId != _runId) return;
    await _teardownActive();
  }

  static Future<void> _teardownActive() async {
    final session = _session;
    _session = null;
    final sub = _eventSub;
    _eventSub = null;
    _completeDone();
    _doneCompleter = null;
    _resetToIdle();

    await sub?.cancel();
    await session?.dispose();
    _scheduleIdleUnload();
  }

  static void _resetToIdle() {
    _controller = null;
    _onError = null;
    state.value = const DictationSnapshot();
  }

  static void _scheduleIdleUnload() {
    _idleTimer?.cancel();
    _idleTimer = Timer(idleUnloadAfter, () {
      if (state.value.phase == DictationPhase.idle) {
        unawaited(
          VoiceAsrRouter.unloadAllIdle().catchError((Object e, StackTrace s) {
            Loggers.app.warning('Unload ASR models', e, s);
          }),
        );
      }
    });
  }
}
