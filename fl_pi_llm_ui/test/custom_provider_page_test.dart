import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:fl_pi_llm_ui/src/core/credentials.dart';
import 'package:fl_pi_llm_ui/src/res/l10n.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:fl_pi_llm_ui/src/view/settings/custom_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The header field holding [text], in the page under test.
Finder _field(String text) => find.byWidgetPredicate(
  (Widget w) => w is TextField && w.controller?.text == text,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    await PrefStore.shared.clear();
    SqliteDb.openInMemory();
  });

  tearDown(() async {
    await SqliteDb.close();
  });

  // No native runtime: the URL is empty, so listing models returns at once
  // and Save (which would start it) is never tapped.
  testWidgets('a typed header survives folding, and the heading counts it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomProviderPage(
            args: LlmCustomProvider(
              id: 'custom_test',
              name: 'Test',
              api: LlmApi.openaiCompletions,
              baseUrl: '',
              headers: const {'X-Custom': 'secret'},
            ),
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final heading = find.text(llmL10n.providerHeaders);
    await tester.ensureVisible(heading);
    await tester.pump();
    // Folded, the heading row carries how many headers there are.
    expect(find.text('1'), findsOneWidget);

    await tester.tap(heading);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_field('X-Custom'), findsOneWidget);
    expect(_field('secret'), findsOneWidget);

    await tester.enterText(_field('X-Custom'), 'X-Edited');
    await tester.pump();

    // Folded away and back, what was typed is still there.
    await tester.tap(heading);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_field('X-Edited'), findsNothing);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(heading);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_field('X-Edited'), findsOneWidget);
    expect(_field('secret'), findsOneWidget);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('existing provider loads headers from its credential and removes rows cleanly', (tester) async {
    const provider = LlmCustomProvider(
      id: 'custom_existing',
      name: 'Existing',
      api: LlmApi.openaiCompletions,
      baseUrl: '',
    );
    LlmStores.llm.putCustomProvider(provider);
    await StoreCredentials.instance.write(
      provider.id,
      LlmCredential.apiKey('sk-1', headers: const {'X-First': 'v1', 'X-Second': 'v2'}),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomProviderPage(args: provider, onBack: () {}),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final heading = find.text(llmL10n.providerHeaders);
    await tester.ensureVisible(heading);
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(heading);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_field('X-First'), findsOneWidget);
    expect(_field('X-Second'), findsOneWidget);

    // Removing the first row leaves the second row intact.
    final removeFirst = find.byIcon(Icons.remove_circle_outline).first;
    await tester.ensureVisible(removeFirst);
    await tester.pump();
    await tester.tap(removeFirst);
    await tester.pump();
    await tester.pump();
    expect(_field('X-First'), findsNothing);
    expect(_field('X-Second'), findsOneWidget);
    expect(_field('v2'), findsOneWidget);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpWidget(const SizedBox());
  });
}
