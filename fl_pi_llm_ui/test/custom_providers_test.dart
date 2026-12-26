import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:fl_pi_llm_ui/src/store/llm.dart';
import 'package:fl_pi_llm_ui/src/store/llm_credential.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:flutter_test/flutter_test.dart';

LlmCustomProvider _provider(String id, String name) =>
    LlmCustomProvider(id: id, name: name, api: LlmApi.openaiCompletions, baseUrl: 'https://$id.example/v1');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(SqliteDb.openInMemory);
  tearDown(SqliteDb.close);

  final store = LlmStores.llm;

  test('each provider is its own record, so another device adding one keeps both', () {
    store.putCustomProvider(_provider('b', 'Beta'));
    // As a sync writes another device's: a record of its own.
    store.set('provider.a', _provider('a', 'alpha').toStoreJson());

    expect([for (final p in store.customProviders) p.id], ['a', 'b']);
    expect(store.customProvider('b')?.name, 'Beta');

    store.removeCustomProvider('b');
    expect([for (final p in store.customProviders) p.id], ['a']);
    expect(LlmStore.isProviderKey('provider.a'), isTrue);
    expect(LlmStore.isProviderKey('defaultModel'), isFalse);
  });

  test('a provider is stored without its headers: they live with its key', () {
    store.putCustomProvider(
      LlmCustomProvider(
        id: 'a',
        name: 'Alpha',
        api: LlmApi.openaiCompletions,
        baseUrl: 'https://a.example/v1',
        headers: const {'X-Custom': 'secret'}, 
      ),
    );

    expect((store.get<Object>('provider.a') as Map)['headers'], isNull);
    expect(store.customProvider('a')?.headers, isNull);
  });

  test('headers an older record holds move to the credential store, once', () {
    store.set(
      'provider.a',
      LlmCustomProvider(
        id: 'a',
        name: 'Alpha',
        api: LlmApi.openaiCompletions,
        baseUrl: 'https://a.example/v1',
        headers: const {'X-Custom': 'secret'},
      ).toStoreJson(),
    );
    final credentials = LlmStores.credential;
    bool adopt(SqliteStore s, String k, Object v) => s.set(k, v, updateLastUpdateTsOnSet: false);

    store.migrateProviderHeaders(adopt, credentials);

    expect((store.get<Object>('provider.a') as Map)['headers'], isNull);
    expect(credentials.get<Object>('a${LlmCredentialStore.headersSuffix}'), {'X-Custom': 'secret'});
    // A second pass finds nothing to move.
    credentials.remove('a${LlmCredentialStore.headersSuffix}');
    store.migrateProviderHeaders(adopt, credentials);
    expect(credentials.get<Object>('a${LlmCredentialStore.headersSuffix}'), isNull);
  });

  test('headers an older record holds do not overwrite ones already kept', () {
    store.set(
      'provider.a',
      LlmCustomProvider(
        id: 'a',
        name: 'Alpha',
        api: LlmApi.openaiCompletions,
        baseUrl: 'https://a.example/v1',
        headers: const {'X-Custom': 'old'},
      ).toStoreJson(),
    );
    final credentials = LlmStores.credential;
    credentials.set('a${LlmCredentialStore.headersSuffix}', const {'X-Custom': 'kept'}, updateLastUpdateTsOnSet: false);
    bool adopt(SqliteStore s, String k, Object v) => s.set(k, v, updateLastUpdateTsOnSet: false);

    store.migrateProviderHeaders(adopt, credentials);

    expect((store.get<Object>('provider.a') as Map).containsKey('headers'), isFalse);
    expect(credentials.get<Object>('a${LlmCredentialStore.headersSuffix}'), {'X-Custom': 'kept'});
  });

  test('an empty headers map is stripped from the record, adopting nothing', () {
    store.set(
      'provider.a',
      LlmCustomProvider(
        id: 'a',
        name: 'Alpha',
        api: LlmApi.openaiCompletions,
        baseUrl: 'https://a.example/v1',
        headers: const {},
      ).toStoreJson(),
    );
    // The record really carries the empty map before the migration.
    expect((store.get<Object>('provider.a') as Map)['headers'], isEmpty);
    final credentials = LlmStores.credential;
    bool adopt(SqliteStore s, String k, Object v) => s.set(k, v, updateLastUpdateTsOnSet: false);

    store.migrateProviderHeaders(adopt, credentials);

    expect((store.get<Object>('provider.a') as Map).containsKey('headers'), isFalse);
    expect(credentials.get<Object>('a${LlmCredentialStore.headersSuffix}'), isNull);
  });

  test('a failed adopt leaves the headers in the record for the next pass', () {
    store.set(
      'provider.a',
      LlmCustomProvider(
        id: 'a',
        name: 'Alpha',
        api: LlmApi.openaiCompletions,
        baseUrl: 'https://a.example/v1',
        headers: const {'X-Custom': 'secret'},
      ).toStoreJson(),
    );
    final credentials = LlmStores.credential;
    bool failingAdopt(SqliteStore s, String k, Object v) => false;

    store.migrateProviderHeaders(failingAdopt, credentials);

    expect((store.get<Object>('provider.a') as Map)['headers'], {'X-Custom': 'secret'}, reason: 'not stripped onto nothing');
    expect(credentials.get<Object>('a${LlmCredentialStore.headersSuffix}'), isNull);

    bool adopt(SqliteStore s, String k, Object v) => s.set(k, v, updateLastUpdateTsOnSet: false);
    store.migrateProviderHeaders(adopt, credentials);

    expect((store.get<Object>('provider.a') as Map).containsKey('headers'), isFalse);
    expect(credentials.get<Object>('a${LlmCredentialStore.headersSuffix}'), {'X-Custom': 'secret'});
  });

  test('a record with non-string header values does not abort the migration', () {
    store.set('provider.bad', {
      ..._provider('bad', 'Bad').toStoreJson(),
      'headers': {'X-Bad': 42},
    });
    store.set(
      'provider.a',
      LlmCustomProvider(
        id: 'a',
        name: 'Alpha',
        api: LlmApi.openaiCompletions,
        baseUrl: 'https://a.example/v1',
        headers: const {'X-Custom': 'secret'},
      ).toStoreJson(),
    );
    final credentials = LlmStores.credential;
    bool adopt(SqliteStore s, String k, Object v) => s.set(k, v, updateLastUpdateTsOnSet: false);

    store.migrateProviderHeaders(adopt, credentials);

    expect(credentials.get<Object>('a${LlmCredentialStore.headersSuffix}'), {'X-Custom': 'secret'});
    expect((store.get<Object>('provider.bad') as Map)['headers'], {'X-Bad': 42}, reason: 'left as it is, and reported');
  });

  test('the list builds before kept is split once, keeping what is here', () {
    store.putCustomProvider(_provider('a', 'Here'));
    store.set('customProviders', [
      _provider('a', 'From the list').toStoreJson(),
      _provider('b', 'Only in the list').toStoreJson(),
    ]);
    final adopted = <String>[];

    store.splitLegacyProviders((s, key, value) {
      adopted.add(key);
      s.set(key, value, updateLastUpdateTsOnSet: false);
    });

    expect(adopted, ['provider.b']);
    expect(store.customProvider('a')?.name, 'Here');
    expect(store.customProvider('b')?.name, 'Only in the list');
    expect(store.get<Object>('customProviders'), isNull);
    expect(LlmStore.isProviderKey('customProviders'), isTrue, reason: 'one another device sends is split too');
  });
}
