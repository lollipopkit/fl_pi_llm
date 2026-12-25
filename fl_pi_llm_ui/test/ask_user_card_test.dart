import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/src/core/user_input.dart';
import 'package:fl_pi_llm_ui/src/view/ask_user_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final request = UserInputRequest.parse({
    'title': 'Set up',
    'questions': [
      {
        'id': 'db',
        'question': 'Which database?',
        'header': 'Database',
        'options': [
          {'label': 'PostgreSQL', 'description': 'Relational.'},
          {'label': 'SQLite'},
        ],
      },
      {
        'id': 'feat',
        'question': 'Which features?',
        'multi_select': true,
        'options': ['Backup', 'Alerts'],
      },
    ],
    'fields': [
      {'id': 'pw', 'label': 'Password', 'type': 'secret', 'required': true},
    ],
  });

  Future<PendingInput> pump(WidgetTester tester) async {
    final pending = PendingInput('chat', request);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AskUserCard(pending: pending)))));
    return pending;
  }

  testWidgets('each question must be answered, and a secret leaves as a handle', (tester) async {
    final pending = await pump(tester);
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    expect(pending.done, isFalse, reason: 'nothing chosen yet');

    await tester.tap(find.text('SQLite'));
    await tester.tap(find.text('Backup'));
    await tester.tap(find.text('Alerts'));
    // An answer of the user's own, beside the options chosen.
    await tester.tap(find.text('Other').last);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'Tracing');
    await tester.enterText(find.byType(TextField).last, 'hunter2');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();

    final answer = await pending.answer as UserInputSubmitted;
    expect(answer.answers['db'], 'SQLite');
    expect(answer.answers['feat'], ['Backup', 'Alerts', {'other': 'Tracing'}]);
    final pw = answer.values['pw'] as Map;
    expect(pw['secret'], startsWith('sec_'));
    expect(LlmSecrets.take('chat', pw), 'hunter2');
  });

  testWidgets('what is filled in stays when it is scrolled away and back', (tester) async {
    final pending = PendingInput('chat', request);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            controller: scroll,
            itemCount: 30,
            itemBuilder: (_, i) => i == 0 ? AskUserCard(pending: pending) : const SizedBox(height: 300),
          ),
        ),
      ),
    );
    await tester.tap(find.text('SQLite'));
    await tester.tap(find.text('Other').last);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'Tracing');
    await tester.enterText(find.byType(TextField).last, 'hunter2');
    // A focused field keeps its item: the reader has put the keyboard away.
    FocusManager.instance.primaryFocus?.unfocus();
    // So does the ink of a tap, until it has faded.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    scroll.jumpTo(6000);
    await tester.pump();
    expect(find.byType(AskUserCard, skipOffstage: false), findsNothing);
    scroll.jumpTo(0);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context?.widget, isNot(isA<EditableText>()), reason: 'nobody asked for the keyboard');

    await tester.tap(find.text(libL10n.ok));
    expect(pending.done, isTrue);
    final answer = await pending.answer as UserInputSubmitted;
    expect(answer.answers['db'], 'SQLite');
    expect(answer.answers['feat'], [{'other': 'Tracing'}]);
    expect(LlmSecrets.take('chat', answer.values['pw'] as Map), 'hunter2');
  });

  testWidgets('a single choice: its own answer replaces the option', (tester) async {
    final pending = await pump(tester);
    await tester.tap(find.text('PostgreSQL'));
    await tester.tap(find.text('Other').first);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'MySQL');
    await tester.tap(find.text('Backup'));
    await tester.enterText(find.byType(TextField).last, 'pw');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    final answer = await pending.answer as UserInputSubmitted;
    expect(answer.answers['db'], {'other': 'MySQL'});
  });

  testWidgets('cancel clears secret text immediately', (tester) async {
    final pending = await pump(tester);
    await tester.enterText(find.byType(TextField).last, 'topsecret');
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, 'topsecret');
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, '');
    expect(await pending.answer, isA<UserInputCancelled>());
  });

  testWidgets('submit clears secret controller text immediately', (tester) async {
    final pending = await pump(tester);
    await tester.tap(find.text('PostgreSQL'));
    await tester.tap(find.text('Backup'));
    await tester.enterText(find.byType(TextField).last, 'hunter2');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, '');
    final answer = await pending.answer as UserInputSubmitted;
    expect(LlmSecrets.take('chat', answer.values['pw'] as Map), 'hunter2');
  });

  testWidgets('off-screen cancellation disposes controllers cleanly', (tester) async {
    final pending = PendingInput('chat', request);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            controller: scroll,
            itemCount: 30,
            itemBuilder: (_, i) => i == 0 ? AskUserCard(pending: pending) : const SizedBox(height: 300),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).last, 'hunter2');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 2));

    scroll.jumpTo(6000);
    await tester.pump();
    expect(find.byType(AskUserCard, skipOffstage: false), findsNothing);

    pending.complete(const UserInputCancelled());
    await tester.pump();
    expect(await pending.answer, isA<UserInputCancelled>());
  });

  testWidgets('fields-only form does not re-autofocus after scrolling away and back', (tester) async {
    final fieldsOnly = UserInputRequest.parse({
      'title': 'Credentials',
      'fields': [
        {'id': 'user', 'label': 'User', 'type': 'text', 'required': true},
      ],
    });
    final pending = PendingInput('chat', fieldsOnly);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            controller: scroll,
            itemCount: 30,
            itemBuilder: (_, i) => i == 0 ? AskUserCard(pending: pending) : const SizedBox(height: 300),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.state<EditableTextState>(find.byType(EditableText)).widget.focusNode.hasFocus, isTrue);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 2));
    scroll.jumpTo(6000);
    await tester.pump();
    expect(find.byType(AskUserCard, skipOffstage: false), findsNothing);

    scroll.jumpTo(0);
    await tester.pump();
    expect(tester.state<EditableTextState>(find.byType(EditableText)).widget.focusNode.hasFocus, isFalse);
    pending.complete(const UserInputCancelled());
  });
}
