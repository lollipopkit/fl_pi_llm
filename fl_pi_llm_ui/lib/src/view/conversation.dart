import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/src/config.dart';
import 'package:fl_pi_llm_ui/src/core/chats.dart';
import 'package:fl_pi_llm_ui/src/view/ask_user_card.dart';
import 'package:fl_pi_llm_ui/src/res/l10n.dart';
import 'package:fl_pi_llm_ui/src/view/message.dart';
import 'package:fl_pi_llm_ui/src/view/pull_actions.dart';
import 'package:material_ui/material_ui.dart';

/// A chat's conversation: its thread, the reply being written, the tool
/// call waiting on the user, and what went wrong. Opens the chat.
class LlmConversation extends StatefulWidget {
  const LlmConversation({super.key, required this.chatId, this.pullDown, this.pullUp, this.showLoading = true});

  /// Whether the thread itself says a reply is on its way: a spinner while
  /// the chat opens, and while it runs with nothing written yet. Off for an
  /// app that shows a running chat elsewhere — in its bar, in its list of
  /// chats — where a second spinner is only noise.
  final bool showLoading;

  final String chatId;

  /// What pulling down past the top does, and pulling up past the end.
  final PullAction? pullDown;
  final PullAction? pullUp;

  @override
  State<LlmConversation> createState() => _LlmConversationState();
}

class _LlmConversationState extends State<LlmConversation> {
  late final Future<OpenChat> _open = Chats.open(widget.chatId);
  final _scroll = ScrollController();

  /// Whether the view follows new content: off once the user scrolls up,
  /// on again once they are back at the bottom.
  var _follows = true;

  /// The last entry seen: a new message from the user scrolls down to it
  /// wherever the view was.
  String? _lastEntry;

  /// The entry whose block the thread is laid out from. What comes before it
  /// is laid out upwards, so an earlier page moves nothing that is shown: a
  /// page starts at a user message, and changes no block after it.
  String? _anchor;

  static const _center = ValueKey('anchor');

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      // By where it is, however it got there: a drag, a key, the scrollbar.
      _follows = p.pixels >= p.maxScrollExtent - 8;
      _loadEarlier();
    });
    _open.then((c) {
      c.streaming.addListener(_follow);
      c.entries.addListener(_follow);
      c.approvals.addListener(_follow);
      _lastEntry = c.entries.value.lastOrNull?.id;
      if (LlmUi.scrollAfterSwitch() || c.entries.value.length < 3) _jumpToEnd(force: true);
      // A page may be too short to scroll.
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadEarlier());
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _open.then((c) {
      c.streaming.removeListener(_follow);
      c.entries.removeListener(_follow);
      c.approvals.removeListener(_follow);
    }, onError: (_) {});
    _scroll.dispose();
    super.dispose();
  }

  void _follow() {
    final chat = Chats.openOf(widget.chatId);
    final last = chat?.entries.value.lastOrNull;
    if (last != null && last.id != _lastEntry) {
      _lastEntry = last.id;
      if (last.message?.role == 'user') {
        _jumpToEnd(force: true);
        return;
      }
    }
    if (_follows && LlmUi.scrollBottom()) _jumpToEnd();
  }

  /// A page is being read, or not laid out yet.
  var _loadingEarlier = false;

  /// Reads the page before what is shown, once near its top.
  void _loadEarlier() {
    final chat = Chats.openOf(widget.chatId);
    if (chat == null || !chat.hasEarlier.value || _loadingEarlier || !_scroll.hasClients) return;
    if (_scroll.position.extentBefore > _scroll.position.viewportDimension) return;
    _loadingEarlier = true;
    final read = chat.entries.value.length;
    chat.loadEarlier().then((_) {
      // Nothing to keep in place while all of it is on screen: laid out from
      // the new first, so the end is not left with space under it.
      if (_follows && _scroll.hasClients && _scroll.position.maxScrollExtent <= 0) {
        _anchor = null;
        _jumpToEnd(force: true);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadingEarlier = false;
        // Still near the top: a page may be short.
        if (mounted && chat.entries.value.length > read) _loadEarlier();
      });
    }, onError: (Object e) {
      _loadingEarlier = false;
      Loggers.app.warning('Read earlier messages of ${widget.chatId}', e);
    });
  }

  /// Which of [blocks] the thread is laid out from: the first there was, for
  /// as long as it is there.
  int _anchorOf(List<ThreadBlock> blocks) {
    final i = blocks.indexWhere((b) => b.entries.any((e) => e.id == _anchor));
    if (i >= 0) return i;
    _anchor = blocks.firstOrNull?.entries.first.id;
    return 0;
  }

  /// To the end; unless [force], only while following and not while the
  /// list moves: a jump would end a drag, a fling or a scroll by key.
  void _jumpToEnd({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      if (!force && (!_follows || p.isScrollingNotifier.value)) return;
      p.jumpTo(p.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OpenChat>(
      future: _open,
      builder: (context, snap) {
        if (snap.hasError) {
          return EmptyPane(icon: Icons.error_outline, title: libL10n.error, label: '${snap.error}');
        }
        final chat = snap.data;
        if (chat == null) {
          return widget.showLoading
              ? const Center(child: SizedLoading(25, padding: 3, builder: SizedLoading.circularBuilder))
              : UIs.placeholder;
        }
        // Not on each streamed token: that is the last block's alone.
        return ListenableBuilder(
          listenable: Listenable.merge([
            chat.entries,
            chat.hasEarlier,
            chat.error,
            chat.approvals,
            chat.pendingInput,
            chat.running,
            chat.interrupted,
          ]),
          builder: (context, _) {
            final blocks = threadBlocks(chat.entries.value);
            final error = chat.error.value;
            final pending = chat.approvals.value.firstOrNull;
            final lastIsReply = blocks.lastOrNull is ReplyBlock;
            Widget view(int i, ThreadBlock b, [StreamingReply? streaming]) => ThreadBlockView(
              key: ValueKey(b.entries.first.id),
              chat: chat,
              block: b,
              streaming: streaming,
              live: chat.running.value && i == blocks.length - 1,
            );
            final anchor = _anchorOf(blocks);
            // From the anchor up.
            final above = <Widget>[
              for (var i = anchor - 1; i >= 0; i--) view(i, blocks[i]),
              // Read when scrolled near: see _loadEarlier.
              if (chat.hasEarlier.value)
                const Center(child: SizedLoading(20, padding: 3, builder: SizedLoading.circularBuilder)),
            ];
            final items = <Widget>[
              for (var i = anchor; i < blocks.length - 1; i++) view(i, blocks[i]),
              // The reply being written continues the last reply, or starts
              // one under the last block.
              chat.streaming.listenVal((streamed) {
                // Running with nothing streamed yet — the request is out and
                // the model has not started, or a turn ended and the next is
                // on its way — is still a reply being written, and an empty
                // one draws as the spinner. Not while a call waits on the user.
                final loading = widget.showLoading;
                var s = streamed ?? (loading && chat.running.value && pending == null ? const StreamingReply() : null);
                // Without the spinner, a reply with nothing in it yet is not drawn.
                if (!loading && s != null && s.isEmpty) s = null;
                final last = blocks.lastOrNull;
                final lastView = last == null ? null : view(blocks.length - 1, last, lastIsReply ? s : null);
                if (s == null || lastIsReply) return lastView ?? UIs.placeholder;
                final stream = StreamingView(reply: s);
                if (lastView == null) return stream;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [lastView, const SizedBox(height: 20), stream],
                );
              }),
              if (pending != null) ApprovalCard(chatId: chat.id, pending: pending),
              if (chat.pendingInput.value case final input?) AskUserCard(key: ObjectKey(input), pending: input),
              if (!chat.running.value && error != null)
                _Notice(
                  text: error,
                  color: context.theme.colorScheme.error,
                  action: libL10n.retry,
                  onTap: () => _guard(Chats.retry(chat.id)),
                )
              else if (!chat.running.value && chat.interrupted.value)
                _Notice(
                  text: llmL10n.replyInterrupted,
                  action: llmL10n.resumeReply,
                  onTap: () => _guard(Chats.resume(chat.id)),
                ),
            ];
            return LayoutBuilder(
              builder: (context, cons) {
                final side = (cons.maxWidth * 0.04).clamp(13.0, 26.0);
                final pulls = widget.pullDown != null || widget.pullUp != null;
                Widget sliver(List<Widget> items, {Key? key, required double top, required double bottom}) =>
                    SliverPadding(
                      key: key,
                      padding: EdgeInsets.fromLTRB(side, top, side, bottom),
                      sliver: SliverList.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 20),
                        itemBuilder: (_, i) => Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: SizedBox(width: double.infinity, child: items[i]),
                          ),
                        ),
                      ),
                    );
                final list = CustomScrollView(
                  controller: _scroll,
                  physics: pulls ? PullActions.physics : null,
                  center: _center,
                  slivers: [
                    // Its bottom and the other's top are the space between two.
                    if (above.isNotEmpty) sliver(above, top: 17, bottom: 3),
                    sliver(items, key: _center, top: 17, bottom: 26),
                  ],
                );
                if (!pulls) return list;
                return PullActions(top: widget.pullDown, bottom: widget.pullUp, child: list);
              },
            );
          },
        );
      },
    );
  }
}

/// A failure is a toast, not an unhandled error.
void _guard(Future<void> f) => f.catchError((Object e) {
  Loggers.app.warning('Chat', e);
  Toast.show('$e');
});

/// A line under the conversation, with what can be done about it.
class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.action, required this.onTap, this.color});

  final String text;
  final String action;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: color ?? context.theme.hintColor))),
        Btn.text(text: action, onTap: onTap),
      ],
    );
  }
}
