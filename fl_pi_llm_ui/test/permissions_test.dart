import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('permissions_test');
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    SqliteDb.openInMemory();
    for (final store in LlmStores.all) {
      await store.init();
    }
    // `loadLlmLibrary` is deliberately not called: the source must load it.
    await Llm.init(
      directory: dir.path,
      key: Uint8List(32),
      credentials: MemoryCredentials({}),
      externalLibrary: llmLibrary(),
      environment: () => const {},
    );
  });

  tearDownAll(() async {
    await Llm.dispose();
    await SqliteDb.close();
    dir.deleteSync(recursive: true);
  });

  test('reads the built-in rules before any runtime starts', () async {
    expect(Llm.started, isFalse);
    final view = await LocalPermissionsSource().load();
    expect(Llm.started, isFalse);
    expect(view.defaults[LlmAutoRuleKind.environment], isNotEmpty);
    expect(view.defaults[LlmAutoRuleKind.hardDeny], isNotEmpty);
  });

  test('stores rules before any runtime starts', () async {
    expect(Llm.started, isFalse);
    final view = await LocalPermissionsSource().save(const LlmPermissions(allow: ['git status']));
    expect(Llm.started, isFalse);
    expect(view.permissions.allow, ['git status']);
    expect(LlmApprovals.stored.allow, ['git status']);
  });
}
