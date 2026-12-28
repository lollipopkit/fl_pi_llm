import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late Directory dir;
  late HttpServer server;
  var modelListRequests = 0;
  Completer<void>? nextListRequest;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('llm_store_sync_test');
    modelListRequests = 0;
    nextListRequest = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.method == 'GET' && req.uri.path.endsWith('/models')) {
        modelListRequests++;
        req.response
          ..headers.contentType = ContentType.json
          ..write('{"data":[{"id":"echo"}]}');
        await req.response.close();
        if (nextListRequest != null && !nextListRequest!.isCompleted) {
          nextListRequest!.complete();
        }
        return;
      }
      req.response.statusCode = 404;
      await req.response.close();
    });

    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    SqliteDb.openInMemory();
    for (final store in LlmStores.all) {
      await store.init();
    }
  });

  tearDown(() async {
    await Chats.closeAll();
    await Llm.dispose();
    await server.close(force: true);
    await SqliteDb.close();
    dir.deleteSync(recursive: true);
  });

  test('startup and dispose cancel stale debounced store-edit timers', () async {
    final warnings = <String>[];
    final sub = Loggers.app.onRecord.listen((r) {
      if (r.level.value >= 900) warnings.add('${r.message}: ${r.error}');
    });
    addTearDown(sub.cancel);

    await Llm.init(
      directory: dir.path,
      key: Uint8List(32),
      credentials: MemoryCredentials({'custom': LlmCredential.apiKey('sk-test')}),
      externalLibrary: llmLibrary(),
      environment: () => const {},
    );

    // Simulates a pre-boot migration writing a provider after `Llm.init` and
    // before `Llm.runtime()`.
    LlmStores.llm.putCustomProvider(
      LlmCustomProvider(
        id: 'custom',
        name: 'Custom',
        api: LlmApi.openaiCompletions,
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
        models: const ['echo'],
      ),
    );
    await Future<void>.delayed(Duration.zero);

    nextListRequest = Completer<void>();
    await Llm.runtime();
    await nextListRequest!.future.timeout(const Duration(seconds: 5));
    // Wait past the 500 ms debounce window.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(
      modelListRequests,
      1,
      reason: 'only startup refresh should run; pre-boot edits must not arm a delayed timer',
    );

    // Queue a live debounced timer, then dispose and immediately restart within
    // the 500 ms window: only the new startup's refresh should run, proving the
    // timer from before dispose was cancelled rather than firing on the new rt.
    LlmStores.llm.putCustomProvider(
      LlmCustomProvider(
        id: 'custom',
        name: 'Custom Renamed',
        api: LlmApi.openaiCompletions,
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
        models: const ['echo'],
      ),
    );
    // Let the broadcast watch event arm the 500 ms timer before disposing.
    await Future<void>.delayed(Duration.zero);
    await Llm.dispose();

    nextListRequest = Completer<void>();
    await Llm.runtime();
    await nextListRequest!.future.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(
      modelListRequests,
      2,
      reason: 'dispose must cancel the pre-dispose timer so it does not fire on the restarted runtime',
    );
    expect(warnings.where((w) => w.contains('Providers edited elsewhere')), isEmpty);
  });
}
