import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fl_pi_llm_ui/src/core/credentials.dart';
import 'package:fl_pi_llm_ui/src/core/llm.dart';
import 'package:fl_pi_llm_ui/src/res/l10n.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:fl_pi_llm_ui/src/tools/tool.dart';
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

/// A header being edited.
typedef _Header = ({TextEditingController name, TextEditingController value});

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

  /// The custom request headers being edited, kept with the key on save.
  final _headers = <_Header>[];

  /// The stored credential read into the form. A save waits for it: one
  /// before it lands wrote an empty key and dropped [_env].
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
    // The headers kept with this provider's key, over any an older record
    // or a deep link brought.
    for (final MapEntry(:key, :value) in {
      ...?widget.args?.headers,
      ...StoreCredentials.headersOf(_id),
    }.entries) {
      _headers.add(_header(key, value));
    }
    for (final c in [_url, _key]) {
      c.addListener(_listSoon);
    }
    _allowInsecure.addListener(_list);
    if (_existing) {
      _loaded = Llm.readCredential(_id).then((c) {
        if (!mounted || c == null) return;
        _env = c.env;
        _key.text = c.key ?? '';
      }, onError: (Object e, StackTrace s) => Loggers.app.warning('Read credential', e, s));
    }
    _list();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _probe++;
    for (final c in [_name, _url, _key, _extra]) {
      c.dispose();
    }
    for (final h in _headers) {
      h.name.dispose();
      h.value.dispose();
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

  _Header _header([String name = '', String value = '']) {
    final h = (name: TextEditingController(text: name), value: TextEditingController(text: value));
    h.name.addListener(_listSoon);
    h.value.addListener(_listSoon);
    return h;
  }

  /// The complete, well-formed headers as typed, for asking the endpoint
  /// for its models: a half-typed row is left out until it is finished,
  /// and a name typed twice (headers are case-insensitive) is kept once,
  /// with the last row's value and spelling.
  Map<String, String> get _probeHeaders {
    final out = <String, String>{};
    for (final h in _headers) {
      final name = h.name.text.trim(), value = h.value.text.trim();
      if (!McpSecret.isHeaderName(name) ||
          value.isEmpty ||
          h.value.text.contains('\n') ||
          h.value.text.contains('\r')) {
        continue;
      }
      out.removeWhere((k, _) => k.toLowerCase() == name.toLowerCase());
      out[name] = value;
    }
    return out;
  }

  /// The headers as typed, or null after saying why they cannot be saved:
  /// a name that is not a header name, a missing value, or the same name
  /// twice (headers are case-insensitive, and one value must win).
  Map<String, String>? _readHeaders() {
    final out = <String, String>{};
    for (final h in _headers) {
      final name = h.name.text.trim(), value = h.value.text.trim();
      if (name.isEmpty && value.isEmpty) continue;
      if (!McpSecret.isHeaderName(name) ||
          value.isEmpty ||
          value.contains('\n') ||
          value.contains('\r') ||
          out.keys.any((k) => k.toLowerCase() == name.toLowerCase())) {
        Toast.warn(llmL10n.providerHeadersInvalid);
        return null;
      }
      out[name] = value;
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
    _listing.value = true;
    try {
      final key = _key.text.trim();
      final models = await (await Llm.runtime()).listModels(
        LlmCustomProvider(
          id: _id,
          name: _id,
          api: _api,
          baseUrl: _baseUrl,
          headers: _probeHeaders.isEmpty ? null : _probeHeaders,
          allowInsecure: _insecure && _allowInsecure.value,
        ),
        credential: key.isEmpty ? null : LlmCredential.apiKey(key),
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
    // The headers are not part of the stored provider: they are kept
    // with its key, and rejoined when the providers are applied.
    final provider = LlmCustomProvider(
      id: _id,
      name: name,
      api: _api,
      baseUrl: _baseUrl,
      models: extra.isEmpty ? null : extra,
      allowInsecure: _insecure && _allowInsecure.value,
    );
    final (_, err) = await context.showLoadingSheet(
      fn: () async {
        // Headers first: failing here leaves at worst orphan headers for
        // a new provider, which apply ignores while no provider record
        // exists yet.
        if (!StoreCredentials.setHeaders(_id, headers)) {
          throw StateError('Failed to save the provider headers');
        }
        // An endpoint without a key (a local server) still gets a
        // credential: that is what makes a provider usable.
        await Llm.setCredential(_id, LlmCredential.apiKey(_key.text.trim(), env: _env));
        LlmStores.llm.putCustomProvider(provider);
        await Llm.applyCustomProviders();
      },
    );
    if (err != null) return;
    // Listed in the background: the page is done with it.
    unawaited(Llm.refresh(only: [_id]).then((errors) {
      if (errors[_id] case final e?) Toast.show('$name: $e');
    }, onError: (Object e, StackTrace s) => Loggers.app.warning('Refresh models', e, s)));
    if (mounted) _back();
  }

  /// The custom headers, folded by default: most providers need none, and
  /// the count on the heading row says whether this one has any. Below
  /// the endpoint group, whose plain-HTTP switch governs them too.
  Widget _buildHeaders() {
    return ExpandableTile(
      title: Text(llmL10n.providerHeaders),
      summary: ListenableBuilder(
        listenable: Listenable.merge([
          for (final h in _headers) ...[h.name, h.value],
        ]),
        builder: (_, _) {
          final n = _headers.where((h) => h.name.text.trim().isNotEmpty || h.value.text.trim().isNotEmpty).length;
          return n == 0 ? const SizedBox.shrink() : RowValue('$n');
        },
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 6, 13, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, h) in _headers.indexed)
                Row(
                  children: [
                    Expanded(flex: 2, child: Input(controller: h.name, label: libL10n.name, hint: 'X-Custom-Header')),
                    Expanded(flex: 3, child: Input(controller: h.value, label: libL10n.value, obscureText: true)),
                    Btn.icon(
                      icon: const Icon(Icons.remove_circle_outline, size: 19),
                      text: libL10n.delete,
                      onTap: () => setState(() {
                        final removed = _headers.removeAt(i);
                        // After the frame: the fields are still in this one.
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          removed.name.dispose();
                          removed.value.dispose();
                        });
                        _listSoon();
                      }),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 6, 13, 6),
          child: Text(llmL10n.providerHeadersTip, style: UIs.text12Grey),
        ),
        SettingsRow(
          icon: Icons.add,
          title: llmL10n.providerAddHeader,
          onTap: () => setState(() => _headers.add(_header())),
        ),
      ],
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
        LlmStores.llm.removeCustomProvider(_id);
        var deleted = false;
        try {
          await Llm.setCredential(_id, null);
          deleted = true;
        } finally {
          // Even when the credential goes its own way (a host's injected
          // [LlmCredentials] knows nothing of headers): they go with it.
          if (!StoreCredentials.setHeaders(_id, const {}) && deleted) {
            throw StateError('Failed to delete the provider headers');
          }
        }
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
        _buildHeaders(),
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
