import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:fl_pi_llm_ui/src/store/llm_credential.dart';

/// Which models to use, and the providers the user added. Keys are not here:
/// they are in [LlmCredentialStore].
final class LlmStore extends SqliteStore {
  LlmStore._() : super('llm');

  static final instance = LlmStore._();

  static const _providerPrefix = 'provider.';

  /// Whether [key] holds one of [customProviders].
  static bool isProviderKey(String key) => key.startsWith(_providerPrefix) || key == _legacyProvidersKey;

  /// The providers the user added, by name: one record each, so that two
  /// devices adding one each keep both when they sync.
  List<LlmCustomProvider> get customProviders {
    final out = <LlmCustomProvider>[];
    for (final k in keys()) {
      if (!k.startsWith(_providerPrefix)) continue;
      final raw = get<Object>(k);
      if (raw is! Map) continue;
      try {
        out.add(LlmCustomProvider.fromJson(raw.cast<String, Object?>()));
      } catch (e) {
        Loggers.app.warning('Custom provider $k is unreadable', e);
      }
    }
    return out..sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
  }

  LlmCustomProvider? customProvider(String id) {
    final raw = get<Object>('$_providerPrefix$id');
    return raw is Map ? LlmCustomProvider.fromJson(raw.cast<String, Object?>()) : null;
  }

  /// What is stored for a provider: everything but its headers, whose
  /// values may be secrets. They are kept in the credential store (see
  /// `StoreCredentials.setHeaders`) and rejoined when the providers are
  /// handed to the runtime.
  void putCustomProvider(LlmCustomProvider provider) =>
      set('$_providerPrefix${provider.id}', provider.toStoreJson()..remove('headers'));

  /// Moves the headers builds before kept in a provider's record into the
  /// credential store, and rewrites the record without them: as [adopt]
  /// writes, so the rewrite counts as no device's edit. A headers entry
  /// already in the credential store (a later edit, or a tombstone the
  /// host's sync recorder keeps) is not overwritten. An empty headers map
  /// is simply stripped. Idempotent: a rewritten record holds none. Also
  /// takes a record an older device sends.
  void migrateProviderHeaders(
    bool Function(SqliteStore store, String key, Object value) adopt,
    SqliteStore credentialStore,
  ) {
    SqliteStore.transact(() {
      for (final k in keys()) {
        if (!k.startsWith(_providerPrefix)) continue;
        try {
          final raw = get<Object>(k);
          if (raw is! Map || !raw.containsKey('headers')) continue;
          // Materialised, so a non-string name or value throws here and is
          // reported below instead of slipping into the credential store.
          final headers = (raw['headers'] as Map?)?.cast<String, String>();
          final migrated = headers == null ? null : Map<String, String>.from(headers);
          if (migrated != null && migrated.isNotEmpty) {
            final id = k.substring(_providerPrefix.length);
            final key = '$id${LlmCredentialStore.headersSuffix}';
            if (credentialStore.get<Object>(key) == null && !adopt(credentialStore, key, migrated)) {
              // Not kept beside the key: leave the record's copy as the
              // only one, and try again on the next pass.
              Loggers.app.warning('Adopt headers of provider $k failed; left in its record');
              continue;
            }
          }
          set(k, ({...raw}..remove('headers')).cast<String, Object?>(), updateLastUpdateTsOnSet: false);
        } catch (e) {
          // One unreadable record (non-string header values, say) must not
          // abort the rest of the migration.
          Loggers.app.warning('Migrate headers of provider $k', e);
        }
      }
    });
  }

  void removeCustomProvider(String id) => remove('$_providerPrefix$id');

  /// Moves the providers builds before kept as one list, here or as another
  /// device sent it, into a record each, and drops the list (as no edit:
  /// nothing is sent). Each moved as [adopt] writes it: one already here
  /// stays, and any edit made since wins over it.
  /// TODO: remove once no device or log holds the list.
  void splitLegacyProviders(void Function(SqliteStore store, String key, Object value) adopt) {
    final raw = get<Object>(_legacyProvidersKey);
    if (raw == null) return;
    SqliteStore.transact(() {
      for (final p in raw is List ? raw : const []) {
        if (p is! Map || p['id'] is! String) continue;
        final key = '$_providerPrefix${p['id']}';
        if (get<Object>(key) == null) adopt(this, key, p.cast<String, Object?>());
      }
      remove(_legacyProvidersKey, updateLastUpdateTsOnRemove: false);
    });
  }

  /// TODO: remove with [splitLegacyProviders].
  static const _legacyProvidersKey = 'customProviders';

  /// What a new chat talks to.
  late final defaultModel = property<LlmModelRef>(
    'defaultModel',
    fromObj: (o) => o is Map ? LlmModelRef.fromJson(o.cast<String, Object?>()) : null,
    toObj: (r) => r?.toJson(),
  );

  /// What names chats; the chat's own model when null.
  late final titleModel = property<LlmModelRef>(
    'titleModel',
    fromObj: (o) => o is Map ? LlmModelRef.fromJson(o.cast<String, Object?>()) : null,
    toObj: (r) => r?.toJson(),
  );

  /// Models pinned to the top of the picker.
  late final favoriteModels = listProperty<String>('favoriteModels');

  late final systemPrompt = propertyDefault('systemPrompt', '');

  /// A [ThinkingLevel] name.
  late final thinkingLevel = propertyDefault('thinkingLevel', ThinkingLevel.medium.name);

  late final compaction = propertyDefault('compaction', true);

  /// Whether a device signed in to LK Cloud gets Conduit's models
  /// (`ConduitProvider`).
  late final conduit = propertyDefault('conduit', true);
}
