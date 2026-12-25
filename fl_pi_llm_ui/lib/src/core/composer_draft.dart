import 'package:flutter/widgets.dart';

/// Immutable snapshot of unsent text and attachment paths for one chat.
final class ComposerDraftData {
  const ComposerDraftData({
    this.value = TextEditingValue.empty,
    this.files = const [],
  });

  final TextEditingValue value;

  /// Attachment file paths.
  final List<String> files;

  bool get isEmpty => value.text.isEmpty && files.isEmpty;
}

/// What is written to a chat and not sent, by chat: it outlives the composer,
/// which goes when another chat is shown, or when a first message makes its
/// chat. In memory alone; stores plain immutable values only while non-empty.
abstract final class ComposerDraft {
  static final _drafts = <String, ComposerDraftData>{};
  static final _listeners = <String, Set<VoidCallback>>{};

  /// Map key for [chatId], or for the unsent new chat in [scope].
  static String keyOf(String? chatId, {String? scope}) => chatId ?? 'new:${scope ?? ''}';

  /// Current stored draft for [chatId] (or the unsent new chat in [scope]).
  static ComposerDraftData read(String? chatId, {String? scope}) =>
      _drafts[keyOf(chatId, scope: scope)] ?? const ComposerDraftData();

  /// Stores [data] under [key], removing the entry automatically when empty.
  static void writeByKey(String key, ComposerDraftData data) {
    if (data.isEmpty) {
      _drafts.remove(key);
    } else {
      _drafts[key] = ComposerDraftData(
        value: data.value,
        files: List.unmodifiable(data.files),
      );
    }
  }

  /// Appends [paths] to [key]'s stored draft and notifies any mounted composer
  /// bound to [key].
  static void addFilesByKey(String key, List<String> paths) {
    if (paths.isEmpty) return;
    final cur = _drafts[key] ?? const ComposerDraftData();
    _drafts[key] = ComposerDraftData(
      value: cur.value,
      files: List.unmodifiable([...cur.files, ...paths]),
    );
    _notify(key);
  }

  /// Restores [rawText] and [files] for [chatId] if its stored draft is empty,
  /// notifying any mounted composer bound to [chatId].
  static void restoreIfEmpty(String chatId, String rawText, List<String> files) {
    if (rawText.isEmpty && files.isEmpty) return;
    if (_drafts.containsKey(chatId)) return;
    _drafts[chatId] = ComposerDraftData(
      value: TextEditingValue(
        text: rawText,
        selection: TextSelection.collapsed(offset: rawText.length),
      ),
      files: List.unmodifiable(files),
    );
    _notify(chatId);
  }

  static void addListener(String key, VoidCallback listener) {
    (_listeners[key] ??= <VoidCallback>{}).add(listener);
  }

  static void removeListener(String key, VoidCallback listener) {
    final set = _listeners[key];
    if (set == null) return;
    set.remove(listener);
    if (set.isEmpty) _listeners.remove(key);
  }

  static void _notify(String key) {
    final set = _listeners[key];
    if (set == null) return;
    for (final fn in [...set]) {
      fn();
    }
  }

  /// Chat [chatId] is gone.
  static void drop(String chatId) {
    if (_drafts.remove(chatId) != null) _notify(chatId);
  }

  @visibleForTesting
  static int get storedCount => _drafts.length;

  @visibleForTesting
  static void clearAll() {
    _drafts.clear();
    _listeners.clear();
  }
}
