import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:fl_pi_llm_ui/src/core/chats.dart';
import 'package:fl_pi_llm_ui/src/core/llm.dart';
import 'package:fl_pi_llm_ui/src/tools/tool.dart';
import 'package:fl_pi_llm_ui/src/res/l10n.dart';
import 'package:fl_pi_llm_ui/src/view/code.dart';
import 'package:fl_pi_llm_ui/src/view/section_list.dart';
import 'package:intl/intl.dart';

/// Markdown as every message draws it.
class ChatMarkdown extends StatelessWidget {
  const ChatMarkdown(this.data, {super.key, this.forCapture = false, this.muted = false});

  final String data;

  /// Drawn for a screenshot: nothing interactive.
  final bool forCapture;

  /// Thinking: smaller and grey.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = muted
        ? TextStyle(fontSize: 13, height: 1.55, color: UIs.textGrey.color)
        : const TextStyle(fontSize: 14, height: 1.6);
    final body = MarkdownBody(
      data: data,
      builders: {
        'code': CodeElementBuilder(onCopy: forCapture ? null : Pfs.copy, isForCapture: forCapture),
        'latex': LatexElementBuilder(),
      },
      // Built here rather than by `MarkdownStyleSheet.fromTheme`, which takes
      // Flutter's own `ThemeData`: this app draws with material_ui's, and the
      // two are different types. What it fills in from the theme is the same
      // five fields either way.
      styleSheet: _styleSheet(theme).copyWith(
        p: base,
        listBullet: base,
        a: base.copyWith(color: theme.colorScheme.primary),
        code: CodeElementBuilder.inlineStyle(context),
        codeblockDecoration: const BoxDecoration(),
        codeblockPadding: EdgeInsets.zero,
      ),
      extensionSet: MarkdownUtils.extensionSet,
      onTapLink: MarkdownUtils.onLinkTap,
      imageBuilder: _image,
    );
    // One area for the whole body rather than `selectable`, which made each
    // paragraph a `SelectableText` of its own: a selection could not cross
    // from one paragraph or a code block into the next. On every platform: a
    // phone has the same text to copy part of.
    return forCapture ? body : SelectionArea(child: body);
  }

  /// An image by its name and address, never loaded: text the model read can
  /// have it write one whose address carries what else it knows, and asking
  /// for the image would send that.
  static Widget _image(Uri uri, String? title, String? alt) {
    final name = alt ?? '';
    final address = uri.scheme == 'data' ? '' : '$uri';
    return Text.rich(
      TextSpan(
        children: [
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(padding: EdgeInsets.only(right: 7), child: Icon(Icons.image_outlined, size: 17)),
          ),
          TextSpan(text: [name, address].where((s) => s.isNotEmpty).join(' ')),
        ],
      ),
    );
  }

  /// The markdown styles a message starts from, from this app's theme.
  ///
  /// `MarkdownStyleSheet.fromTheme` is the same thing for Flutter's own
  /// `ThemeData`; material_ui's is a different type, and `TextStyle` is not.
  static MarkdownStyleSheet _styleSheet(ThemeData theme) {
    final text = theme.textTheme;
    final body = text.bodyMedium;
    return MarkdownStyleSheet(
      p: body,
      code: body?.copyWith(
        backgroundColor: theme.cardTheme.color,
        fontFamily: 'monospace',
        fontSize: body.fontSize == null ? null : body.fontSize! * 0.85,
      ),
      h1: text.headlineSmall,
      h2: text.titleLarge,
      h3: text.titleMedium,
      h4: text.bodyLarge,
      h5: text.bodyLarge,
      h6: text.bodyLarge,
      blockquote: body,
      listBullet: body,
      tableBody: body,
      tableHead: const TextStyle(fontWeight: FontWeight.w600),
      tableBorder: TableBorder.all(color: theme.dividerColor),
      checkbox: body?.copyWith(color: theme.primaryColor),
    );
  }
}

/// What the thread is drawn as: a user's message, the reply to it (every
/// assistant and tool entry up to the next user message), or a summary.
sealed class ThreadBlock {
  const ThreadBlock();

  /// What it draws, in order; never empty.
  List<LlmEntry> get entries;
}

final class UserBlock extends ThreadBlock {
  const UserBlock(this.entry);
  final LlmEntry entry;

  @override
  List<LlmEntry> get entries => [entry];
}

final class ReplyBlock extends ThreadBlock {
  ReplyBlock(this.entries, {this.to});

  @override
  final List<LlmEntry> entries;

  /// The user message it answers, if the thread has it.
  final LlmEntry? to;
}

final class SummaryBlock extends ThreadBlock {
  const SummaryBlock(this.entry);
  final LlmEntry entry;

  @override
  List<LlmEntry> get entries => [entry];
}

/// [entries] as blocks, in order.
List<ThreadBlock> threadBlocks(List<LlmEntry> entries) {
  final out = <ThreadBlock>[];
  for (final e in entries) {
    switch (e.type) {
      case 'message':
        switch (e.message?.role) {
          case 'user':
            out.add(UserBlock(e));
          case 'assistant' || 'toolResult':
            if (out.lastOrNull case final ReplyBlock r) {
              r.entries.add(e);
            } else {
              out.add(ReplyBlock([e], to: switch (out.lastOrNull) {
                UserBlock(:final entry) => entry,
                _ => null,
              }));
            }
        }
      case 'compaction' || 'branch_summary':
        out.add(SummaryBlock(e));
    }
  }
  return out;
}

/// A block of the thread, as the chat view draws it.
class ThreadBlockView extends StatelessWidget {
  const ThreadBlockView({
    super.key,
    required this.chat,
    required this.block,
    this.streaming,
    this.live = false,
    this.forCapture = false,
  });

  final OpenChat? chat;
  final ThreadBlock block;

  /// The reply being written, when it continues this block.
  final StreamingReply? streaming;

  /// The run is still in this block — between steps, or waiting on the
  /// user: no footer yet.
  final bool live;
  final bool forCapture;

  @override
  Widget build(BuildContext context) {
    return switch (block) {
      UserBlock(:final entry) => _UserMessage(key: ValueKey(entry.id), chat: chat, entry: entry, forCapture: forCapture),
      ReplyBlock(:final entries, :final to) => _Reply(
        entries: entries,
        to: to,
        chat: chat,
        streaming: streaming,
        live: live,
        forCapture: forCapture,
      ),
      SummaryBlock(:final entry) => _Thinking(label: llmL10n.compacted, text: entry.summary ?? '', icon: Icons.compress),
    };
  }
}

/// A reply still being written, with nothing before it in its block.
class StreamingView extends StatelessWidget {
  const StreamingView({super.key, required this.reply});

  final StreamingReply reply;

  @override
  Widget build(BuildContext context) => _Reply(entries: const [], streaming: reply);
}

/// A message the user sent, edited in place: the bubble becomes the field.
class _UserMessage extends StatefulWidget {
  const _UserMessage({super.key, required this.chat, required this.entry, required this.forCapture});

  final OpenChat? chat;
  final LlmEntry entry;
  final bool forCapture;

  @override
  State<_UserMessage> createState() => _UserMessageState();
}

class _UserMessageState extends State<_UserMessage> {
  /// The text being edited, while it is.
  TextEditingController? _editing;

  LlmEntry get entry => widget.entry;

  @override
  void dispose() {
    _editing?.dispose();
    super.dispose();
  }

  void _startEdit() => setState(() => _editing = TextEditingController(text: entry.message!.text));

  void _stopEdit() {
    final c = _editing;
    if (c == null) return;
    setState(() => _editing = null);
    // After the frame: the field is still in this one.
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
  }

  Future<void> _submit(OpenChat chat) async {
    final text = _editing?.text ?? '';
    if (text.trim().isEmpty || chat.running.value) return;
    _stopEdit();
    await Chats.edit(chat.id, entry, text);
  }

  static const _textStyle = TextStyle(fontSize: 14, height: 1.5);

  @override
  Widget build(BuildContext context) {
    final forCapture = widget.forCapture;
    final m = entry.message!;
    // The app's, not the user's: a line across, not a bubble to edit.
    final notice = Chats.noticeOf(m);
    final screen = notice == null ? Chats.contextOf(m) : null;
    if (notice ?? screen case final line?) {
      return Row(
        children: [
          Icon(
            notice != null ? Icons.notifications_none : Icons.visibility_outlined,
            size: 15,
            color: context.theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 7),
          Expanded(child: Text(line, style: UIs.text13Grey)),
        ],
      );
    }
    final images = _imagesOf(m);
    final chat = widget.chat;
    final scheme = context.theme.colorScheme;
    final editing = _editing;
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : Durations.medium1;
    return LayoutBuilder(
      builder: (context, cons) {
        final maxWidth = cons.maxWidth * 0.86 < 560 ? cons.maxWidth * 0.86 : 560.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (images.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  alignment: WrapAlignment.end,
                  children: [for (final i in images) _ImageThumb(data: i.$1)],
                ),
              ),
            if (editing != null && chat != null || m.text.isNotEmpty)
              // The bubble grows into the field and back: the two cross-fade
              // while the size follows.
              AnimatedSizeX(
                duration: duration,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topRight,
                child: AnimatedSwitcher(
                  duration: duration,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topRight,
                    children: [...previous, ?current],
                  ),
                  child: editing != null && chat != null
                      ? KeyedSubtree(key: const ValueKey('edit'), child: _editor(context, chat, editing, maxWidth))
                      : Container(
                          key: const ValueKey('text'),
                          constraints: BoxConstraints(maxWidth: maxWidth),
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer.withValues(alpha: 0.6),
                            borderRadius: CardX.borderRadius,
                          ),
                          child: forCapture ? Text(m.text, style: _textStyle) : SelectableText(m.text, style: _textStyle),
                        ),
                ),
              ),
            if (!forCapture && chat != null && editing == null) ...[
              const SizedBox(height: 2),
              _actions(context, chat, m),
            ],
          ],
        );
      },
    );
  }

  Widget _actions(BuildContext context, OpenChat chat, LlmMessage m) {
    final versions = chat.editsOf(entry);
    final idx = versions.indexWhere((e) => e.id == entry.id);
    return chat.running.listenVal((running) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (versions.length > 1) ...[
            _SmallBtn(
              Icons.chevron_left,
              libL10n.previous,
              idx > 0 && !running ? () => Chats.switchTo(chat.id, versions[idx - 1]) : null,
            ),
            Text('${idx + 1}/${versions.length}', style: _tabular12),
            _SmallBtn(
              Icons.chevron_right,
              libL10n.next,
              idx < versions.length - 1 && !running ? () => Chats.switchTo(chat.id, versions[idx + 1]) : null,
            ),
          ],
          _SmallBtn(Icons.content_copy, libL10n.copy, () {
            Pfs.copy(m.text);
            Toast.show(llmL10n.copied);
          }),
          if (!running) _SmallBtn(Icons.edit_outlined, libL10n.edit, _startEdit),
        ],
      );
    });
  }

  /// The bubble as a field, as wide as a bubble gets: Esc leaves it, and
  /// Ctrl/Cmd+Enter sends it, as a new version of the message.
  Widget _editor(BuildContext context, OpenChat chat, TextEditingController ctrl, double maxWidth) {
    final scheme = context.theme.colorScheme;
    return Container(
      width: maxWidth,
      padding: const EdgeInsets.fromLTRB(13, 9, 7, 5),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: CardX.borderRadius,
      ),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _stopEdit,
          const SingleActivator(LogicalKeyboardKey.enter, control: true): () => _submit(chat),
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): () => _submit(chat),
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              minLines: 1,
              maxLines: 12,
              keyboardType: TextInputType.multiline,
              style: _textStyle,
              decoration: const InputDecoration.collapsed(hintText: ''),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Btn.text(text: libL10n.cancel, onTap: _stopEdit),
                chat.running.listenVal(
                  (running) => Btn.text(text: llmL10n.send, onTap: running ? null : () => _submit(chat)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One reply: its thinking, the tools it called, what it said, and a footer.
class _Reply extends StatelessWidget {
  const _Reply({required this.entries, this.to, this.chat, this.streaming, this.live = false, this.forCapture = false});

  final List<LlmEntry> entries;

  /// The user message answered: its askings are this reply's versions.
  final LlmEntry? to;
  final OpenChat? chat;
  final StreamingReply? streaming;
  final bool live;
  final bool forCapture;

  @override
  Widget build(BuildContext context) {
    final results = <String, LlmMessage>{};
    for (final e in entries) {
      final m = e.message;
      if (m?.role == 'toolResult') results[m!.json['toolCallId'] as String? ?? ''] = m;
    }
    final called = <String>{};
    final children = <Widget>[];
    // Thinking and tool calls between what the reply says.
    final steps = <_Step>[];
    void flush() {
      if (steps.isEmpty) return;
      children.add(_StepGroup(key: ValueKey(steps.first.id), steps: [...steps], grouped: !forCapture));
      steps.clear();
    }

    // A call with no result yet may still get one.
    final waiting = live || streaming != null;

    LlmMessage? last;
    for (final e in entries) {
      final m = e.message;
      if (m == null) continue;
      if (m.role == 'toolResult') {
        // Drawn with its call; one whose call is not in this block alone.
        final id = m.json['toolCallId'] as String? ?? '';
        if (!called.contains(id)) {
          steps.add(_Step('result/$id', _ToolCard(name: m.json['toolName'] as String? ?? '?', args: const {}, result: m)));
        }
        continue;
      }
      last = m;
      if (m.thinking.isNotEmpty && !forCapture) {
        // Measured while it streamed; else, a step that only thought and
        // called tools took as long as its message was open.
        final ms = chat?.thoughtMs[e.id] ??
            (m.text.isEmpty && m.json['timestamp'] is int ? e.timestamp - (m.json['timestamp'] as int) : null);
        steps.add(_Step('thinking/${e.id}', _Thinking(
          label: ms == null || ms <= 0 ? llmL10n.thought : llmL10n.thoughtForFmt(formatSeconds(ms)),
          text: m.thinking,
        )));
      }
      for (final c in m.toolCalls) {
        final id = c['id'] as String? ?? '';
        called.add(id);
        steps.add(_Step('call/$id', _ToolCard(
          name: c['name'] as String? ?? '?',
          args: (c['arguments'] as Map?)?.cast<String, Object?>() ?? const {},
          result: results[id],
          waiting: waiting,
        )));
      }
      if (m.text.isNotEmpty || m.stopReason == 'aborted' || m.stopReason == 'error') flush();
      if (m.text.isNotEmpty) children.add(ChatMarkdown(m.text, forCapture: forCapture));
      if (m.stopReason == 'aborted') children.add(Text(libL10n.stopped, style: UIs.text13Grey));
      if (m.stopReason == 'error' && (m.errorMessage ?? '').isNotEmpty) {
        children.add(Text(m.errorMessage!, style: TextStyle(fontSize: 13, color: context.theme.colorScheme.error)));
      }
    }
    // What is still being written stays out of the group until it is done.
    flush();
    final s = streaming;
    if (s != null) {
      if (s.thinking.isNotEmpty) {
        children.add(_Thinking(label: libL10n.thinking, text: s.thinking, open: s.text.isEmpty));
      }
      for (final t in s.tools) {
        children.add(_ToolCard(name: t, args: const {}, running: true));
      }
      if (s.text.isNotEmpty) children.add(ChatMarkdown(s.text));
      if (s.text.isEmpty && s.thinking.isEmpty && s.tools.isEmpty) {
        children.add(const SizedLoading(20, padding: 6, builder: SizedLoading.circularBuilder));
      }
    } else if (last != null && !live && !forCapture) {
      children.add(_footer(context));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children.joinWith(const SizedBox(height: 9)));
  }

  Widget _footer(BuildContext context) {
    final texts = <String>[];
    var tokens = 0;
    String? model;
    for (final e in entries) {
      final m = e.message;
      if (m?.role != 'assistant') continue;
      if (m!.text.isNotEmpty) texts.add(m.text);
      if (m.usage?['totalTokens'] case final int t) tokens += t;
      final id = m.json['model'] as String?;
      final provider = m.json['provider'] as String?;
      if (id != null) model = (provider == null ? null : Llm.info(LlmModelRef(provider, id))?.name) ?? id;
    }
    final chat = this.chat;
    final to = this.to;
    final replies = chat == null || to == null ? const <LlmEntry>[] : chat.repliesOf(to);
    final idx = replies.indexWhere((e) => e.id == to?.id);
    return DefaultTextStyle.merge(
      style: _tabular12,
      child: Row(
        children: [
          if (chat != null && to != null)
            chat.running.listenVal((running) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (replies.length > 1) ...[
                    _SmallBtn(
                      Icons.chevron_left,
                      libL10n.previous,
                      idx > 0 && !running ? () => Chats.switchTo(chat.id, replies[idx - 1]) : null,
                    ),
                    Text('${idx + 1}/${replies.length}'),
                    _SmallBtn(
                      Icons.chevron_right,
                      libL10n.next,
                      idx < replies.length - 1 && !running ? () => Chats.switchTo(chat.id, replies[idx + 1]) : null,
                    ),
                  ],
                  if (!running) _SmallBtn(Icons.refresh, llmL10n.regenerate, () => Chats.regenerate(chat.id, to)),
                ],
              );
            }),
          if (texts.isNotEmpty)
            _SmallBtn(Icons.content_copy, libL10n.copy, () {
              Pfs.copy(texts.join('\n\n'));
              Toast.show(llmL10n.copied);
            }),
          if (tokens > 0) Text(llmL10n.tokensFmt(NumberFormat.decimalPattern(llmL10n.localeName).format(tokens))),
          if (tokens > 0 && model != null) const Text('·'),
          if (model != null) Flexible(child: Text(model, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ].joinWith(const SizedBox(width: 5)),
      ),
    );
  }
}

/// A tool the reply called: what, with what, and how it went. Opens to the
/// result.
class _ToolCard extends StatefulWidget {
  const _ToolCard({required this.name, required this.args, this.result, this.running = false, this.waiting = false});

  final String name;
  final Map<String, Object?> args;
  final LlmMessage? result;
  final bool running;

  /// The reply is still going: a call with no result yet may get one.
  final bool waiting;

  bool get isRunning => running || result == null && waiting;
  bool get failed => result?.json['isError'] == true;

  /// Ended with no result: the reply stopped before it came.
  bool get stopped => !isRunning && result == null;

  @override
  State<_ToolCard> createState() => _ToolCardState();
}

class _ToolCardState extends State<_ToolCard> {
  var _open = false;

  void _toggle() {
    setState(() => _open = !_open);
    _StepToggled(_open).dispatch(context);
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final summary = widget.args.isEmpty ? '' : Tools.summaryOf(widget.name, widget.args);
    final text = result?.text ?? '';
    final details = (result?.json['details'] as Map?)?.cast<String, Object?>();
    final facts = [
      if (details?['status'] case final Object status) '$status',
      if (details?['ms'] case final int ms) formatSeconds(ms),
    ].join(' · ');
    return _ToolShell(
      onTap: text.isEmpty ? null : _toggle,
      header: _ToolHeader(
        tool: widget.name,
        title: Tools.labelOf(widget.name, widget.args),
        subtitle: summary,
        trailing: [
          if (facts.isNotEmpty) Text(facts, style: _tabular12),
          _ToolState(running: widget.isRunning, failed: widget.failed, stopped: widget.stopped),
        ],
      ),
      body: _open && text.isNotEmpty
          ? SelectableText(text.length > 20000 ? '${text.substring(0, 20000)}\n…' : text, style: _mono12)
          : null,
    );
  }
}

/// A step of a reply: thinking or a tool call, by an id that stays the same
/// as the reply grows.
class _Step {
  const _Step(this.id, this.child);

  final String id;
  final Widget child;
}

/// A step opened or closed by the user.
class _StepToggled extends Notification {
  const _StepToggled(this.open);

  final bool open;
}

/// Steps of a reply in a row. Two tool calls or more are one card: the
/// latest call on it, every step under it once opened.
class _StepGroup extends StatefulWidget {
  const _StepGroup({super.key, required this.steps, this.grouped = true});

  final List<_Step> steps;

  /// Whether two calls or more fold into a card; a capture shows them all.
  final bool grouped;

  @override
  State<_StepGroup> createState() => _StepGroupState();
}

class _StepGroupState extends State<_StepGroup> {
  /// Open as the user last left a step: one opened before the steps folded
  /// stays in view, with what it showed.
  var _open = false;

  /// Each step keeps its state when it moves into the card.
  final _keys = <String, GlobalKey>{};

  Widget _steps() {
    final ids = {for (final s in widget.steps) s.id};
    _keys.removeWhere((id, _) => !ids.contains(id));
    return NotificationListener<_StepToggled>(
      onNotification: (n) {
        _open = n.open;
        return true;
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final s in widget.steps) KeyedSubtree(key: _keys.putIfAbsent(s.id, GlobalKey.new), child: s.child),
        ].joinWith(const SizedBox(height: 9)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tools = widget.steps.map((s) => s.child).whereType<_ToolCard>().toList();
    if (!widget.grouped || tools.length < 2) return _steps();
    final last = tools.last;
    final summary = last.args.isEmpty ? '' : Tools.summaryOf(last.name, last.args);
    final running = tools.any((t) => t.isRunning);
    final failed = tools.any((t) => t.failed);
    return _ToolShell(
      onTap: () => setState(() => _open = !_open),
      header: _ToolHeader(
        tool: last.name,
        title: llmL10n.toolCallsFmt(tools.length),
        subtitle: summary.isEmpty ? Tools.labelOf(last.name, last.args) : summary,
        trailing: [
          Icon(_open ? Icons.expand_more : Icons.chevron_right, size: 17, color: UIs.textGrey.color),
          _ToolState(running: running, failed: failed, stopped: !running && !failed && tools.any((t) => t.stopped)),
        ],
      ),
      body: _open ? _steps() : null,
    );
  }
}

/// The card a tool call, or a group of them, is drawn on.
class _ToolShell extends StatelessWidget {
  const _ToolShell({required this.header, this.body, this.onTap});

  final Widget header;
  final Widget? body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = this.body;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Material(
        color: context.theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(9),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                if (body != null) Padding(padding: const EdgeInsets.only(top: 9), child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tool's icon, a title, a line under it, and what goes at the end.
class _ToolHeader extends StatelessWidget {
  const _ToolHeader({required this.tool, required this.title, required this.subtitle, required this.trailing});

  final String tool;
  final String title;
  final String subtitle;
  final List<Widget> trailing;

  static IconData iconOf(String name) => switch (Tools.internal(name)) {
    ToolFunc(:final icon?) => icon,
    TfHttpReq() => Icons.language,
    TfHistory() => Icons.history,
    TfMemory() => Icons.psychology_alt_outlined,
    _ => Icons.extension_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final color = context.theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        if (McpTools.serverOfTool(tool) case final server?)
          McpIconView(server: server, tool: tool, size: 19, color: color)
        else
          Icon(iconOf(tool), size: 19, color: color),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w500),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _mono12.copyWith(color: UIs.textGrey.color),
                ),
            ],
          ),
        ),
        ...trailing,
      ].joinWith(const SizedBox(width: 11)),
    );
  }
}

/// Running, failed, stopped or done.
class _ToolState extends StatelessWidget {
  const _ToolState({required this.running, required this.failed, this.stopped = false});

  final bool running;
  final bool failed;
  final bool stopped;

  @override
  Widget build(BuildContext context) {
    if (running) return const SizedLoading(21, padding: 4, builder: SizedLoading.circularBuilder);
    if (stopped) return Icon(Icons.remove_circle_outline, size: 17, color: UIs.textGrey.color);
    return Icon(
      failed ? Icons.error : Icons.check_circle,
      size: 17,
      color: failed ? StateColors.failed : StateColors.running,
    );
  }
}

/// Thinking — or a summary: a line that opens to the text under it.
class _Thinking extends StatefulWidget {
  const _Thinking({required this.label, required this.text, this.open = false, this.icon = Icons.psychology_outlined});

  final String label;
  final String text;
  final bool open;
  final IconData icon;

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking> {
  late var _open = widget.open;

  @override
  void didUpdateWidget(covariant _Thinking old) {
    super.didUpdateWidget(old);
    // Closes by itself once the answer starts, unless the user opened it.
    if (old.open && !widget.open) _open = false;
  }

  @override
  Widget build(BuildContext context) {
    final grey = UIs.textGrey.color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: () {
            setState(() => _open = !_open);
            _StepToggled(_open).dispatch(context);
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(widget.icon, size: 19, color: grey),
              Text(widget.label, style: TextStyle(fontSize: 13, color: grey)),
              Icon(_open ? Icons.expand_more : Icons.chevron_right, size: 17, color: grey),
            ].joinWith(const SizedBox(width: 7)),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 9),
            child: ChatMarkdown(widget.text, muted: true),
          ),
      ],
    );
  }
}

/// A tool call waiting on the user, where the reply stopped for it.
class ApprovalCard extends StatelessWidget {
  const ApprovalCard({super.key, required this.chatId, required this.pending});

  final String chatId;
  final PendingApproval pending;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final call = pending.call;
    final tool = Tools.internal(call.name);
    final detail = call.args.isEmpty ? call.name : Tools.summaryOf(call.name, call.args);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: CardX.borderRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.gpp_maybe_outlined, size: 20, color: scheme.primary),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    llmL10n.allowToolFmt(Tools.labelOf(call.name)),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            tool?.preview(context, call.args, chatId) ??
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(9)),
                  child: SelectableText(detail, style: _mono12.copyWith(height: 1.5)),
                ),
            Row(
              children: [
                Expanded(child: Text(llmL10n.replyWaits, style: UIs.text12Grey)),
                Btn.text(text: llmL10n.deny, onTap: () => Chats.answer(chatId, ApprovalAnswer.deny)),
                if (tool?.allowAlways ?? true)
                  Btn.text(text: llmL10n.allowAlways, onTap: () => Chats.answer(chatId, ApprovalAnswer.always)),
                Btn.text(text: llmL10n.allow, onTap: () => Chats.answer(chatId, ApprovalAnswer.once)),
              ].joinWith(const SizedBox(width: 3)),
            ),
          ].joinWith(const SizedBox(height: 9)),
        ),
      ),
    );
  }
}

class _SmallBtn extends StatelessWidget {
  const _SmallBtn(this.icon, this.tip, this.onTap);

  final IconData icon;
  final String tip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Btn.icon(icon: Icon(icon, size: 17), text: tip, onTap: onTap);
}

class _ImageThumb extends StatefulWidget {
  const _ImageThumb({required this.data});

  final String data;

  @override
  State<_ImageThumb> createState() => _ImageThumbState();
}

class _ImageThumbState extends State<_ImageThumb> {
  /// Decoded once: a new [Uint8List] each build is a new [MemoryImage] to
  /// the image cache, decoded again and flickering.
  late Uint8List _bytes = base64Decode(widget.data);

  @override
  void didUpdateWidget(_ImageThumb old) {
    super.didUpdateWidget(old);
    if (old.data != widget.data) _bytes = base64Decode(widget.data);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => showDialog<void>(
        context: context,
        builder: (ctx) => GestureDetector(
          onTap: () => Navigator.of(ctx).pop(),
          child: InteractiveViewer(child: Image.memory(bytes)),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          width: 120,
          height: 120,
          child: Semantics(
            image: true,
            label: llmL10n.image,
            child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
          ),
        ),
      ),
    );
  }
}

/// `0.4 s`, `6 s`, `1 min 5 s`.
String formatSeconds(int ms) {
  final s = ms / 1000;
  if (s < 10) return llmL10n.secondsFmt(s.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), ''));
  if (s < 60) return llmL10n.secondsFmt('${s.round()}');
  return llmL10n.minutesSecondsFmt(s ~/ 60, (s % 60).round());
}

final _mono12 = Mono.style(height: 16 / 12);
final _tabular12 = UIs.text12Grey.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

List<(String, String)> _imagesOf(LlmMessage m) {
  final c = m.json['content'];
  if (c is! List) return const [];
  return [
    for (final p in c.whereType<Map>())
      if (p['type'] == 'image') (p['data'] as String, p['mimeType'] as String? ?? 'image/png'),
  ];
}

/// An MCP server's icon, or its tool's: the first of [McpTools.iconsOf] that
/// loads, the extension glyph until one does and when none does.
class McpIconView extends StatefulWidget {
  const McpIconView({super.key, required this.server, this.tool, required this.size, this.color});

  final String server;
  final String? tool;
  final double size;
  final Color? color;

  @override
  State<McpIconView> createState() => _McpIconViewState();
}

class _McpIconViewState extends State<McpIconView> {
  /// Those that did not load, this run: a favicon a site does not have is
  /// asked for once, not by every card.
  static final _failed = <Uri>{};

  void _fail(Uri u) {
    if (!_failed.add(u)) return;
    // Not in the build that found out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(Icons.extension_outlined, size: widget.size, color: widget.color);
    final dark = context.theme.brightness == Brightness.dark;
    final source = McpTools.iconsOf(widget.server, name: widget.tool, dark: dark).firstWhereOrNull((c) => !_failed.contains(c.uri));
    if (source == null) return fallback;
    final u = source.uri;
    final size = widget.size;
    Widget onError(BuildContext _, Object _, StackTrace? _) {
      _fail(u);
      return fallback;
    }

    final Widget image;
    if (u.data case final data?) {
      final bytes = data.contentAsBytes();
      image = source.svg || data.mimeType == 'image/svg+xml'
          ? SvgPicture.memory(bytes, width: size, height: size, errorBuilder: onError)
          : Image.memory(bytes, width: size, height: size, errorBuilder: onError);
    } else if (source.svg) {
      image = SvgPicture.network(
        '$u',
        width: size,
        height: size,
        placeholderBuilder: (_) => fallback,
        errorBuilder: onError,
      );
    } else {
      image = Image.network(
        '$u',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        // The glyph while it loads, so a card does not jump when it arrives.
        frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : fallback,
        errorBuilder: onError,
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(4), child: image);
  }
}
