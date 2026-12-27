import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fl_pi_llm_ui/src/core/http_headers.dart';
import 'package:fl_pi_llm_ui/src/core/llm.dart';
import 'package:fl_pi_llm_ui/src/res/l10n.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:fl_pi_llm_ui/src/view/settings/headers_editor.dart';
import 'package:fl_pi_llm_ui/src/view/settings/provider.dart';
import 'package:fl_pi_llm_ui/src/view/settings/providers.dart';
import 'package:fl_pi_llm_ui/src/view/section_list.dart';
import 'package:shortid/shortid.dart';

/// Sets up a custom provider: its endpoint, key and models.
///
/// An OpenAI-compatible endpoint's models are listed while it is being
/// filled in; typed ids are kept beside them. Nothing is stored until saved.
class CustomProviderPage extends StatefulWidget {
  const CustomProviderPage({super.key, this.args, this.onBack});

  /// The provider to edit, or a new one prefilled (a deep link). Null starts
  /// empty.
  final LlmCustomProvider? args;

  /// Back to the list, where this is shown in its place. Pushed, the route
  /// is popped instead.
  final VoidCallback? onBack;

  static const route = AppRoute<void, LlmCustomProvider>(page: CustomProviderPage.new, path: '/providers/custom');

  @override
  State<CustomProviderPage> createState() => _CustomProviderPageState();
}

class _CustomProviderPageState extends State<CustomProviderPage> {
  late final _id = widget.args?.id ?? 'custom_${shortid.generate()}';
  late final _existing = LlmStores.llm.customProvider(_id) != null;
  late final _name = TextEditingController(text: widget.args?.name);
  late final _url = TextEditingController(text: widget.args?.baseUrl);
  final _key = TextEditingController();
  late final _extra = TextEditingController(text: widget.args?.models?.join(', ') ?? '');
  late var _api = widget.args?.api ?? LlmApi.openaiCompletions;
  late final _allowInsecure = (widget.args?.allowInsecure ?? false).vn;

  /// The stored credential's `env`, kept as it is.
  Map<String, String>? _env;

  /// The stored credential read into the form, kept for rollback if a save fails.
  LlmCredential? _loadedCredential;

  /// The custom request headers being edited, stored on [LlmCredential.headers].
  final _headers = <HeaderField>[];

  /// The stored credential read into the form. A save waits for it: one
  /// before it lands would write an empty key and drop [_env] / headers.
  Future<void> _loaded = Future.value();

  /// What the endpoint lists: null before the first answer.
  final _listed = nvn<List<LlmModelInfo>>();
  final _listing = false.vn;
  final _listError = nvn<String>();
  Timer? _debounce;
  var _probe = 0;

  @override
  void initState() {
    super.initState();
    for (final c in [_url, _key]) {
      c.addListener(_listSoon);
    }
    _allowInsecure.addListener(_list);
    if (_existing) {
      _loaded = Llm.readCredential(_id)
          .then((c) {
            if (!mounted) return;
            _loadedCredential = c;
            if (c != null) {
              _env = c.env;
              _key.text = c.key ?? '';
            }
            final merged = HttpHeaderRules.merge(widget.args?.headers, c?.headers);
            if (merged.isNotEmpty) {
              // Merge stored headers beneath any headers the user already typed
              // while the async read was in flight so neither is dropped.
              final typedNames = {
                for (final h in _headers)
                  if (h.isNonEmpty) h.name.text.trim().toLowerCase(),
              };
              final prepended = [
                for (final MapEntry(:key, :value) in merged.entries)
                  if (!typedNames.contains(key.toLowerCase())) _header(key, value),
              ];
              if (prepended.isNotEmpty) {
                setState(() => _headers.insertAll(0, prepended));
              }
            }
          }, onError: (Object e, StackTrace s) => Loggers.app.warning('Read credential', e, s))
          .whenComplete(() {
            if (!mounted) return;
            _debounce?.cancel();
            _list();
          });
    } else {
      for (final MapEntry(:key, :value) in (widget.args?.headers ?? const <String, String>{}).entries) {
        _headers.add(_header(key, value));
      }
      _list();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _probe++;
    for (final c in [_name, _url, _key, _extra]) {
      c.dispose();
    }
    for (final h in _headers) {
      h.dispose();
    }
    _listed.dispose();
    _listing.dispose();
    _allowInsecure.dispose();
    _listError.dispose();
    super.dispose();
  }

  String get _baseUrl => _url.text.trim();

  bool get _urlValid {
    final u = Uri.tryParse(_baseUrl);
    return u != null && u.host.isNotEmpty && (u.isScheme('https') || u.isScheme('http'));
  }

  /// Whether [_baseUrl] is plain `http` off this device, which the runtime
  /// refuses unless it is allowed here.
  bool get _insecure => _urlValid && !FlPiLlm.fetchAllowed(Uri.parse(_baseUrl), const {});

  HeaderField _header([String name = '', String value = '']) => HeaderField(
    name: name,
    value: value,
    onChanged: _listSoon,
  );

  /// The complete, well-formed headers as typed, for probing models.
  Map<String, String> get _probeHeaders => HttpHeaderRules.parseComplete(_headers.map((h) => h.pair));

  /// The headers as typed, or null after saying why they cannot be saved.
  Map<String, String>? _readHeaders() {
    final out = HttpHeaderRules.parseStrict(_headers.map((h) => h.pair));
    if (out == null) {
      Toast.warn(llmL10n.providerHeadersInvalid);
      return null;
    }
    if (out.isNotEmpty && _insecure && !_allowInsecure.value) {
      Toast.warn(llmL10n.providerHeadersInsecure);
      return null;
    }
    return out;
  }

  List<String> get _extraIds => [
    for (final m in _extra.text.split(RegExp(r'[,\n]'))) if (m.trim().isNotEmpty) m.trim(),
  ];

  void _listSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _list);
  }

  /// Asks the endpoint for its models. A later call supersedes an earlier one.
  Future<void> _list() async {
    final probe = ++_probe;
    if (!_api.listsModels || !_urlValid) {
      _listed.value = null;
      _listError.value = null;
      _listing.value = false;
      return;
    }
    // Never probe a plain-HTTP endpoint off this device while the switch is
    // off, even if another provider or previous save already allowed the same
    // origin in the runtime's allowlist.
    if (_insecure && !_allowInsecure.value) {
      _listed.value = null;
      _listError.value = _probeHeaders.isNotEmpty ? llmL10n.providerHeadersInsecure : null;
      _listing.value = false;
      return;
    }
    _listing.value = true;
    try {
      final key = _key.text.trim();
      final probeHeaders = _probeHeaders;
      final models = await (await Llm.runtime()).listModels(
        LlmCustomProvider(
          id: _id,
          name: _id,
          api: _api,
          baseUrl: _baseUrl,
          allowInsecure: _insecure && _allowInsecure.value,
        ),
        credential: key.isEmpty && probeHeaders.isEmpty
            ? null
            : LlmCredential.apiKey(key, headers: probeHeaders),
      );
      if (probe != _probe) return;
      _listed.value = models;
      _listError.value = null;
    } catch (e) {
      if (probe != _probe) return;
      _listed.value = null;
      _listError.value = e is LlmException ? e.message : '$e';
    } finally {
      if (probe == _probe) _listing.value = false;
    }
  }

  Future<void> _save() async {
    await _loaded;
    if (!mounted) return;
    final name = _name.text.trim();
    if (name.isEmpty || !_urlValid) {
      Toast.show(libL10n.fail);
      return;
    }
    final headers = _readHeaders();
    if (headers == null) return;
    final extra = _extraIds;
    if (!_api.listsModels && extra.isEmpty) {
      Toast.show(llmL10n.modelsRequired);
      return;
    }
    // Custom headers live on LlmCredential.headers alongside the API key.
    final provider = LlmCustomProvider(
      id: _id,
      name: name,
      api: _api,
      baseUrl: _baseUrl,
      models: extra.isEmpty ? null : extra,
      allowInsecure: _insecure && _allowInsecure.value,
    );
    final previous = _existing ? LlmStores.llm.customProvider(_id) : null;
    final nextCredential = LlmCredential.apiKey(_key.text.trim(), env: _env, headers: headers);
    final urlChanged = previous != null && previous.baseUrl != provider.baseUrl;
    final (_, err) = await context.showLoadingSheet(
      fn: () async {
        Future<void> rollback() async {
          if (urlChanged) {
            try {
              await Llm.setCredential(_id, null);
            } catch (e, s) {
              Loggers.app.warning('Clear credential during rollback', e, s);
            }
          }
          try {
            if (previous != null) {
              LlmStores.llm.putCustomProvider(previous);
            } else {
              LlmStores.llm.removeCustomProvider(_id);
            }
            await Llm.applyCustomProviders();
          } catch (e, s) {
            Loggers.app.warning('Rollback custom provider', e, s);
          }
          if (!urlChanged || _loadedCredential != null) {
            try {
              await Llm.setCredential(_id, _loadedCredential);
            } catch (e, s) {
              Loggers.app.warning('Rollback custom provider credential', e, s);
            }
          }
        }

        if (urlChanged) {
          // Changing baseUrl: clear credentials before switching the live
          // runtime spec so neither old secrets go to the new URL nor new
          // secrets go to the old URL while in-flight requests resolve auth.
          await Llm.setCredential(_id, null);
          try {
            LlmStores.llm.putCustomProvider(provider);
            await Llm.applyCustomProviders();
            await Llm.setCredential(_id, nextCredential);
          } catch (_) {
            await rollback();
            rethrow;
          }
        } else {
          try {
            LlmStores.llm.putCustomProvider(provider);
            // An endpoint without a key (a local server) still gets a
            // credential: that is what makes a provider usable.
            await Llm.setCredential(_id, nextCredential);
            await Llm.applyCustomProviders();
          } catch (_) {
            await rollback();
            rethrow;
          }
        }
      },
    );
    if (err != null) return;
    // Listed in the background: force=true bypasses cached model lists when
    // only credentials or headers changed.
    unawaited(Llm.refresh(only: [_id], force: true).then((errors) {
      if (errors[_id] case final e?) Toast.show('$name: $e');
    }, onError: (Object e, StackTrace s) => Loggers.app.warning('Refresh models', e, s)));
    if (mounted) _back();
  }

  /// Custom request headers, folded by default; aligned with surrounding
  /// [SettingsGroup] cards.
  Widget _buildHeaders(BuildContext context) {
    return SettingsGroup.align(
      context,
      ExpandableTile(
        title: Text(llmL10n.providerHeaders),
        summary: ListenableBuilder(
          listenable: Listenable.merge([
            for (final h in _headers) ...[h.name, h.value],
          ]),
          builder: (_, _) {
            final n = _headers.where((h) => h.isNonEmpty).length;
            return n == 0 ? const SizedBox.shrink() : RowValue('$n');
          },
        ),
        children: [
          if (_headers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: HeaderRows(
                fields: _headers,
                nameHint: 'X-Custom-Header',
                onRemove: (i) => setState(() {
                  _headers.removeAt(i).disposeNextFrame();
                  _listSoon();
                }),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: CardX(
              margin: EdgeInsets.zero,
              child: SettingsRow(
                icon: Icons.add,
                title: llmL10n.providerAddHeader,
                onTap: () => setState(() => _headers.add(_header())),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _back() => widget.onBack != null ? widget.onBack!() : context.pop();

  Future<void> _delete() async {
    final ok = await context.showSheet<bool>(
      title: libL10n.delete,
      child: Text(libL10n.askContinue('${libL10n.delete} ${_name.text}')),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    final (_, err) = await context.showLoadingSheet(
      fn: () async {
        // Delete credential (key + headers) first: if it fails, the provider
        // stays visible so the user can retry without leaving orphan secrets.
        await Llm.setCredential(_id, null);
        LlmStores.llm.removeCustomProvider(_id);
        await Llm.applyCustomProviders();
      },
    );
    if (err != null) return;
    if (mounted) _back();
  }

  @override
  Widget build(BuildContext context) {
    return DetailPage(
      embedded: widget.onBack != null,
      listenable: Listenable.merge([_name, _url, _listed]),
      header: () => ProviderHeader(
          title: _name.text.trim().isEmpty ? llmL10n.customProvider : _name.text.trim(),
          subtitle: [
            if (_baseUrl.isNotEmpty) _baseUrl,
            _api.wire,
            if (_listed.value case final m?) llmL10n.modelsCountFmt(m.length),
          ].join(' · '),
          onBack: _back,
          onRefresh: _api.listsModels ? _list : null,
          onDelete: _existing ? _delete : null,
          onSave: _save,
        ),
      children: [
        SettingsGroup(
          title: llmL10n.endpoint,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Input(controller: _name, label: libL10n.name, autoFocus: !_existing && _name.text.isEmpty),
              Input(controller: _url, label: libL10n.apiEndpoint, hint: 'https://api.example.com/v1'),
              InputDropdown<LlmApi>(
                value: _api,
                label: libL10n.apiProtocol,
                items: LlmApi.values,
                itemText: (a) => a.wire,
                onChanged: (v) {
                  if (v == _api) return;
                  setState(() => _api = v);
                  _list();
                },
              ),
              // Only for an address that needs it: https, and this device,
              // are let through anyway.
              ListenableBuilder(
                listenable: Listenable.merge([_url, _allowInsecure]),
                builder: (_, _) => !_insecure
                    ? const SizedBox.shrink()
                    : SettingsRow(
                        icon: Icons.no_encryption_gmailerrorred_outlined,
                        title: llmL10n.allowInsecure,
                        subtitle: llmL10n.allowInsecureTip,
                        trailing: Switch(
                          value: _allowInsecure.value,
                          onChanged: (v) => _allowInsecure.value = v,
                        ),
                      ),
              ),
            ],
          ),
        ),
        _buildHeaders(context),
        SettingsGroup(
          title: llmL10n.key,
          header: Input(controller: _key, label: libL10n.apiKey, obscureText: true),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([_listed, _listing, _listError]),
          builder: (context, _) {
            final models = _listed.value ?? const <LlmModelInfo>[];
            final err = _listError.value;
            return SettingsGroup(
              title: '${llmL10n.model} · ${models.length}',
              rows: [
                if (_listing.value)
                  SettingsRow(
                    leading: const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)),
                    title: llmL10n.refreshModels,
                    muted: true,
                  )
                else if (err != null)
                  SettingsRow(icon: Icons.error_outline, title: libL10n.error, error: err, trailing: Btn.text(text: libL10n.retry, onTap: _list)),
                for (final m in models)
                  SettingsRow(
                    title: m.name,
                    subtitle: modelSubtitle(m),
                    trailing: FavoriteStar(model: LlmModelRef(_id, m.id)),
                  ),
              ],
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Input(controller: _extra, label: llmL10n.model, hint: 'model-a, model-b', maxLines: 4, minLines: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    child: Text(_api.listsModels ? llmL10n.modelsListedTip : llmL10n.modelsRequired, style: UIs.text12Grey),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
