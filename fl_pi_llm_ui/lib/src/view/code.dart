import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/languages/all.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:fl_pi_llm_ui/src/view/section_list.dart';
import 'package:fl_pi_llm_ui/src/config.dart';
import 'package:markdown/markdown.dart' as md;

final _textStyle = Mono.style(fontSize: 12.5, height: 1.6);

class CodeElementBuilder extends MarkdownElementBuilder {
  /// On copy callback.
  final void Function(String)? onCopy;

  /// Whether the view is for capture.
  final bool isForCapture;

  CodeElementBuilder({this.onCopy, this.isForCapture = false});

  /// Code inside a sentence: mono on a tinted ground.
  static TextStyle inlineStyle(BuildContext context) =>
      Mono.style(fontSize: 12.5).copyWith(backgroundColor: context.theme.colorScheme.surfaceContainerHigh);

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    final cls = element.attributes['class'];
    final language = cls != null && cls.startsWith('language-') ? cls.substring(9) : '';
    final textContent = element.textContent.trimRight();
    // Inline code is the style sheet's; a block has a language or lines.
    if (language.isEmpty && !textContent.contains('\n')) return null;
    return _CodeBlock(code: textContent, language: language, onCopy: isForCapture ? null : onCopy, theme: _theme);
  }

  Map<String, TextStyle> get _theme {
    return RNodes.dark.value ? _darkTheme : _lightTheme;
  }
}

/// A fenced block: its language and a copy button over the code.
class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code, required this.language, required this.onCopy, required this.theme});

  final String code;
  final String language;
  final void Function(String)? onCopy;
  final Map<String, TextStyle> theme;

  @override
  Widget build(BuildContext context) {
    final view = Text.rich(_highlighted(code.replaceAll('\t', '    '), language, theme));
    final body = LlmUi.softWrap.listenVal((wrap) {
      if (wrap) return view;
      return SingleChildScrollView(scrollDirection: Axis.horizontal, child: view);
    });
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 2, 2, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(language, style: Mono.style(fontSize: 11, color: UIs.textGrey.color)),
                ),
                if (onCopy case final copy?)
                  Btn.icon(icon: const Icon(Icons.content_copy, size: 17), text: libL10n.copy, onTap: () => copy(code))
                else
                  const SizedBox(height: 31),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(13, 0, 13, 13), child: body),
        ],
      ),
    );
  }
}

final _highlight = Highlight()..registerLanguages(builtinAllLanguages);

/// [code] as highlighted spans, in [Text.rich] rather than `HighlightView`'s
/// bare `RichText`, which a `SelectionArea` cannot select. A language the
/// highlighter does not know is shown plain.
TextSpan _highlighted(String code, String language, Map<String, TextStyle> theme) {
  final style = _textStyle.copyWith(color: theme['root']?.color);
  final lang = language.trim().toLowerCase();
  if (lang.isEmpty || _highlight.getLanguage(lang) == null) {
    return TextSpan(text: code, style: style);
  }
  try {
    final result = _highlight.highlight(code: code, language: lang);
    // `Highlight` runs in safe mode by default and captures internal errors in
    // `errorRaised` with a truncated token tree; fall back to plain text.
    if (result.errorRaised != null) {
      return TextSpan(text: code, style: style);
    }
    final renderer = _ThemeSpanRenderer(style, theme);
    result.render(renderer);
    return renderer.span ?? TextSpan(text: code, style: style);
  } catch (_) {
    return TextSpan(text: code, style: style);
  }
}

/// Renders `re_highlight` nodes into [TextSpan]s, resolving dotted highlight.js
/// 11 scopes (such as `title.function.invoke`) from most specific to base key.
final class _ThemeSpanRenderer implements HighlightRenderer {
  _ThemeSpanRenderer(this._base, this._theme);

  final TextStyle _base;
  final Map<String, TextStyle> _theme;
  final List<List<InlineSpan>> _stack = [<InlineSpan>[]];
  final List<TextStyle?> _styles = [null];

  TextSpan? get span {
    final children = _stack.first;
    if (children.isEmpty) return null;
    return TextSpan(style: _base, children: children);
  }

  TextStyle? _resolveScope(String? scope) {
    if (scope == null) return null;
    var candidate = scope;
    while (true) {
      final hit = _theme[candidate];
      if (hit != null) return hit;
      final dot = candidate.lastIndexOf('.');
      if (dot <= 0) return null;
      candidate = candidate.substring(0, dot);
    }
  }

  @override
  void addText(String text) {
    _stack.last.add(TextSpan(text: text));
  }

  @override
  void openNode(DataNode node) {
    _styles.add(_resolveScope(node.scope));
    _stack.add(<InlineSpan>[]);
  }

  @override
  void closeNode(DataNode node) {
    final children = _stack.removeLast();
    final style = _styles.removeLast();
    if (children.isEmpty) return;
    if (style == null) {
      _stack.last.addAll(children);
      return;
    }
    if (children.length == 1) {
      final only = children.first;
      if (only is TextSpan && only.style == null && only.children == null) {
        _stack.last.add(TextSpan(text: only.text, style: style));
        return;
      }
    }
    _stack.last.add(TextSpan(style: style, children: children));
  }
}

const _darkTheme = {
  'comment': TextStyle(color: Color(0xffd4d0ab)),
  'quote': TextStyle(color: Color(0xffd4d0ab)),
  'variable': TextStyle(color: Color(0xffffa07a)),
  'template-variable': TextStyle(color: Color(0xffffa07a)),
  'tag': TextStyle(color: Color(0xffffa07a)),
  'name': TextStyle(color: Color(0xffffa07a)),
  'selector-id': TextStyle(color: Color(0xffffa07a)),
  'selector-class': TextStyle(color: Color(0xffffa07a)),
  'regexp': TextStyle(color: Color(0xffffa07a)),
  'deletion': TextStyle(color: Color(0xffffa07a)),
  'number': TextStyle(color: Color(0xfff5ab35)),
  'built_in': TextStyle(color: Color(0xfff5ab35)),
  'builtin-name': TextStyle(color: Color(0xfff5ab35)),
  'literal': TextStyle(color: Color(0xfff5ab35)),
  'type': TextStyle(color: Color(0xfff5ab35)),
  'params': TextStyle(color: Color(0xfff5ab35)),
  'meta': TextStyle(color: Color(0xfff5ab35)),
  'link': TextStyle(color: Color(0xfff5ab35)),
  'attribute': TextStyle(color: Color(0xffffd700)),
  'string': TextStyle(color: Color(0xffabe338)),
  'symbol': TextStyle(color: Color(0xffabe338)),
  'bullet': TextStyle(color: Color(0xffabe338)),
  'addition': TextStyle(color: Color(0xffabe338)),
  'title': TextStyle(color: Color(0xff00e0e0)),
  'section': TextStyle(color: Color(0xff00e0e0)),
  'keyword': TextStyle(color: Color(0xffdcc6e0)),
  'selector-tag': TextStyle(color: Color(0xffdcc6e0)),
  'root': TextStyle(
    backgroundColor: Colors.transparent,
    color: Color.fromARGB(255, 184, 184, 181),
  ),
  'emphasis': TextStyle(fontStyle: FontStyle.italic),
  'strong': TextStyle(fontWeight: FontWeight.bold),
};

const _lightTheme = {
  'comment': TextStyle(color: Color(0xff696969)),
  'quote': TextStyle(color: Color(0xff696969)),
  'variable': TextStyle(color: Color(0xffd91e18)),
  'template-variable': TextStyle(color: Color(0xffd91e18)),
  'tag': TextStyle(color: Color(0xffd91e18)),
  'name': TextStyle(color: Color(0xffd91e18)),
  'selector-id': TextStyle(color: Color(0xffd91e18)),
  'selector-class': TextStyle(color: Color(0xffd91e18)),
  'regexp': TextStyle(color: Color(0xffd91e18)),
  'deletion': TextStyle(color: Color(0xffd91e18)),
  'number': TextStyle(color: Color(0xffaa5d00)),
  'built_in': TextStyle(color: Color(0xffaa5d00)),
  'builtin-name': TextStyle(color: Color(0xffaa5d00)),
  'literal': TextStyle(color: Color(0xffaa5d00)),
  'type': TextStyle(color: Color(0xffaa5d00)),
  'params': TextStyle(color: Color(0xffaa5d00)),
  'meta': TextStyle(color: Color(0xffaa5d00)),
  'link': TextStyle(color: Color(0xffaa5d00)),
  'attribute': TextStyle(color: Color(0xffaa5d00)),
  'string': TextStyle(color: Color(0xff008000)),
  'symbol': TextStyle(color: Color(0xff008000)),
  'bullet': TextStyle(color: Color(0xff008000)),
  'addition': TextStyle(color: Color(0xff008000)),
  'title': TextStyle(color: Color(0xff007faa)),
  'section': TextStyle(color: Color(0xff007faa)),
  'keyword': TextStyle(color: Color(0xff7928a1)),
  'selector-tag': TextStyle(color: Color(0xff7928a1)),
  'root': TextStyle(
    backgroundColor: Colors.transparent,
    color: Color(0xff545454),
  ),
  'emphasis': TextStyle(fontStyle: FontStyle.italic),
  'strong': TextStyle(fontWeight: FontWeight.bold),
};
