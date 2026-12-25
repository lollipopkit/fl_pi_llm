import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/generated/l10n/lib_l10n.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:fl_pi_llm_ui/src/core/composer_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library.dart';

/// An OpenAI-compatible endpoint: a message saying "look" is answered with a
/// tool call first.
Future<HttpServer> _endpoint() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((req) async {
    final res = req.response;
    if (req.method == 'GET') {
      res
        ..headers.contentType = ContentType.json
        ..write('{"data":[{"id":"echo"}]}');
      return res.close();
    }
    final body = jsonDecode(await utf8.decodeStream(req)) as Map<String, Object?>;
    final last = (body['messages'] as List).cast<Map<String, Object?>>().last;
    final call = last['role'] == 'user' && jsonEncode(last['content']).contains('look');
    res
      ..headers.contentType = ContentType('text', 'event-stream')
      ..write('data: ${jsonEncode({
        'id': 'c',
        'object': 'chat.completion.chunk',
        'created': 1,
        'model': 'echo',
        'choices': [
          {
            'index': 0,
            'delta': call
                ? {
                    'content': 'Looking.',
                    'tool_calls': [
                      {
                        'index': 0,
                        'id': 'call_1',
                        'type': 'function',
                        'function': {'name': 'nothing', 'arguments': '{}'},
                      },
                    ],
                  }
                : {'content': 'Hello.'},
            'finish_reason': call ? 'tool_calls' : 'stop',
          },
        ],
      })}\n\ndata: [DONE]\n\n');
    await res.close();
  });
  return server;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  final dir = Directory.systemTemp.createTempSync('chat_view_test');
  late HttpServer server;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    SqliteDb.openInMemory();
    for (final store in LlmStores.all) {
      await store.init();
    }
    server = await _endpoint();
    await Llm.init(
      directory: dir.path,
      key: Uint8List(32),
      credentials: MemoryCredentials({}),
      externalLibrary: llmLibrary(),
      environment: () => {
        'OPENAI_BASE_URL': 'http://127.0.0.1:${server.port}/v1',
        'OPENAI_API_KEY': 'sk-test',
        'OPENAI_MODEL': 'echo',
      },
    );
    LlmUi.genTitle = () => false;
    await Llm.runtime();
  });

  tearDown(() {
    ComposerDraft.clearAll();
    Composer.draft.value = null;
    Composer.draftScope = null;
  });

  tearDownAll(() async {
    await Chats.closeAll();
    await Llm.dispose();
    await server.close(force: true);
    await SqliteDb.close();
    dir.deleteSync(recursive: true);
  });

  Future<void> show(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...LibLocalizations.localizationsDelegates,
          ...LlmLocalizations.localizationsDelegates,
        ],
        home: Scaffold(body: child),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  String written(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;

  testWidgets('what is written to a chat stays with it', (tester) async {
    final a = Chats.create(), b = Chats.create();
    Future<void> composer(String? id) => show(tester, Composer(key: ValueKey(id), chatId: id, onChatCreated: (_) {}));
    await composer(a);
    await tester.enterText(find.byType(TextField), 'half a question');
    await composer(b);
    expect(written(tester), '');
    await composer(null);
    expect(written(tester), '');
    await composer(a);
    expect(written(tester), 'half a question');
    // Clearing a draft evicts its static entry instead of retaining empty drafts.
    await tester.enterText(find.byType(TextField), '');
    expect(ComposerDraft.storedCount, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('trashing a chat drops its draft', (tester) async {
    final id = Chats.create();
    await show(tester, Composer(key: ValueKey(id), chatId: id, onChatCreated: (_) {}));
    await tester.enterText(find.byType(TextField), 'unsent');
    expect(ComposerDraft.storedCount, 1);
    await tester.runAsync(() => Chats.trash(id));
    await tester.pump();
    expect(ComposerDraft.storedCount, 0);
    expect(written(tester), '');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('what is asked about joins what was not sent', (tester) async {
    Future<void> composer() => show(
      tester,
      Composer(chatId: null, scope: 'terminal', onChatCreated: (_) {}),
    );
    await composer();
    await tester.enterText(find.byType(TextField), 'why is this?');
    await tester.pumpWidget(const SizedBox());
    Composer.draftScope = 'terminal';
    Composer.draft.value = '```\nerror 5\n```\n\n';
    await composer();
    final ctrl = tester.widget<TextField>(find.byType(TextField)).controller!;
    expect(ctrl.text, '```\nerror 5\n```\n\nwhy is this?');
    expect(ctrl.selection.isValid, isTrue);
    expect(ctrl.selection.baseOffset, greaterThanOrEqualTo(0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a file that cannot be sent makes no chat, and stays', (tester) async {
    final file = File('${dir.path}/bad.bin')..writeAsBytesSync([0xff, 0xfe, 0xfd, 0x00, 0xc3]);
    final chats = LlmStores.chat.all().length;
    var made = 0;
    await show(tester, Composer(chatId: null, onChatCreated: (_) => made++));
    await tester.enterText(find.byType(TextField), 'what is this');
    tester.widget<AttachButton>(find.byType(AttachButton)).onPicked([file.path]);
    await tester.pump();
    await tester.runAsync(() async {
      tester.widget<ComposerBox>(find.byType(ComposerBox)).onSubmit();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(made, 0);
    expect(LlmStores.chat.all(), hasLength(chats));
    expect(find.text('bad.bin'), findsOneWidget);
    expect(written(tester), 'what is this');
    // The toast.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  group('earlier messages come in above what is on screen', () {
    /// How far [at] moved while the page before the last came, the thread
    /// scrolled near the top of that. With [look], the page before ends with
    /// a reply that called a tool.
    Future<double> moved(WidgetTester tester, {required String at, bool look = false}) async {
      late OpenChat chat;
      await tester.runAsync(() async {
        final id = Chats.create();
        LlmStores.chat.put(LlmStores.chat.fetch(id)!.copyWith(model: const LlmModelRef(SystemProvider.id, 'echo')));
        for (var i = 0; i < 20; i++) {
          await Chats.send(id, 'early $i');
        }
        if (look) await Chats.send(id, 'look');
        for (var i = 0; i < OpenChat.pageSize ~/ 2; i++) {
          await Chats.send(id, 'late $i');
        }
        await Chats.closeAll();
        chat = await Chats.open(id);
      });
      expect(chat.entries.value, hasLength(OpenChat.pageSize));
      expect(chat.hasEarlier.value, isTrue);

      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await show(tester, LlmConversation(chatId: chat.id));
      await settle();
      expect(chat.entries.value, hasLength(OpenChat.pageSize), reason: 'at the end, nothing is read');
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      for (final to in [120.0, 80.0, 40.0]) {
        scroll.jumpTo(to);
      }
      await tester.pump();
      final text = find.text(at, findRichText: true);
      final top = tester.getTopLeft(text.first).dy;
      await settle();
      expect(chat.entries.value.length, greaterThan(OpenChat.pageSize));
      expect(text, findsWidgets);
      final by = tester.getTopLeft(text.first).dy - top;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      return by;
    }

    testWidgets('short ones', (tester) async {
      expect(await moved(tester, at: 'late 1'), moreOrLessEquals(0, epsilon: 0.5));
    });

    testWidgets('and one that called a tool', (tester) async {
      expect(await moved(tester, at: 'late 1', look: true), moreOrLessEquals(0, epsilon: 0.5));
    });

    testWidgets('and without a scroll, when a page does not fill the view', (tester) async {
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late OpenChat chat;
      await tester.runAsync(() async {
        final id = Chats.create();
        LlmStores.chat.put(LlmStores.chat.fetch(id)!.copyWith(model: const LlmModelRef(SystemProvider.id, 'echo')));
        for (var i = 0; i < OpenChat.pageSize; i++) {
          await Chats.send(id, 'message $i');
        }
        await Chats.closeAll();
        chat = await Chats.open(id);
      });
      expect(chat.hasEarlier.value, isTrue);
      await show(tester, LlmConversation(chatId: chat.id));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(chat.hasEarlier.value, isFalse);
      expect(chat.entries.value, hasLength(OpenChat.pageSize * 2));
      // The end is where it ends, with no space left under it.
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      expect(scroll.maxScrollExtent, greaterThan(0));
      // As far as a lazy list knows its extent: within the padding at the end.
      expect(scroll.pixels, moreOrLessEquals(scroll.maxScrollExtent, epsilon: 26));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
