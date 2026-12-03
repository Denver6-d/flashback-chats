// The Instagram flow end to end, with a fake picker and invented zips:
// pick → list of conversations → setup → analyse → card → sheets → share.
import 'dart:async';
import 'dart:io';

import 'package:flashback/features/analyzing/analyzing_screen.dart';
import 'package:flashback/features/errors/error_screen.dart';
import 'package:flashback/features/guide_instagram/instagram_guide_screen.dart';
import 'package:flashback/features/pick_conversation/pick_conversation_screen.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/setup/setup_screen.dart';
import 'package:flashback/platform/picker/source_picker.dart';
import 'package:flashback/theme/colors.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../packages/flashback_core/test/support/ig_zips.dart';
import '../../packages/flashback_core/test/support/zip_builder.dart';
import 'support/fakes.dart';
import 'support/instagram_files.dart';
import 'support/pump.dart';

late SyntheticFiles files;

Future<void> openGuide(
  WidgetTester tester,
  FakeServices fake, {
  String language = 'ar',
}) async {
  await pumpInApp(tester, null, language: language, services: fake.services);
  await tapKey(tester, 'home-instagram');
  await tester.pumpAndSettle();
  expect(find.byType(InstagramGuideScreen), findsOneWidget);
}

Future<void> finishWork(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(analyzingMinimum + const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

FakeServices fakeWith(
  List<List<PickedFile>> picks, {
  InProcessRunner Function()? runner,
}) {
  final fake = FakeServices(runnerFactory: runner);
  fake.picker.zipQueue.addAll(picks);
  return fake;
}

/// Opens the guide, picks, and waits for the list.
Future<FakeServices> openList(
  WidgetTester tester, {
  String language = 'ar',
  InProcessRunner Function()? runner,
}) async {
  final fake = fakeWith([twoParts(files)], runner: runner);
  await openGuide(tester, fake, language: language);
  await tapKey(tester, 'ig-pick');
  await tester.pumpAndSettle();
  expect(find.byType(PickConversationScreen), findsOneWidget);
  return fake;
}

/// The list's rows in order: the ids are the order of the export.
List<String> rowTexts(WidgetTester tester) => [
  for (final element
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                RegExp(r'^chat-\d+$')
                    .hasMatch((w.key! as ValueKey<String>).value),
          )
          .evaluate())
    textOf(tester, (element.widget.key! as ValueKey<String>).value),
];

Future<void> tapRow(WidgetTester tester, String name) async {
  final row = find.ancestor(
    of: find.text(name),
    matching: find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('chat-'),
    ),
  );
  await tester.tap(row.first);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => files = SyntheticFiles());
  tearDown(() => files.dispose());

  testWidgets('happy path in Arabic: two parts to the card and its sheets', (
    tester,
  ) async {
    final fake = await openList(tester);
    expect(fake.picker.zipCalls, 1);
    expect(fake.picker.pickCalls, 0);

    expect(find.text('اختر المحادثة'), findsOneWidget);
    expect(
      textOf(tester, 'pick-chat-sub'),
      'وجدنا 4 محادثات في ملفك، مرتبة من الأكثر رسائل.',
    );
    expect(rowTexts(tester), [
      'س سارة مثال متوسطة',
      'K Khalid Example قليلة',
      'ش شلة مثال مجموعة · غير مدعومة',
      'I Instagram User حساب محذوف',
    ]);

    await tapRow(tester, 'سارة مثال');
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.text('سارة مثال'), findsOneWidget);
    expect(find.text('Omar Example'), findsOneWidget);
    expect(fake.runner.selectCalls, 1);
    expect(
      fake.picker.discarded,
      isEmpty,
      reason: 'another conversation may still be chosen',
    );

    await tapKey(tester, 'setup-she-0');
    await tapKey(tester, 'setup-he-1');
    await tapKey(tester, 'period-wholeChat');
    await tester.enterText(find.byKey(const ValueKey('setup-word')), 'صباح');
    await tapKey(tester, 'setup-go');
    await tester.pump();
    expect(find.byType(AnalyzingScreen), findsOneWidget);
    await finishWork(tester);

    expect(find.byType(ResultScreen), findsOneWidget);
    expect(textOf(tester, 'card-total'), '240');
    expect(textOf(tester, 'card-media'), '12', reason: 'reels');
    expect(find.text('ريلز أرسلتموها لبعض'), findsOneWidget);
    expect(find.text('إنستغرام'), findsOneWidget);
    expect(textOf(tester, 'value-word'), '228 مرة');

    await tapKey(tester, 'tile-media');
    await tester.pumpAndSettle();
    expect(textOf(tester, 'sheet-title'), 'الريلز');
    expect(textOf(tester, 'sheet-value-0'), '12');
    expect(textOf(tester, 'sheet-value-1'), '0');
    await tapKey(tester, 'sheet-close');
    await tester.pumpAndSettle();
    await tapKey(tester, 'tile-fastest');
    await tester.pumpAndSettle();
    expect(textOf(tester, 'sheet-title'), 'من يرد أسرع');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the same in English, and the labels of the list', (
    tester,
  ) async {
    await openList(tester, language: 'en');
    expect(find.text('Pick the conversation'), findsOneWidget);
    expect(
      textOf(tester, 'pick-chat-sub'),
      'We found 4 conversations in your file, from most messages to fewest.',
    );
    expect(rowTexts(tester), [
      'س سارة مثال Medium',
      'K Khalid Example Few',
      'ش شلة مثال Group · not supported',
      'I Instagram User Deleted account',
    ]);
    await tapRow(tester, 'Khalid Example');
    expect(find.text('Before we start'), findsOneWidget);
  });

  testWidgets('back to the list, another conversation, then leave', (
    tester,
  ) async {
    final fake = await openList(tester);
    await tapRow(tester, 'سارة مثال');
    expect(find.byType(SetupScreen), findsOneWidget);
    await tester.pageBackOrPop();
    expect(find.byType(PickConversationScreen), findsOneWidget);
    expect(fake.runner.cancelled, isFalse, reason: 'the export stays open');

    await tapRow(tester, 'Instagram User');
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.text('Instagram User'), findsOneWidget);
    expect(fake.runners, hasLength(1));
    expect(fake.runner.selectCalls, 2);

    await tester.pageBackOrPop();
    expect(fake.picker.discarded, isEmpty);
    await tester.pageBackOrPop();
    expect(find.byType(InstagramGuideScreen), findsOneWidget);
    expect(fake.runner.cancelled, isTrue, reason: 'the chat is freed');
    expect(fake.picker.discarded, hasLength(2), reason: 'both copies');
    expect(files.bytesOnDisk, 0);
  });

  testWidgets('a group opens its error, and the list is there again', (
    tester,
  ) async {
    final fake = await openList(tester);
    await tapRow(tester, 'شلة مثال');
    expect(find.byKey(const ValueKey('error-group')), findsOneWidget);
    expect(fake.runner.selectCalls, 0, reason: 'nothing is parsed');
    await tapKey(tester, 'error-primary');
    await tester.pumpAndSettle();
    expect(find.byType(PickConversationScreen), findsOneWidget);
    await tapRow(tester, 'Khalid Example');
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testWidgets('one part of two: the incomplete chat asks for all parts', (
    tester,
  ) async {
    final parts = twoParts(files);
    final fake = fakeWith([
      [parts[0]],
      parts,
    ]);
    await openGuide(tester, fake);
    await tapKey(tester, 'ig-pick');
    await tester.pumpAndSettle();
    expect(rowTexts(tester).first, 'س سارة مثال جزء ناقص');
    // Keep the first part for the second pick, as the phone would.
    final copy = File(parts[0].path).readAsBytesSync();

    await tapRow(tester, 'سارة مثال');
    expect(find.byKey(const ValueKey('error-missingPart')), findsOneWidget);
    File(parts[0].path).writeAsBytesSync(copy);
    await tapKey(tester, 'error-primary');
    await tester.pumpAndSettle();
    expect(fake.picker.zipCalls, 2);
    expect(find.byType(PickConversationScreen), findsOneWidget);
    expect(fake.runners, hasLength(2));
    expect(fake.runners.first.cancelled, isTrue);
  });

  group('search', () {
    testWidgets('by part of a name, without caring about letter shapes', (
      tester,
    ) async {
      await openList(tester);
      Future<List<String>> search(String text) async {
        await tester.enterText(
          find.byKey(const ValueKey('pick-chat-search')),
          text,
        );
        await tester.pump();
        return [for (final r in rowTexts(tester)) r.split(' ').first];
      }

      expect(await search('khal'), ['K']);
      expect(await search('سارة'), ['س']);
      expect(await search('ساره'), ['س'], reason: 'ة and ه');
      expect(await search('مثال'), ['س', 'ش']);
      expect(await search('لا أحد'), isEmpty);
      expect(find.text('لا توجد محادثة بهذا الاسم.'), findsOneWidget);
      expect(await search(''), hasLength(4));
    });

    testWidgets('a conversation keeps its colour', (tester) async {
      await openList(tester);
      Color bar(int id) =>
          ((tester
                              .widget<FractionallySizedBox>(
                                find.byKey(ValueKey('chat-bar-$id')),
                              )
                              .child!
                          as DecoratedBox)
                      .decoration
                  as BoxDecoration)
              .color!;
      final khalid = find.ancestor(
        of: find.text('Khalid Example'),
        matching: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              RegExp(r'^chat-\d+$')
                  .hasMatch((w.key! as ValueKey<String>).value),
        ),
      );
      final key = (tester.widget(khalid.first).key! as ValueKey<String>).value;
      final id = int.parse(key.split('-').last);
      expect(bar(id), FbColors.lime, reason: 'the second one');
      await tester.enterText(
        find.byKey(const ValueKey('pick-chat-search')),
        'khalid',
      );
      await tester.pump();
      expect(bar(id), FbColors.lime);
    });
  });

  testWidgets('progress: copying, opening, then opening a conversation', (
    tester,
  ) async {
    final opening = Completer<void>(), selecting = Completer<void>();
    final fake = fakeWith(
      [twoParts(files)],
      runner: () =>
          InProcessRunner(holdInspect: opening, holdSelect: selecting),
    );
    final copying = fake.picker.holdZips = Completer<void>();
    await openGuide(tester, fake);
    await tapKey(tester, 'ig-pick');
    await tester.pump();
    expect(find.byKey(const ValueKey('ig-preparing')), findsOneWidget);
    expect(find.byKey(const ValueKey('ig-pick')), findsNothing);
    copying.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('ig-preparing')), findsOneWidget);
    opening.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PickConversationScreen), findsOneWidget);

    await tester.tap(find.text('سارة مثال'));
    await tester.pump();
    expect(textOf(tester, 'chat-opening'), '0%');
    // A second tap does nothing while one is being opened.
    await tester.tap(find.text('Khalid Example'));
    await tester.pump();
    expect(fake.runner.selectCalls, 1);
    selecting.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testWidgets('leaving the guide while the export is opened stops it', (
    tester,
  ) async {
    final opening = Completer<void>();
    final fake = fakeWith([
      twoParts(files),
    ], runner: () => InProcessRunner(holdInspect: opening));
    await openGuide(tester, fake);
    await tapKey(tester, 'ig-pick');
    await tester.pump();
    await tester.pageBackOrPop();
    expect(find.byType(InstagramGuideScreen), findsNothing);
    expect(fake.runner.cancelled, isTrue);
    expect(fake.picker.discarded, hasLength(2));
    expect(files.bytesOnDisk, 0);
  });

  testWidgets('leaving the guide while the files are copied deletes them', (
    tester,
  ) async {
    final fake = fakeWith([twoParts(files)]);
    final copying = fake.picker.holdZips = Completer<void>();
    await openGuide(tester, fake);
    await tapKey(tester, 'ig-pick');
    await tester.pump();
    await tester.pageBackOrPop();
    copying.complete();
    await tester.pumpAndSettle();
    expect(fake.runners, isEmpty);
    expect(files.bytesOnDisk, 0);
  });

  testWidgets('cancel while analysing goes back to the guide', (tester) async {
    final analysing = Completer<void>();
    final fake = await openList(
      tester,
      runner: () => InProcessRunner(holdAnalyze: analysing),
    );
    await tapRow(tester, 'سارة مثال');
    await tapKey(tester, 'setup-she-0');
    await tapKey(tester, 'setup-he-1');
    await tapKey(tester, 'setup-go');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tapKey(tester, 'analyzing-cancel');
    await tester.pumpAndSettle();
    expect(find.byType(InstagramGuideScreen), findsOneWidget);
    expect(find.byType(PickConversationScreen), findsNothing);
    expect(fake.runner.cancelled, isTrue);
    expect(files.bytesOnDisk, 0);
  });

  group('files that cannot be used', () {
    Future<FakeServices> pick(WidgetTester tester, PickedFile file) async {
      final fake = fakeWith([
        [file],
      ]);
      await openGuide(tester, fake);
      await tapKey(tester, 'ig-pick');
      await tester.pumpAndSettle();
      expect(files.bytesOnDisk, 0, reason: 'the copy is deleted at once');
      expect(fake.runner.cancelled, isTrue);
      return fake;
    }

    PickedFile zip(List<TestZipEntry> entries) =>
        files.writeBytes('x.zip', buildZip(entries).bytes);

    testWidgets('HTML export: its own screen, back to this guide', (
      tester,
    ) async {
      await pick(
        tester,
        zip([TestZipEntry.text('$inbox/a_1/message_1.html', '<html></html>')]),
      );
      expect(find.byKey(const ValueKey('error-htmlExport')), findsOneWidget);
      await tapKey(tester, 'error-primary');
      await tester.pumpAndSettle();
      expect(find.byType(InstagramGuideScreen), findsOneWidget);
      expect(find.byType(ErrorScreen), findsNothing);
    });

    testWidgets('a part without conversations: pick all the parts', (
      tester,
    ) async {
      final fake = await pick(tester, zip(igNoise(mediaBytes: 100)));
      expect(find.byKey(const ValueKey('error-missingPart')), findsOneWidget);
      fake.picker.zipQueue.add(twoParts(files));
      await tapKey(tester, 'error-primary');
      await tester.pumpAndSettle();
      expect(find.byType(PickConversationScreen), findsOneWidget);
    });

    testWidgets('something else: not a chat', (tester) async {
      await pick(tester, zip([TestZipEntry.text('a.txt', 'hello')]));
      expect(find.byKey(const ValueKey('error-notAChat')), findsOneWidget);
    });

    testWidgets('not a zip at all', (tester) async {
      await pick(tester, files.write('x.zip', 'hello'));
      expect(find.byKey(const ValueKey('error-notAChat')), findsOneWidget);
    });

    testWidgets('a conversation with one writer', (tester) async {
      final fake = fakeWith([
        [
          zip([
            TestZipEntry(
              '$inbox/a_1/message_1.json',
              igThreadFile(
                ['Sara Example', 'Omar Example'],
                [igMessage('Sara Example', 1000, content: 'hi')],
              ),
            ),
          ]),
        ],
      ]);
      await openGuide(tester, fake);
      await tapKey(tester, 'ig-pick');
      await tester.pumpAndSettle();
      expect(textOf(tester, 'pick-chat-sub'), 'وجدنا محادثة واحدة في ملفك.');
      await tapRow(tester, 'Sara Example');
      expect(find.byKey(const ValueKey('error-oneSided')), findsOneWidget);
      await tapKey(tester, 'error-primary');
      await tester.pumpAndSettle();
      expect(find.byType(PickConversationScreen), findsOneWidget);
    });

    testWidgets('the picker fails', (tester) async {
      final fake = fakeWith([]);
      fake.picker.failWith = const PickerException('x');
      await openGuide(tester, fake);
      await tapKey(tester, 'ig-pick');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('error-unexpected')), findsOneWidget);
    });
  });

  testWidgets('closing the picker without a file stays on the guide', (
    tester,
  ) async {
    final fake = fakeWith([]);
    await openGuide(tester, fake);
    await tapKey(tester, 'ig-pick');
    await tester.pumpAndSettle();
    expect(find.byType(InstagramGuideScreen), findsOneWidget);
    expect(fake.runners, isEmpty);
    expect(find.byKey(const ValueKey('ig-pick')), findsOneWidget);
  });

  testWidgets('the counts in words, and a long list on a small phone', (
    tester,
  ) async {
    Future<void> list(int n, String expected, {String language = 'ar'}) async {
      await pumpInApp(
        tester,
        PickConversationScreen(
          conversations: [
            for (var i = 0; i < n; i++)
              IgConversation(
                id: i,
                name: 'اسم طويل جدًا لمحادثة رقم $i مع شخص ما',
                isGroup: i % 5 == 4,
                isDeletedAccount: false,
                isIncomplete: false,
                bytes: 3000000 ~/ (i + 1),
              ),
          ],
          onSelect: (_, _, _) async {},
        ),
        language: language,
        size: const Size(320, 568),
      );
      expect(textOf(tester, 'pick-chat-sub'), expected);
      expect(tester.takeException(), isNull);
    }

    const end = 'في ملفك، مرتبة من الأكثر رسائل.';
    await list(1, 'وجدنا محادثة واحدة في ملفك.');
    await list(2, 'وجدنا محادثتين في ملفك، مرتبتين من الأكثر رسائل.');
    await list(3, 'وجدنا 3 محادثات $end');
    await list(11, 'وجدنا 11 محادثة $end');
    await list(24, 'وجدنا 24 محادثة $end');
    await list(100, 'وجدنا 100 محادثة $end');
    await list(103, 'وجدنا 103 محادثات $end');
    await list(1, 'We found 1 conversation in your file.', language: 'en');
    await list(
      62,
      'We found 62 conversations in your file, from most messages to fewest.',
      language: 'en',
    );
  });

  test('sizes in words', () {
    expect(ConversationSize.of(0), ConversationSize.few);
    expect(ConversationSize.of(59999), ConversationSize.few);
    expect(ConversationSize.of(60000), ConversationSize.medium);
    expect(ConversationSize.of(300000), ConversationSize.many);
    expect(ConversationSize.of(1500000), ConversationSize.veryMany);
  });
}

extension on WidgetTester {
  /// Leaves the top screen, as the back gesture does.
  Future<void> pageBackOrPop() async {
    final navigator = state<NavigatorState>(find.byType(Navigator).first);
    navigator.pop();
    await pumpAndSettle();
  }
}
