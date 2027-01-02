import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('mergeDictatedText', () {
    test('inserts into empty field with collapsed selection at end', () {
      final v = mergeDictatedText(prefix: '', suffix: '', spoken: '你好世界');
      expect(v.text, '你好世界');
      expect(v.selection, const TextSelection.collapsed(offset: 4));
    });

    test('inserts space between adjacent ASCII words but not CJK', () {
      final latin = mergeDictatedText(
        prefix: 'check',
        suffix: 'logs',
        spoken: 'nginx',
      );
      expect(latin.text, 'check nginx logs');
      expect(latin.selection, const TextSelection.collapsed(offset: 11));

      final cjk = mergeDictatedText(
        prefix: '查看',
        suffix: '日志',
        spoken: '服务器',
      );
      expect(cjk.text, '查看服务器日志');
      expect(cjk.selection, const TextSelection.collapsed(offset: 5));
    });

    test('preserves existing punctuation without double space', () {
      final v = mergeDictatedText(
        prefix: 'Hello, ',
        suffix: '!',
        spoken: 'world',
      );
      expect(v.text, 'Hello, world!');
      expect(v.selection, const TextSelection.collapsed(offset: 12));

      final afterPeriod = mergeDictatedText(
        prefix: 'Hello.',
        suffix: '',
        spoken: 'World',
      );
      expect(afterPeriod.text, 'Hello. World');

      final cyrillic = mergeDictatedText(
        prefix: 'Привет',
        suffix: '',
        spoken: 'мир',
      );
      expect(cyrillic.text, 'Привет мир');
    });

    test('handles empty spoken string without mutating prefix/suffix', () {
      final v = mergeDictatedText(prefix: 'abc', suffix: 'def', spoken: '');
      expect(v.text, 'abcdef');
      expect(v.selection, const TextSelection.collapsed(offset: 3));
    });
  });

  group('AsrModelManager', () {
    test('resolves default language from locale', () {
      expect(AsrModelManager.defaultForLocale(const Locale('zh', 'CN')).code, 'zh-Hans');
      expect(AsrModelManager.defaultForLocale(const Locale('zh', 'TW')).code, 'zh-Hant');
      expect(
        AsrModelManager.defaultForLocale(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')).code,
        'zh-Hant',
      );
      expect(AsrModelManager.defaultForLocale(const Locale('ja')).code, 'ja');
      expect(AsrModelManager.defaultForLocale(const Locale('en', 'US')).code, 'en');
      expect(AsrModelManager.defaultForLocale(const Locale('xx')).code, 'en');
    });

    test('downloads, gunzips, and atomically installs required model files', () async {
      final tmp = await Directory.systemTemp.createTemp('asr_model_mgr_test_');
      SqliteDb.openInMemory();
      addTearDown(() async {
        AsrModelManager.directoryOverride = null;
        AsrModelManager.dioOverride = null;
        SqliteDb.close();
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });

      final payloads = <String, List<int>>{
        '/silero_vad.onnx.gz': gzip.encode(List<int>.generate(64, (i) => i)),
        '/tinypar.tpar.gz': gzip.encode(List<int>.generate(32, (i) => i + 1)),
        '/zh.tzf.gz': gzip.encode(List<int>.generate(128, (i) => i + 2)),
      };
      final dio = Dio()..httpClientAdapter = _MemoryAdapter(payloads);

      AsrModelManager.directoryOverride = () async => tmp;
      AsrModelManager.dioOverride = dio;
      LlmStores.llm.asrMirror.set('https://asr.example.test');

      final zh = AsrModelManager.byCode('zh-Hans');
      expect(await AsrModelManager.installedFiles(zh), isNull);
      expect(await AsrModelManager.pendingDownloadMiB(zh), greaterThan(30));

      final files = await AsrModelManager.ensureInstalled(zh);
      expect(File(files.asrPath).lengthSync(), 128);
      expect(File(files.vadPath).lengthSync(), 64);
      expect(files.paraPath, isNotNull);
      expect(File(files.paraPath!).lengthSync(), 32);

      expect(await AsrModelManager.pendingDownloadMiB(zh), 0.0);
      expect(await AsrModelManager.installedPacks(), contains('zh'));

      // Shared zh pack satisfies zh-Hant without re-downloading.
      final zhHant = AsrModelManager.byCode('zh-Hant');
      expect(await AsrModelManager.installedFiles(zhHant), isNotNull);
    });
  });

  testWidgets('ComposerBox renders VoiceButton by default and respects voice: false', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ComposerBox(
            controller: ctrl,
            onSubmit: () {},
            button: const SizedBox(width: 32, height: 32),
          ),
        ),
      ),
    );
    expect(find.byType(VoiceButton), findsOneWidget);
    expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ComposerBox(
            controller: ctrl,
            onSubmit: () {},
            voice: false,
            button: const SizedBox(width: 32, height: 32),
          ),
        ),
      ),
    );
    expect(find.byType(VoiceButton), findsNothing);
  });

  group('VoiceAsrRouter & VoiceDictation', () {
    tearDown(() async {
      await VoiceDictation.cancel();
      VoiceAsrRouter.enginesOverride = null;
    });

    test('prefers primary available backend and falls back when unsupported', () async {
      final apple = _FakeEngine(
        id: 'apple_speech',
        isSystemManaged: true,
        supportedCodes: const {'zh-Hans', 'en'},
        readyCodes: const {'zh-Hans'},
      );
      final tiny = _FakeEngine(
        id: 'tinyasr',
        isSystemManaged: false,
        supportedCodes: const {'zh-Hans', 'en', 'yue'},
        readyCodes: const {'yue'},
      );
      VoiceAsrRouter.enginesOverride = [apple, tiny];

      final zh = AsrModelManager.byCode('zh-Hans');
      final yue = AsrModelManager.byCode('yue');
      final zhStatus = await VoiceAsrRouter.statusOf(zh);
      final yueStatus = await VoiceAsrRouter.statusOf(yue);

      expect(zhStatus.engine.id, 'apple_speech');
      expect(zhStatus.installed, isTrue);
      expect(yueStatus.engine.id, 'tinyasr');
      expect(yueStatus.installed, isTrue);

      // If primary throws VoiceBackendUnsupportedException during install,
      // router falls back to TinyASR automatically.
      final failingPrimary = _FakeEngine(
        id: 'apple_speech',
        isSystemManaged: true,
        supportedCodes: const {'en'},
        readyCodes: const {},
        failInstallUnsupported: true,
      );
      final en = AsrModelManager.byCode('en');
      VoiceAsrRouter.enginesOverride = [failingPrimary, tiny];
      final resolved = await VoiceAsrRouter.ensureReady(en);
      expect(resolved.id, 'tinyasr');
      expect(await tiny.isReadyFor(en), isTrue);
      // Fallback to an already-installed engine must also clear installProgress.
      final alreadyReadyFallback = _FakeEngine(
        id: 'tinyasr',
        isSystemManaged: false,
        supportedCodes: const {'ja'},
        readyCodes: const {'ja'},
      );
      final failingForJa = _FakeEngine(
        id: 'apple_speech',
        isSystemManaged: true,
        supportedCodes: const {'ja'},
        readyCodes: const {},
        failInstallUnsupported: true,
      );
      VoiceAsrRouter.enginesOverride = [failingForJa, alreadyReadyFallback];
      final jaResolved = await VoiceAsrRouter.ensureReady(AsrModelManager.byCode('ja'));
      expect(jaResolved.id, 'tinyasr');
      expect(VoiceAsrRouter.installProgress.value, isNull);
    });

    test('streams transcript, yields on manual edit, and resets on auto-stop done', () async {
      final session = _FakeSession();
      final engine = _FakeEngine(
        id: 'apple_speech',
        isSystemManaged: true,
        supportedCodes: const {'zh-Hans'},
        readyCodes: const {'zh-Hans'},
        nextSession: session,
      );
      VoiceAsrRouter.enginesOverride = [engine];

      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);

      final started = await VoiceDictation.start(
        controller: ctrl,
        lang: AsrModelManager.byCode('zh-Hans'),
        engine: engine,
      );
      expect(started, isTrue);
      expect(VoiceDictation.state.value.phase, DictationPhase.listening);

      session.emit(const VoiceEvent(kind: VoiceEventKind.transcript, text: '检查 nginx 日志'));
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.text, '检查 nginx 日志');

      // Engine auto-stops after trailing silence.
      session.emit(const VoiceEvent(kind: VoiceEventKind.done));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(VoiceDictation.state.value.phase, DictationPhase.idle);
      expect(session.disposed, isTrue);
    });

    test('empty final transcript on silence does not delete selected text, and stop survives finish errors', () async {
      final session = _FakeSession(throwOnFinish: true);
      final engine = _FakeEngine(
        id: 'apple_speech',
        isSystemManaged: true,
        supportedCodes: const {'en'},
        readyCodes: const {'en'},
        nextSession: session,
      );
      VoiceAsrRouter.enginesOverride = [engine];

      final ctrl = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'keep selected',
          selection: TextSelection(baseOffset: 5, extentOffset: 13),
        ),
      );
      addTearDown(ctrl.dispose);

      expect(
        await VoiceDictation.start(
          controller: ctrl,
          lang: AsrModelManager.byCode('en'),
          engine: engine,
        ),
        isTrue,
      );

      session.emit(const VoiceEvent(kind: VoiceEventKind.transcript, text: '', isFinal: true));
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.text, 'keep selected');

      // stop() must not throw even if session.finish() throws, and must reset to idle.
      await VoiceDictation.stop();
      expect(VoiceDictation.state.value.phase, DictationPhase.idle);
      expect(session.disposed, isTrue);
    });

    test('reports permission denied cleanly without throwing', () async {
      final engine = _FakeEngine(
        id: 'apple_speech',
        isSystemManaged: true,
        supportedCodes: const {'en'},
        readyCodes: const {'en'},
        denyPermission: true,
      );
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);

      String? reported;
      final ok = await VoiceDictation.start(
        controller: ctrl,
        lang: AsrModelManager.byCode('en'),
        engine: engine,
        permissionDeniedMessage: 'Microphone permission denied',
        onError: (m) => reported = m,
      );
      expect(ok, isFalse);
      expect(reported, 'Microphone permission denied');
      expect(VoiceDictation.state.value.phase, DictationPhase.idle);
    });

    test('AppleSpeechEngine.start failure disposes unsubscribed session without deadlocking', () async {
      final apple = AppleSpeechEngine();
      // In widget test environment (macOS host without registered native plugin),
      // start() hits MissingPluginException and disposes its unsubscribed single-
      // subscription StreamController; it must throw promptly rather than hang.
      await expectLater(
        apple
            .start(lang: AsrModelManager.byCode('en'), hotwords: const [])
            .timeout(const Duration(seconds: 2)),
        throwsA(isA<VoiceBackendUnsupportedException>()),
      );
    });
  });
}

final class _FakeSession implements VoiceAsrSession {
  _FakeSession({this.throwOnFinish = false});

  final bool throwOnFinish;
  final _ctrl = StreamController<VoiceEvent>.broadcast();
  var disposed = false;

  @override
  Stream<VoiceEvent> get events => _ctrl.stream;

  void emit(VoiceEvent ev) {
    if (!_ctrl.isClosed) _ctrl.add(ev);
  }

  @override
  Future<void> finish() async {
    if (throwOnFinish) throw StateError('finish boom');
    emit(const VoiceEvent(kind: VoiceEventKind.done));
  }

  @override
  Future<void> cancel() async {
    if (!_ctrl.isClosed) await _ctrl.close();
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    if (!_ctrl.isClosed) await _ctrl.close();
  }
}

final class _FakeEngine implements VoiceAsrEngine {
  _FakeEngine({
    required this.id,
    required this.isSystemManaged,
    required this.supportedCodes,
    required Set<String> readyCodes,
    this.failInstallUnsupported = false,
    this.denyPermission = false,
    this.nextSession,
  }) : _ready = {...readyCodes};

  @override
  final String id;

  @override
  final bool isSystemManaged;

  final Set<String> supportedCodes;
  final Set<String> _ready;
  final bool failInstallUnsupported;
  final bool denyPermission;
  final _FakeSession? nextSession;

  @override
  Future<bool> isAvailableFor(AsrLang lang) async => supportedCodes.contains(lang.code);

  @override
  Future<bool> isReadyFor(AsrLang lang) async => _ready.contains(lang.code);

  @override
  Future<void> ensureReady(
    AsrLang lang, {
    required void Function(double? fraction) onProgress,
  }) async {
    if (failInstallUnsupported) {
      throw const VoiceBackendUnsupportedException('unsupported');
    }
    onProgress(0.5);
    _ready.add(lang.code);
    onProgress(1.0);
  }

  @override
  void cancelInstall() {}

  @override
  Future<void> deleteAssets(AsrLang lang) async {
    _ready.remove(lang.code);
  }

  @override
  Future<VoiceAsrSession> start({
    required AsrLang lang,
    required List<String> hotwords,
  }) async {
    if (denyPermission) throw const VoicePermissionDeniedException();
    return nextSession ?? _FakeSession();
  }

  @override
  void cancelPendingStart() {}

  @override
  Future<void> unloadIdle() async {}
}

final class _MemoryAdapter implements HttpClientAdapter {
  _MemoryAdapter(this._payloads);

  final Map<String, List<int>> _payloads;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = _payloads[options.uri.path];
    if (data == null) {
      return ResponseBody.fromString('not found', 404);
    }
    return ResponseBody(
      Stream.value(Uint8List.fromList(data)),
      200,
      headers: {
        Headers.contentLengthHeader: ['${data.length}'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
