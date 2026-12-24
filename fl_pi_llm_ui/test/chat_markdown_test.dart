import 'package:fl_pi_llm_ui/src/view/message.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _reply = '''
Run it like this:

```sh
echo selectable
```

Then check the output.
''';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))));

  /// Whether the `RichText` drawing [text] takes part in a selection area.
  bool selectable(WidgetTester tester, String text) => tester
      .widget<RichText>(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains(text)))
      .selectionRegistrar != null;

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('a reply, its code included, can be selected on ${platform.name}', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        await pump(tester, const ChatMarkdown(_reply));
        expect(find.byType(SelectionArea), findsOneWidget);
        expect(selectable(tester, 'Run it like this'), isTrue);
        expect(selectable(tester, 'echo selectable'), isTrue);
        expect(selectable(tester, 'Then check the output'), isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('a capture is not selectable', (tester) async {
    await pump(tester, const ChatMarkdown(_reply, forCapture: true));
    expect(find.byType(SelectionArea), findsNothing);
  });

  /// Collects `(text, effectiveColor)` pairs for every leaf span in [richText].
  List<(String, Color?)> leafColors(RichText richText) {
    final leaves = <(String, Color?)>[];
    void walk(InlineSpan span, Color? inherited) {
      if (span is! TextSpan) return;
      final color = span.style?.color ?? inherited;
      if (span.text case final text? when text.isNotEmpty) {
        leaves.add((text, color));
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        walk(child, color);
      }
    }
    walk(richText.text, null);
    return leaves;
  }

  testWidgets('a language the highlighter does not know is shown plain', (tester) async {
    await pump(tester, const ChatMarkdown('```no-such-language\nplain text\n```'));
    expect(tester.takeException(), isNull);
    final richText = tester.widget<RichText>(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('plain text')),
    );
    final colors = leafColors(richText).map((e) => e.$2).toSet();
    expect(colors.length, 1);
  });

  testWidgets('known languages, aliases, and dotted scopes render themed spans', (tester) async {
    await pump(
      tester,
      const ChatMarkdown(
        '```dart\nfinal x = 42;\n```\n\n'
        '```js\nfunction greet() { return "hi"; }\n```\n\n'
        '```py\ndef f():\n  return 1\n```\n\n'
        '```sh\n\n```',
      ),
    );
    expect(tester.takeException(), isNull);

    final dartText = tester.widget<RichText>(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('final x = 42;')),
    );
    final dartLeaves = leafColors(dartText);
    final keywordColor = dartLeaves.firstWhere((e) => e.$1.trim() == 'final').$2;
    final numberColor = dartLeaves.firstWhere((e) => e.$1.trim() == '42').$2;
    expect(keywordColor, isNotNull);
    expect(numberColor, isNotNull);
    expect(keywordColor, isNot(equals(numberColor)));

    // JS function name emits `title.function` in highlight.js 11 and must fall
    // back to the `title` color rather than the plain root color.
    final jsText = tester.widget<RichText>(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('function greet')),
    );
    final jsLeaves = leafColors(jsText);
    final fnColor = jsLeaves.firstWhere((e) => e.$1.trim() == 'greet').$2;
    final kwColor = jsLeaves.firstWhere((e) => e.$1.trim() == 'function').$2;
    expect(fnColor, isNotNull);
    expect(fnColor, isNot(equals(kwColor)));

    // Language alias `py` resolves to Python highlighting.
    final pyText = tester.widget<RichText>(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('def f()')),
    );
    expect(leafColors(pyText).map((e) => e.$2).toSet().length, greaterThan(1));
  });
}
