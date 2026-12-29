import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/src/asr/dictation.dart';
import 'package:fl_pi_llm_ui/src/asr/engine.dart';
import 'package:fl_pi_llm_ui/src/asr/models.dart';
import 'package:fl_pi_llm_ui/src/res/l10n.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:material_ui/material_ui.dart';

/// Microphone trigger beside a [ComposerBox]'s send button.
///
/// Tap to dictate using the resolved on-device speech engine (Apple
/// SpeechAnalyzer on iOS/macOS 26+, falling back to TinyASR with on-demand
/// model downloads elsewhere). Long-press or secondary-click to switch
/// languages or manage downloaded packs.
class VoiceButton extends StatefulWidget {
  const VoiceButton({
    super.key,
    required this.controller,
    this.enabled = true,
  });

  final TextEditingController controller;
  final bool enabled;

  @override
  State<VoiceButton> createState() => _VoiceButtonState();
}

class _VoiceButtonState extends State<VoiceButton> {
  static final _listenable = Listenable.merge([
    VoiceDictation.state,
    VoiceAsrRouter.installProgress,
  ]);

  var _busyTap = false;
  var _tapGen = 0;

  @override
  void didUpdateWidget(covariant VoiceButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _tapGen++;
      VoiceDictation.detach(oldWidget.controller);
    }
    if (oldWidget.enabled && !widget.enabled) {
      _tapGen++;
      VoiceDictation.detach(widget.controller);
    }
  }

  @override
  void dispose() {
    _tapGen++;
    VoiceDictation.detach(widget.controller);
    super.dispose();
  }

  Future<void> _onTap() async {
    // Always allow cancelling an in-flight download or stopping active dictation
    // even if the composer became disabled mid-flight.
    if (VoiceAsrRouter.installProgress.value != null) {
      VoiceAsrRouter.cancelInstall();
      return;
    }

    final snap = VoiceDictation.state.value;
    if (snap.isActiveFor(widget.controller)) {
      if (snap.phase == DictationPhase.starting) {
        await VoiceDictation.cancel();
      } else {
        await VoiceDictation.stop();
      }
      return;
    }

    if (!widget.enabled || _busyTap) return;
    _busyTap = true;
    final tapGen = _tapGen;
    final target = widget.controller;
    bool stillValid() =>
        mounted &&
        widget.enabled &&
        tapGen == _tapGen &&
        identical(widget.controller, target);
    try {
      final locale = Localizations.localeOf(context);
      var lang = AsrModelManager.activeLang(locale);
      final status = await VoiceAsrRouter.statusOf(lang);
      if (!stillValid()) return;

      VoiceAsrEngine engine = status.engine;
      if (!status.installed) {
        if (engine.isSystemManaged) {
          // System-managed SpeechAnalyzer assets install inline without
          // prompting the user to re-pick their language from a 23-item sheet.
          try {
            engine = await VoiceAsrRouter.ensureReady(lang);
          } on VoiceCancelledException {
            return;
          } catch (e) {
            Toast.show('$e');
            return;
          }
          if (!stillValid()) return;
        } else {
          final picked = await showVoiceModelsSheet(
            context,
            selectAndReady: true,
          );
          if (!stillValid() || picked == null) return;
          lang = picked.lang;
          engine = picked.engine;
        }
      }

      await VoiceDictation.start(
        controller: target,
        lang: lang,
        engine: engine,
        permissionDeniedMessage: llmL10n.voicePermissionDenied,
        onError: Toast.show,
      );
    } finally {
      _busyTap = false;
    }
  }

  void _openModels([Offset? _]) {
    if (!widget.enabled) return;
    unawaited(showVoiceModelsSheet(context));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    return ListenableBuilder(
      listenable: _listenable,
      builder: (context, _) {
        final dl = VoiceAsrRouter.installProgress.value;
        final snap = VoiceDictation.state.value;
        final active = snap.isActiveFor(widget.controller);

        if (dl != null) {
          return Tooltip(
            message: libL10n.cancel,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _onTap,
              child: SizedBox(
                width: 32,
                height: 32,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        value: dl.fraction,
                        strokeWidth: 2,
                      ),
                    ),
                    Icon(Icons.close, size: 12, color: scheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          );
        }

        if (active) {
          final finishing = snap.phase == DictationPhase.finishing;
          final busy = snap.phase == DictationPhase.starting || finishing;
          final scale = snap.phase == DictationPhase.listening
              ? 1.0 + (snap.level.clamp(0.0, 1.0) * 0.14)
              : 1.0;
          return Tooltip(
            message: snap.phase == DictationPhase.starting
                ? libL10n.cancel
                : libL10n.stop,
            child: AnimatedScale(
              scale: scale,
              duration: const Duration(milliseconds: 90),
              child: Material(
                color: scheme.errorContainer,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: finishing ? null : _onTap,
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Center(
                      child: busy
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: scheme.onErrorContainer,
                              ),
                            )
                          : Icon(
                              Icons.stop_rounded,
                              size: 18,
                              color: scheme.onErrorContainer,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return GestureDetector(
          onLongPress: _openModels,
          child: Tooltip(
            message: llmL10n.voiceInput,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: widget.enabled ? _onTap : null,
              child: SizedBox(
                width: 32,
                height: 32,
                child: Icon(
                  Icons.mic_none_rounded,
                  size: 18,
                  color: widget.enabled
                      ? scheme.onSurfaceVariant
                      : scheme.onSurfaceVariant.withValues(alpha: 0.38),
                ),
              ),
            ),
          ),
        ).onSecondary(_openModels);
      },
    );
  }
}

/// Opens the speech recognition language and on-demand model sheet.
///
/// When [selectAndReady] is true, selecting a ready language or finishing an
/// install closes the sheet and returns the ready engine so the caller can
/// start dictating immediately.
Future<({AsrLang lang, VoiceAsrEngine engine})?> showVoiceModelsSheet(
  BuildContext context, {
  bool selectAndReady = false,
}) {
  return context.showSheet<({AsrLang lang, VoiceAsrEngine engine})>(
    title: llmL10n.voiceModels,
    child: _VoiceModelsSheetBody(selectAndReady: selectAndReady),
  );
}

class _VoiceModelsSheetBody extends StatefulWidget {
  const _VoiceModelsSheetBody({required this.selectAndReady});

  final bool selectAndReady;

  @override
  State<_VoiceModelsSheetBody> createState() => _VoiceModelsSheetBodyState();
}

class _VoiceModelsSheetBodyState extends State<_VoiceModelsSheetBody> {
  Map<String, VoiceLangStatus> _statuses = const {};
  var _loaded = false;
  var _picking = false;
  var _refreshSeq = 0;

  @override
  void initState() {
    super.initState();
    VoiceAsrRouter.changes.addListener(_onPacksChanged);
    VoiceAsrRouter.installProgress.addListener(_onDownloadProgress);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    VoiceAsrRouter.changes.removeListener(_onPacksChanged);
    VoiceAsrRouter.installProgress.removeListener(_onDownloadProgress);
    super.dispose();
  }

  void _onPacksChanged() {
    unawaited(_refresh());
  }

  void _onDownloadProgress() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    final seq = ++_refreshSeq;
    final map = await VoiceAsrRouter.statusForAll(AsrModelManager.languages);
    if (!mounted || seq != _refreshSeq) return;
    setState(() {
      _statuses = map;
      _loaded = true;
    });
  }

  Future<void> _pickLanguage(AsrLang lang) async {
    if (_picking || VoiceAsrRouter.installProgress.value != null) return;
    _picking = true;
    try {
      AsrModelManager.setActiveLang(lang.code);
      final status = await VoiceAsrRouter.statusOf(lang);
      if (!mounted) return;
      if (status.installed) {
        if (widget.selectAndReady) {
          context.popSheet((lang: lang, engine: status.engine));
        }
        return;
      }

      final engine = await VoiceAsrRouter.ensureReady(lang);
      if (!mounted) return;
      if (widget.selectAndReady) {
        context.popSheet((lang: lang, engine: engine));
      }
    } on VoiceCancelledException {
      return;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return;
      Toast.show('${e.message ?? e}');
    } catch (e) {
      Toast.show('$e');
    } finally {
      _picking = false;
    }
  }

  Future<void> _deletePack(VoiceLangStatus status) async {
    try {
      await status.engine.deleteAssets(status.lang);
    } catch (e) {
      Toast.show('$e');
    }
  }

  Future<void> _editMirror() async {
    final ctrl = TextEditingController(text: LlmStores.llm.asrMirror.get());
    final res = await context.showSheet<String>(
      title: llmL10n.voiceMirror,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          controller: ctrl,
          autoFocus: true,
          hint: AsrModelManager.defaultBaseUrl,
          onSubmitted: context.popSheet,
        ),
      ),
      actions: [Btn.ok(onTap: () => context.popSheet(ctrl.text))],
    );
    if (res == null) return;
    final trimmed = res.trim();
    if (trimmed.isNotEmpty) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null ||
          (uri.scheme != 'https' && uri.scheme != 'http') ||
          uri.host.isEmpty) {
        Toast.show(llmL10n.invalidLinkFmt(trimmed));
        return;
      }
    }
    LlmStores.llm.asrMirror.set(trimmed);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final active = AsrModelManager.activeLang(locale);
    final dl = VoiceAsrRouter.installProgress.value;
    final scheme = context.theme.colorScheme;
    final mirror = LlmStores.llm.asrMirror.get().trim();
    final hasDownloadableTinyAsr = !_loaded ||
        _statuses.values.any((s) => !s.engine.isSystemManaged);

    // Put active language first, then installed languages, then the rest.
    final sorted = [...AsrModelManager.languages]..sort((a, b) {
        if (a.code == active.code) return -1;
        if (b.code == active.code) return 1;
        final ai = (_statuses[a.code]?.installed ?? false) ? 0 : 1;
        final bi = (_statuses[b.code]?.installed ?? false) ? 0 : 1;
        return ai.compareTo(bi);
      });

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: sorted.length,
              itemBuilder: (context, index) {
                final lang = sorted[index];
                final status = _statuses[lang.code];
                final isSelected = lang.code == active.code;
                final isInstalled = _loaded && (status?.installed ?? false);
                final isSystem = status?.engine.isSystemManaged ?? false;
                final isDownloading = dl?.langCode == lang.code;
                final sizeLabel = '${lang.packMiB.toStringAsFixed(1)} MB';

                return ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(
                    isSelected ? Icons.check_circle : Icons.circle_outlined,
                    size: 18,
                    color: isSelected
                        ? scheme.primary
                        : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                  ),
                  title: Text(lang.nativeName),
                  subtitle: isDownloading
                      ? Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: LinearProgressIndicator(value: dl?.fraction),
                        )
                      : null,
                  trailing: isDownloading
                      ? Btn.icon(
                          icon: const Icon(Icons.close, size: 18),
                          text: libL10n.cancel,
                          onTap: VoiceAsrRouter.cancelInstall,
                        )
                      : isInstalled
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  llmL10n.voiceInstalled,
                                  style: UIs.text12Grey,
                                ),
                                if (!isSystem && status != null)
                                  Btn.icon(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: scheme.error,
                                    ),
                                    text: libL10n.delete,
                                    onTap: dl != null
                                        ? null
                                        : () => _deletePack(status),
                                  ),
                              ],
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!isSystem) ...[
                                  Text(sizeLabel, style: UIs.text12Grey),
                                  const SizedBox(width: 6),
                                ],
                                Icon(
                                  Icons.download_outlined,
                                  size: 18,
                                  color: scheme.primary,
                                ),
                              ],
                            ),
                  onTap: dl != null ? null : () => _pickLanguage(lang),
                );
              },
            ),
          ),
          if (hasDownloadableTinyAsr) ...[
            const Divider(height: 1),
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.link, size: 18),
              title: Text(llmL10n.voiceMirror),
              subtitle: mirror.isEmpty
                  ? null
                  : Text(
                      mirror,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UIs.text12Grey,
                    ),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: _editMirror,
            ),
          ],
        ],
      ),
    );
  }
}
