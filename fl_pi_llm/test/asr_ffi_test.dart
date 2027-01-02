import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:test/test.dart';

import 'runtime_test.dart' show testLibrary;

void main() {
  setUpAll(() => FlPiLlm.loadLibrary(externalLibrary: testLibrary()));

  test('hasNativeCapture matches platform', () async {
    expect(await LlmAsr.hasNativeCapture(), Platform.isLinux);
  });

  test('missing model file reports error and done without crashing', () async {
    final session = await LlmAsr.start(
      asrPath: '/nonexistent/model.tzf',
      vadPath: '/nonexistent/silero_vad.onnx',
      lang: 'en',
    );
    addTearDown(session.dispose);

    final events = <AsrStreamEvent>[];
    await for (final e in session.events.timeout(const Duration(seconds: 5))) {
      events.add(e);
      if (e.kind == AsrEventKind.done) break;
    }
    expect(events.any((e) => e.kind == AsrEventKind.error), isTrue);
    expect(events.last.kind, AsrEventKind.done);
  });

  test('streams real PCM16 audio through FRB when local TinyASR models exist', () async {
    final home = Platform.environment['HOME'];
    if (home == null || !Platform.isMacOS) {
      markTestSkipped('requires macOS with local TinyASR models');
      return;
    }
    final modelDir = '$home/proj/tinyasr/models';
    final asrPath = '$modelDir/en-ru-uk.tzf';
    final vadPath = '$modelDir/silero_vad.onnx';
    final paraPath = '$modelDir/tinypar.tpar';
    if (!File(asrPath).existsSync() || !File(vadPath).existsSync()) {
      markTestSkipped('local TinyASR models not present at $modelDir');
      return;
    }

    final tmp = await Directory.systemTemp.createTemp('fl_pi_llm_asr_e2e_');
    addTearDown(() async {
      await LlmAsr.unloadModels();
      if (tmp.existsSync()) await tmp.delete(recursive: true);
    });

    final aiff = '${tmp.path}/en.aiff';
    final sayRes = await Process.run('say', ['-v', 'Samantha', '-o', aiff, 'Check docker logs on server one.']);
    expect(sayRes.exitCode, 0, reason: 'say failed: ${sayRes.stderr}');
    final ffRes = await Process.run(
      'ffmpeg',
      ['-v', 'error', '-i', aiff, '-ac', '1', '-ar', '16000', '-f', 's16le', 'pipe:1'],
      stdoutEncoding: null,
    );
    expect(ffRes.exitCode, 0, reason: 'ffmpeg failed: ${ffRes.stderr}');
    final pcm = ffRes.stdout as Uint8List;
    expect(pcm.length, greaterThan(16000));

    final session = await LlmAsr.start(
      asrPath: asrPath,
      vadPath: vadPath,
      paraPath: File(paraPath).existsSync() ? paraPath : null,
      lang: 'en',
      hotwords: const ['nginx', 'ServerBox'],
    );
    addTearDown(session.dispose);

    String finalText = '';
    var sawReady = false;
    var sawLevel = false;
    final done = Completer<void>();

    final sub = session.events.listen((e) {
      switch (e.kind) {
        case AsrEventKind.ready:
          sawReady = true;
        case AsrEventKind.level:
          if (e.level > 0) sawLevel = true;
        case AsrEventKind.transcript:
          finalText = e.text;
        case AsrEventKind.error:
          if (!done.isCompleted) done.completeError(StateError(e.error));
        case AsrEventKind.done:
          if (!done.isCompleted) done.complete();
      }
    });
    addTearDown(sub.cancel);

    // Feed in 320 ms chunks (10240 bytes at 16kHz * 2 bytes).
    const chunkBytes = 10240;
    for (var i = 0; i < pcm.length; i += chunkBytes) {
      final end = (i + chunkBytes).clamp(0, pcm.length);
      session.pushPcm16(Uint8List.sublistView(pcm, i, end));
    }
    session.finish();

    await done.future.timeout(const Duration(seconds: 30));
    expect(sawReady, isTrue);
    expect(sawLevel, isTrue);
    final lower = finalText.toLowerCase();
    expect(lower, contains('docker'));
    expect(lower, contains('server'));
  });

  test('auto-stops after trailing silence following speech without explicit finish', () async {
    final home = Platform.environment['HOME'];
    if (home == null || !Platform.isMacOS) {
      markTestSkipped('requires macOS with local TinyASR models');
      return;
    }
    final modelDir = '$home/proj/tinyasr/models';
    final asrPath = '$modelDir/en-ru-uk.tzf';
    final vadPath = '$modelDir/silero_vad.onnx';
    if (!File(asrPath).existsSync() || !File(vadPath).existsSync()) {
      markTestSkipped('local TinyASR models not present at $modelDir');
      return;
    }

    final tmp = await Directory.systemTemp.createTemp('fl_pi_llm_asr_autostop_');
    addTearDown(() async {
      await LlmAsr.unloadModels();
      if (tmp.existsSync()) await tmp.delete(recursive: true);
    });

    final aiff = '${tmp.path}/en.aiff';
    final sayRes = await Process.run('say', ['-v', 'Samantha', '-o', aiff, 'Restart nginx now.']);
    expect(sayRes.exitCode, 0, reason: 'say failed: ${sayRes.stderr}');
    final ffRes = await Process.run(
      'ffmpeg',
      ['-v', 'error', '-i', aiff, '-ac', '1', '-ar', '16000', '-f', 's16le', 'pipe:1'],
      stdoutEncoding: null,
    );
    expect(ffRes.exitCode, 0, reason: 'ffmpeg failed: ${ffRes.stderr}');
    final speech = ffRes.stdout as Uint8List;
    // Append 4 s of silence (16000 samples/s * 2 bytes * 4 s).
    final silence = Uint8List(16000 * 2 * 4);
    final combined = Uint8List(speech.length + silence.length)
      ..setRange(0, speech.length, speech)
      ..setRange(speech.length, speech.length + silence.length, silence);

    final session = await LlmAsr.start(
      asrPath: asrPath,
      vadPath: vadPath,
      lang: 'en',
      hotwords: const ['nginx'],
    );
    addTearDown(session.dispose);

    String finalText = '';
    var sawFinal = false;
    final done = Completer<void>();

    final sub = session.events.listen((e) {
      switch (e.kind) {
        case AsrEventKind.transcript:
          finalText = e.text;
          if (e.isFinal) sawFinal = true;
        case AsrEventKind.error:
          if (!done.isCompleted) done.completeError(StateError(e.error));
        case AsrEventKind.done:
          if (!done.isCompleted) done.complete();
        case AsrEventKind.ready:
        case AsrEventKind.level:
          break;
      }
    });
    addTearDown(sub.cancel);

    const chunkBytes = 8000; // 250 ms
    for (var i = 0; i < combined.length; i += chunkBytes) {
      final end = (i + chunkBytes).clamp(0, combined.length);
      session.pushPcm16(Uint8List.sublistView(combined, i, end));
    }

    // Intentionally do NOT call session.finish(); engine must auto-stop on silence.
    await done.future.timeout(const Duration(seconds: 30));
    expect(sawFinal, isTrue);
    expect(finalText.toLowerCase(), contains('restart'));
  });
}
