import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:fl_pi_llm/legacy.dart';
import 'package:fl_pi_llm_ui/src/core/conduit.dart';
import 'package:fl_pi_llm_ui/src/core/credentials.dart';
import 'package:fl_pi_llm_ui/src/skills/skills.dart';
import 'package:fl_pi_llm_ui/src/core/session_store.dart';
import 'package:fl_pi_llm_ui/src/core/system_provider.dart';
import 'package:fl_pi_llm_ui/src/core/user_input.dart';
import 'package:fl_pi_llm_ui/src/store/llm.dart';
import 'package:fl_pi_llm_ui/src/store/llm_credential.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

/// The app's one fl_pi_llm runtime, and what it knows about providers.
///
/// [init] configures it; the runtime starts at the first [runtime] call — the
/// Agent's UI or a chat — so an app that is not using the Agent holds no
/// JavaScript engine, catalog or native threads for it.
abstract final class Llm {
  static FlPiLlm? _rt;
  static Future<FlPiLlm>? _starting;
  static ({String? directory, Uint8List? key, ExternalLibrary? externalLibrary})? _config;
  static final _onStart = <FutureOr<void> Function(FlPiLlm rt)>[];

  /// Providers or keys changed with no runtime to apply them to: one
  /// starting applies them again before it is handed out.
  static var _stale = false;

  /// Whether the runtime is running, with the custom providers applied.
  static bool get started => _rt != null;

  /// [started], to listen to.
  static final running = false.vn;

  /// The runtime, started by the first call after [init]. A start that fails
  /// throws, and the next call tries again.
  static Future<FlPiLlm> runtime() {
    if (_rt case final rt?) return Future.value(rt);
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  /// Stops the runtime, after the chats are closed: the next [runtime] call
  /// starts another.
  @visibleForTesting
  static Future<void> dispose() async {
    try {
      await _starting;
    } catch (_) {}
    await Future.wait([..._hooks]);
    final rt = _rt;
    _rt = null;
    running.value = false;
    await rt?.dispose();
  }

  /// Runs [f] once the runtime has started, at once if it has: what only a
  /// running runtime needs, such as connecting the MCP servers.
  static void onStart(FutureOr<void> Function(FlPiLlm rt) f) {
    _onStart.add(f);
    if (_rt case final rt?) _runHook(f, rt);
  }

  static final _hooks = <Future<void>>{};

  static void _runHook(FutureOr<void> Function(FlPiLlm rt) f, FlPiLlm rt) {
    late final Future<void> run;
    run = Future.sync(() => f(rt))
        .catchError((Object e, StackTrace s) => Loggers.app.warning('After the Agent runtime started', e, s))
        .whenComplete(() => _hooks.remove(run));
    _hooks.add(run);
  }

  static String? _redact;

  /// What to keep out of what is sent to a model from now on, as
  /// `fl_pi_llm::redact::Settings` JSON, null sending everything. Applied to
  /// the running engine, which leaves out a rule [redactError] refuses, or
  /// to the one started later.
  static void setRedact(String? redact) {
    _redact = redact;
    _rt?.setRedact(_handling(redact));
  }

  /// Why [redact] would be refused — a rule that does not compile — or null.
  /// Needs no running runtime.
  static Future<String?> redactError(String redact) async {
    final String handled;
    try {
      handled = _handling(redact)!;
    } catch (e) {
      return '$e';
    }
    return FlPiLlm.redactError(handled, externalLibrary: _config?.externalLibrary);
  }

  /// The built-in redaction rules — see [FlPiLlm.redactionRules]. Needs no
  /// running runtime.
  static Future<List<Map<String, Object?>>> redactionRules() =>
      FlPiLlm.redactionRules(externalLibrary: _config?.externalLibrary);

  /// [redact] with this package's own handles added.
  ///
  /// [LlmSecrets] issues `sec_…` here, so it is this layer that has to say
  /// they are not secrets: a redaction rule hiding one leaves the tool it is
  /// meant for unable to trade it back.
  static String? _handling(String? redact) {
    if (redact == null) return null;
    final settings = jsonDecode(redact);
    if (settings is! Map<String, Object?>) return redact;
    final handles = {...?settings['handles'] as List?, LlmSecrets.prefix};
    return jsonEncode({...settings, 'handles': handles.toList()});
  }


  /// Every provider and its models, as last read.
  static final providers = <LlmProviderInfo>[].vn;

  /// Providers with a key: one in the keychain, or one in the environment.
  static final configured = <String>{}.vn;

  /// Providers whose key comes from the environment, and the variable it is
  /// in (`OPENAI_API_KEY`): a desktop app started from a shell has what that
  /// shell exported, with nothing entered in the app.
  static final envAuth = <String, String>{}.vn;

  static LlmCredentials _credentials = StoreCredentials.instance;

  static Map<String, String> Function() _environment = SystemProvider.platform;

  /// What the runtime asks: the stored ones, and the system provider's.
  static late LlmCredentials _all;

  /// The provider the environment describes (`OPENAI_BASE_URL`), if it does.
  static LlmCustomProvider? get system => SystemProvider.of(_environment());

  /// After the stores: configures the runtime [runtime] starts. Sessions
  /// from before pi-durable are moved out of the encrypted database into
  /// [directory] — by default `agent/` in the app's support directory, a
  /// SQLite file per chat, encrypted with [ChatKey] — once it has.
  ///
  /// [directory], [key], [credentials] and [externalLibrary] are for tests,
  /// which have neither a keychain nor an app bundle.
  ///
  /// [environment] replaces the process's, where [FlPiLlm] reads a provider's
  /// key when none is stored.
  ///
  /// [redact] is what the host wants kept out of what is sent to a model, as
  /// `fl_pi_llm::redact::Settings` JSON — see [setRedact]. The embedder
  /// decides: this package runs in more than one app.
  static Future<void> init({
    String? directory,
    Uint8List? key,
    LlmCredentials? credentials,
    ExternalLibrary? externalLibrary,
    Map<String, String> Function()? environment,
    String? redact,
  }) async {
    if (credentials != null) {
      _credentials = credentials;
    } else {
      await StoreCredentials.adoptKeychain();
    }
    if (environment != null) _environment = environment;
    _all = SystemCredentials(_credentials, () => _environment());
    _redact = redact;
    _config = (directory: directory, key: key, externalLibrary: externalLibrary);
    // TODO: remove with LlmStore.splitLegacyProviders.
    LlmStores.llm.splitLegacyProviders(StoreCredentials.adopt);
    try {
      LlmStores.llm.migrateProviderHeaders(StoreCredentials.adopt, LlmStores.credential);
    } catch (e, s) {
      Loggers.app.warning('Migrate provider headers', e, s);
    }
    _followStores();
  }

  static Future<FlPiLlm> _start() async {
    final config = _config ?? (throw StateError('Llm.init() has not completed'));
    // What the stores hold from here on is read below.
    _stale = false;
    final redact = _redact;
    final dir = config.directory ?? '${(await getApplicationSupportDirectory()).path}/agent';
    final rt = await FlPiLlm.start(
      directory: dir,
      key: config.key ?? await ChatKey.read(encryptedChats: await encryptedChats(dir)),
      credentials: _all,
      externalLibrary: config.externalLibrary,
      redact: _handling(redact),
      environment: () => SystemProvider.forBuiltins(_environment()),
      logger: (level, msg) => switch (level) {
        'error' => Loggers.app.warning('[llm] $msg'),
        'warn' => Loggers.app.info('[llm] $msg'),
        _ => Loggers.app.fine('[llm] $msg'),
      },
    );
    try {
      // TODO: remove with SqliteLegacySessions. Before any chat opens; then
      // in the background, a chat opened meanwhile moved first and waited for.
      rt.legacySessions = const SqliteLegacySessions();
      do {
        _stale = false;
        await _applyCustomProviders(rt);
      } while (_stale);
    } catch (_) {
      await rt.dispose();
      rethrow;
    }
    // Set once the custom providers are in: a chat opened earlier would not
    // find its model.
    _rt = rt;
    running.value = true;
    if (_redact != redact) rt.setRedact(_handling(_redact));
    unawaited(rt.migrateLegacy().then((failed) {
      for (final MapEntry(:key, :value) in failed.entries) {
        Loggers.app.warning('Move chat $key out of the old store: $value');
      }
    }, onError: (Object e, StackTrace s) => Loggers.app.warning('Move chats out of the old store', e, s)));
    // Once a day at most, in the background: marks the skills whose source
    // changed, and installs nothing.
    unawaited(Skills.check().then<void>((_) {}, onError: (Object e, StackTrace s) => Loggers.app.warning('Check skills', e, s)));
    // The network part runs behind: the cached lists are already usable.
    unawaited(refresh().catchError((Object e, StackTrace s) {
      Loggers.app.warning('Refresh models', e, s);
      return const <String, String>{};
    }));
    for (final f in [..._onStart]) {
      _runHook(f, rt);
    }
    return rt;
  }

  /// Whether a chat under [dir] may be encrypted already: one whose file
  /// does not start as SQLite's does in clear.
  @visibleForTesting
  static Future<bool> encryptedChats(String dir) async {
    final chats = Directory('$dir/chats');
    if (!await chats.exists()) return false;
    const clear = 'SQLite format 3\u0000';
    await for (final f in chats.list()) {
      if (f is! File || !f.path.endsWith('.db')) continue;
      final head = await f.openRead(0, clear.length).expand((b) => b).toList();
      // Empty: made, never written. Anything else not SQLite in clear, cut
      // short included, may be a chat only the stored key opens.
      if (head.isNotEmpty && String.fromCharCodes(head) != clear) return true;
    }
    return false;
  }

  static StreamSubscription<String>? _providersEdited;
  static StreamSubscription<String>? _credentialsEdited;
  static Timer? _storesEdited;
  static bool _providersChanged = false;
  static final _keysChanged = <String>{};

  /// Providers whose headers changed: their spec, not their key, changed,
  /// so only they are re-registered and relisted.
  static final _headersChanged = <String>{};

  /// While the timer migrates headers out of provider records: the writes
  /// that makes are this timer's own work, already applied below, and must
  /// not schedule another apply.
  static bool _migratingProviderHeaders = false;

  /// The providers and keys as the stores hold them, however they got
  /// there: a sync or a restore writes the stores and nothing else. The
  /// models of a provider whose key changed are listed again, and every
  /// provider's when the providers did. Once for writes close together. A
  /// sign-in kept on this device, which the runtime writes itself, is not
  /// one of them.
  static void _followStores() {
    // Edits made while the headers are migrating: held back here and
    // replayed once the flag goes down, lest a real edit (a key or a
    // header changed elsewhere meanwhile) be dropped with the
    // migration's own writes.
    final deferredEdits = <({String? key, String? headersId})>[];

    void edited({String? key, String? headersId}) {
      if (_migratingProviderHeaders) {
        deferredEdits.add((key: key, headersId: headersId));
        return;
      }
      if (headersId != null) {
        _headersChanged.add(headersId);
      } else if (key == null) {
        _providersChanged = true;
      } else {
        _keysChanged.add(key);
      }
      _storesEdited?.cancel();
      _storesEdited = Timer(const Duration(milliseconds: 500), () async {
        final providers = _providersChanged;
        final keys = _keysChanged.toList();
        final headers = _headersChanged.toList();
        _providersChanged = false;
        _keysChanged.clear();
        _headersChanged.clear();
        try {
          // A list another device sent as builds before kept it, and headers
          // kept in a provider's record by one.
          if (providers) {
            LlmStores.llm.splitLegacyProviders(StoreCredentials.adopt);
            _migratingProviderHeaders = true;
            try {
              LlmStores.llm.migrateProviderHeaders(StoreCredentials.adopt, LlmStores.credential);
            } finally {
              // Watch events arrive asynchronously: let the ones the
              // migration queued reach the suppressed listeners first.
              await Future<void>.delayed(Duration.zero);
              _migratingProviderHeaders = false;
              final pending = [...deferredEdits];
              try {
                for (final edit in pending) {
                  edited(key: edit.key, headersId: edit.headersId);
                }
              } finally {
                deferredEdits.clear();
              }
            }
          }
          if (_rt == null) {
            _stale = true;
            return;
          }
          if (providers || headers.isNotEmpty) await applyCustomProviders();
          await refresh(only: providers ? null : [...keys, ...headers]);
        } catch (e, s) {
          Loggers.app.warning('Providers edited elsewhere', e, s);
        }
      });
    }

    _providersEdited ??= LlmStores.llm
        .watch()
        .where(LlmStore.isProviderKey)
        .listen((_) => edited());
    _credentialsEdited ??= LlmStores.credential
        .watch()
        .where((k) => !LlmStores.credential.isDeviceLocalKey(k) && !LlmStores.credential.isInternalKey(k))
        // A provider's headers are part of its spec, not its key: changed
        // headers re-register that provider (and list its models again),
        // mapped to its id rather than to every provider.
        .listen(
          (k) => k.endsWith(LlmCredentialStore.headersSuffix)
              ? edited(headersId: k.substring(0, k.length - LlmCredentialStore.headersSuffix.length))
              : edited(key: k),
        );
  }

  /// Hands the stored custom providers to the runtime, with the system's
  /// and Conduit's.
  /// Before the runtime has started, the one starting applies them.
  static Future<void> applyCustomProviders() async {
    if (_rt case final rt?) {
      await _applyCustomProviders(rt);
    } else {
      _stale = true;
    }
  }

  /// [applyCustomProviders], and their models listed again: what a change to
  /// them made outside the stores needs.
  static Future<void> providersChanged() async {
    await applyCustomProviders();
    // Every custom provider is registered again with only its fixed models:
    // their listings come back on a refresh, as for any edit.
    if (started) await refresh();
  }

  static Future<void> _applyCustomProviders(FlPiLlm rt) async {
    try {
      await rt.setCustomProviders([
        // The headers kept with each provider's key rejoin its spec here:
        // the stored record holds none (see `LlmStore.putCustomProvider`).
        for (final p in LlmStores.llm.customProviders)
          p.withHeaders({...?p.headers, ...StoreCredentials.headersOf(p.id)}),
        ?system,
        ?ConduitProvider.provider,
      ]);
    } catch (e, s) {
      Loggers.app.warning('Apply custom providers', e, s);
    }
    await _reload(rt);
  }

  /// Rereads the catalog and which providers have a key.
  static Future<void> reload() async => _reload(await runtime());

  static Future<void> _reload(FlPiLlm rt) async {
    providers.value = await rt.providers();
    await _reloadAuth(rt);
  }

  static Future<void> _reloadAuth(FlPiLlm rt) async {
    final stored = (await _all.list()).toSet();
    var sources = const <String, String>{};
    try {
      sources = await rt.authSources();
    } catch (e, s) {
      Loggers.app.warning('Provider auth', e, s);
    }
    envAuth.value = {
      for (final MapEntry(:key, :value) in sources.entries)
        if (!stored.contains(key) && RegExp(r'^[A-Z][A-Z0-9_]*$').hasMatch(value)) key: value,
    };
    // Only providers there are: a key kept for one deleted (moved from the
    // keychain, say) configures nothing.
    final known = {for (final p in providers.value) p.id};
    configured.value = {...stored, ...envAuth.value.keys}.where(known.contains).toSet();
  }

  /// Why the last listing of a provider's models failed, by provider id.
  static final modelErrors = <String, String>{}.vn;

  /// Lists the models of dynamic providers again. Returns the errors.
  static Future<Map<String, String>> refresh({List<String>? only, bool force = false}) async {
    final rt = await runtime();
    final errors = await rt.refreshModels(providers: only, force: force);
    for (final MapEntry(:key, :value) in errors.entries) {
      Loggers.app.info('Models of $key: $value');
    }
    modelErrors.value = {
      for (final e in modelErrors.value.entries)
        if (only != null && !only.contains(e.key)) e.key: e.value,
      ...errors,
    };
    await _reload(rt);
    return errors;
  }

  /// Ids of chats whose session mentions [needle].
  static Future<Set<String>> sessionsContaining(String needle) async =>
      (await (await runtime()).searchSessions(needle)).toSet();

  static LlmModelInfo? info(LlmModelRef? ref) {
    if (ref == null) return null;
    for (final p in providers.value) {
      if (p.id != ref.provider) continue;
      for (final m in p.models) {
        if (m.id == ref.id) return m;
      }
    }
    return null;
  }

  static LlmProviderInfo? provider(String id) => providers.value.firstWhereOrNull((p) => p.id == id);

  static String providerName(String id) => provider(id)?.name ?? id;

  /// [ref]'s name, led by its provider's when another usable model has the
  /// same one.
  static String modelLabel(LlmModelRef ref) {
    final name = info(ref)?.name ?? ref.id;
    final shared = usableModels.any((m) => m.ref != ref && m.name == name);
    return shared ? '${providerName(ref.provider)} · $name' : name;
  }

  /// Models whose provider has a credential, favorites first.
  static List<LlmModelInfo> get usableModels {
    final fav = LlmStores.llm.favoriteModels.get().toSet();
    final out = [
      for (final p in providers.value)
        if (configured.value.contains(p.id)) ...p.models,
    ];
    out.sort((a, b) {
      final fa = fav.contains(a.ref.toString()), fb = fav.contains(b.ref.toString());
      if (fa != fb) return fa ? -1 : 1;
      return 0;
    });
    return out;
  }

  /// What a new chat talks to: the chosen default while its provider is
  /// here and usable, else the first usable model. A default chosen on
  /// another device may name a provider this one does not have.
  static LlmModelRef? get defaultModel {
    final chosen = LlmStores.llm.defaultModel.get();
    if (chosen != null && configured.value.contains(chosen.provider) && provider(chosen.provider) != null) return chosen;
    return usableModels.firstOrNull?.ref;
  }

  static Future<LlmCredential?> readCredential(String providerId) =>
      _credentials.read(providerId);

  static Future<void> setCredential(String providerId, LlmCredential? credential) async {
    if (credential == null) {
      await _credentials.delete(providerId);
    } else {
      await _credentials.write(providerId, credential);
    }
    if (_rt case final rt?) {
      await _reloadAuth(rt);
    } else {
      _stale = true;
    }
  }
}
