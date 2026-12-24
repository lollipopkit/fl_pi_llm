import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/widgets.dart';

/// What is written to a chat and not sent, by chat: it outlives the composer,
/// which goes when another chat is shown, or when a first message makes its
/// chat. In memory alone.
final class ComposerDraft {
  ComposerDraft._();

  final text = TextEditingController();

  /// Paths.
  final files = <String>[].vn;

  bool get isEmpty => text.text.isEmpty && files.value.isEmpty;

  void clear() {
    text.clear();
    files.value = [];
  }

  static final _drafts = <String, ComposerDraft>{};

  /// The one of [chatId]; without one, of the chat not made yet in [scope].
  static ComposerDraft of(String? chatId, {String? scope}) =>
      _drafts.putIfAbsent(chatId ?? 'new:${scope ?? ''}', ComposerDraft._);

  /// Chat [chatId] is gone.
  static void drop(String chatId) => _drafts.remove(chatId);
}
