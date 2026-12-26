import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:fl_pi_llm_ui/src/core/credentials.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(SqliteDb.openInMemory);
  tearDown(SqliteDb.close);

  const creds = StoreCredentials.instance;

  test('a key is kept apart from a sign-in, which stays on the device', () async {
    await creds.write('openai', LlmCredential.apiKey('sk-1'));
    await creds.write('github-copilot', const LlmCredential({'type': 'oauth', 'refresh': 'r'}));

    expect((await creds.read('openai'))?.key, 'sk-1');
    expect((await creds.read('github-copilot'))?.type, 'oauth');
    expect(await creds.list(), unorderedEquals(['openai', 'github-copilot']));
    final store = LlmStores.credential;
    expect(store.isDeviceLocalKey('github-copilot.oauth'), isTrue);
    expect(store.isDeviceLocalKey('openai'), isFalse);

    // A key replacing the sign-in takes its place.
    await creds.write('github-copilot', LlmCredential.apiKey('k'));
    expect(store.keys(), {'openai', 'github-copilot'});

    await creds.delete('github-copilot');
    expect(await creds.list(), ['openai']);
  });

  test('a provider\'s headers are kept with its key, and go with it', () async {
    await creds.write('openai', LlmCredential.apiKey('sk-1'));
    StoreCredentials.setHeaders('openai', {'X-Custom': 'v1'});

    expect(StoreCredentials.headersOf('openai'), {'X-Custom': 'v1'});
    expect(await creds.list(), ['openai'], reason: 'the headers are not a provider of their own');
    expect(LlmStores.credential.isDeviceLocalKey('openai.headers'), isFalse, reason: 'they travel with the key');

    // Replacing them, then clearing, then deleting the provider.
    StoreCredentials.setHeaders('openai', {'X-Custom': 'v2'});
    expect(StoreCredentials.headersOf('openai'), {'X-Custom': 'v2'});
    await creds.delete('openai');
    expect(StoreCredentials.headersOf('openai'), isEmpty);
    expect(LlmStores.credential.keys(), isEmpty);
  });

  test('a malformed headers entry drops its non-string pairs instead of throwing', () {
    LlmStores.credential.set('openai.headers', {'X-Good': 'v', 'X-Bad': 42});

    expect(StoreCredentials.headersOf('openai'), {'X-Good': 'v'});
  });

  test('keeping the headers already there writes nothing', () async {
    expect(StoreCredentials.setHeaders('openai', {'X-Custom': 'v1'}), isTrue);
    final edited = <String>[];
    final sub = LlmStores.credential.watch().listen(edited.add);
    addTearDown(sub.cancel);

    // Unchanged: kept, and no watcher told — nothing re-applies for it.
    expect(StoreCredentials.setHeaders('openai', {'X-Custom': 'v1'}), isTrue);
    expect(StoreCredentials.setHeaders('other', const {}), isTrue, reason: 'dropping absent headers is a no-op');
    await Future<void>.delayed(Duration.zero);
    expect(edited, isEmpty);
    expect(StoreCredentials.headersOf('openai'), {'X-Custom': 'v1'});

    // A real change is written and told.
    expect(StoreCredentials.setHeaders('openai', {'X-Custom': 'v2'}), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(edited, contains('openai.headers'));
  });

  test('what the keychain held is moved into the store', () async {
    FlutterSecureStorage.setMockInitialValues({
      'llm.credentialIds': json.encode(['openai']),
      'llm.credential.openai': json.encode(LlmCredential.apiKey('sk-old').json),
    });

    await StoreCredentials.adoptKeychain();

    expect((await creds.read('openai'))?.key, 'sk-old');
    expect(await SecureStore.storage.readAll(), isEmpty);
  });
}
