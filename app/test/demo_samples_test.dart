// The two sample chats that ship with the app (assets/demo): they are what
// tool/gen_demo.dart writes, they are real exports in shape, and the real
// parser and stats engine find fixed numbers in them. Nothing in the app
// knows these numbers: they are pinned here only.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZipDecoder;
import 'package:flashback/features/demo/demo_chat.dart';
import 'package:flashback/platform/picker/source_picker.dart';
import 'package:flashback/platform/runner/isolate_runner.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

import '../../tool/gen_demo.dart' as gen;

/// `flutter test` runs in app/.
Uint8List asset(DemoChat demo) => File(demo.asset).readAsBytesSync();

/// The one file inside a sample zip: its name and its text.
(String, String) entryOf(Uint8List zip) {
  final archive = ZipDecoder().decodeBytes(zip);
  expect(archive.files, hasLength(1));
  final file = archive.files.single;
  return (file.name, utf8.decode(file.content));
}

/// The result of a sample through the core, as the app asks for it: the
/// whole chat and the sample's word. [utcOffset] is the device's time zone,
/// in hours, which only Instagram's times depend on.
Future<AnalysisResult> analyse(DemoChat demo, {double utcOffset = 3}) async {
  final session = AnalysisSession();
  final source = MemoryByteSource(asset(demo));
  if (demo == DemoChat.whatsapp) {
    await session.inspect(source);
  } else {
    final list = await session.openInstagram([source]);
    expect(list, hasLength(1));
    expect(list.single.isGroup, isFalse);
    expect(list.single.isIncomplete, isFalse);
    await session.selectConversation(
      list.single.id,
      localTime: (utcMs) => utcMs + utcOffset * 3600000,
    );
  }
  return session.analyze(period: Period.wholeChat, customWord: demoWord);
}

const phoneNumber = r'[0-9٠-٩]{7,}';

/// The `dart` of the Flutter SDK that runs this test.
String dartExecutable() {
  final flutter = Platform.environment['FLUTTER_ROOT'];
  if (flutter == null) return 'dart';
  final exe = Platform.isWindows ? 'dart.exe' : 'dart';
  return '$flutter/bin/cache/dart-sdk/bin/$exe';
}

void main() {
  group('the generator', () {
    test('writes the same bytes every time, and they are the committed '
        'files', () {
      final whatsapp = gen.buildWhatsAppDemoZip();
      final instagram = gen.buildInstagramDemoZip();
      expect(listEquals(whatsapp, gen.buildWhatsAppDemoZip()), isTrue);
      expect(listEquals(instagram, gen.buildInstagramDemoZip()), isTrue);

      expect(
        listEquals(whatsapp, asset(DemoChat.whatsapp)),
        isTrue,
        reason: 'run: dart run tool/gen_demo.dart',
      );
      expect(
        listEquals(instagram, asset(DemoChat.instagram)),
        isTrue,
        reason: 'run: dart run tool/gen_demo.dart',
      );
    });

    test('run as a program, twice, it writes identical files', () async {
      // From the repo root, into the tracked files: they must not change.
      final before = [for (final demo in DemoChat.values) asset(demo)];
      for (var run = 0; run < 2; run++) {
        final result = await Process.run(
          dartExecutable(),
          ['run', 'tool/gen_demo.dart'],
          workingDirectory: Directory.current.parent.path,
        );
        expect(result.exitCode, 0, reason: '${result.stderr}');
        for (final demo in DemoChat.values) {
          expect(
            listEquals(asset(demo), before[demo.index]),
            isTrue,
            reason: '${demo.name}, run ${run + 1}',
          );
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('each sample is at most 300 KB', () {
      for (final demo in DemoChat.values) {
        expect(asset(demo).length, lessThanOrEqualTo(300 * 1024));
        expect(asset(demo).length, greaterThan(10 * 1024));
      }
    });

    test('the app and the generator agree on the names and the word', () {
      expect(gen.demoNames, demoNames);
      expect(gen.demoWord, demoWord);
      expect(gen.whatsAppDemoPath, 'app/${DemoChat.whatsapp.asset}');
      expect(gen.instagramDemoPath, 'app/${DemoChat.instagram.asset}');
    });
  });

  group('the WhatsApp sample is an Android export in Arabic', () {
    late String name;
    late List<String> lines;

    setUpAll(() {
      final (entry, text) = entryOf(asset(DemoChat.whatsapp));
      name = entry;
      expect(text.endsWith('\n'), isTrue);
      expect(text.contains('\r'), isFalse);
      lines = text.substring(0, text.length - 1).split('\n');
    });

    test('one .txt in the zip, with the Arabic file name', () {
      expect(name, '\u{200F}دردشة في واتساب مع المستخدم 2.txt');
    });

    test('header lines as in docs/whatsapp-formats.md', () {
      // Day first, Arabic digits, a mark after day and month, Arabic comma,
      // 12 hours with ص or م, no seconds, " - ".
      final header = RegExp(
        '^[٠-٩]{1,2}\u{200F}/[٠-٩]{1,2}\u{200F}/٢٠٢٦، '
        '[٠-٩]{1,2}:[٠-٩]{2} [صم] - ',
      );
      final messages = lines.where(header.hasMatch).toList();
      // Every other line continues a message of several lines.
      expect(lines.length - messages.length, inInclusiveRange(1, 200));
      expect(lines.first, startsWith('١\u{200F}/٨\u{200F}/٢٠٢٦، '));
      expect(
        lines.first,
        contains(' - \u{200F}الرسائل والمكالمات مشفرة تمامًا بين الطرفين.'),
      );
      expect(lines.last, startsWith('٢٨\u{200F}/١١\u{200F}/٢٠٢٦، '));

      final senders = {
        for (final line in messages.skip(1))
          line.substring(line.indexOf(' - ') + 3, line.indexOf(': ')),
      };
      expect(senders, demoNames.toSet());
      expect(messages.length, inInclusiveRange(3000, 5000));
    });

    test('media is the Arabic placeholder of an export without media', () {
      final media = lines.where((l) => l.endsWith(': <تم استبعاد الوسائط>'));
      expect(media.length, 253);
      expect(lines.any((l) => l.contains('Media omitted')), isFalse);
      expect(
        lines.where((l) => l.endsWith(' <تم تعديل هذه الرسالة>')),
        isNotEmpty,
      );
      expect(
        lines.where((l) => l.endsWith(': \u{200F}لقد حذفت أنت هذه الرسالة')),
        isNotEmpty,
      );
    });

    test('no link and no phone number', () {
      for (final line in lines) {
        expect(line.contains('http'), isFalse);
        expect(line.contains('www.'), isFalse);
        expect(RegExp(phoneNumber).hasMatch(line), isFalse);
      }
    });
  });

  group('the Instagram sample is an export with one 1:1 thread', () {
    late String name;
    late String raw;
    late Map<String, Object?> json;
    late List<Map<String, Object?>> messages;

    setUpAll(() {
      final (entry, text) = entryOf(asset(DemoChat.instagram));
      name = entry;
      raw = text;
      json = jsonDecode(text) as Map<String, Object?>;
      messages = (json['messages']! as List).cast<Map<String, Object?>>();
    });

    test('the path of a real export', () {
      expect(
        name,
        matches(
          RegExp(
            r'^your_instagram_activity/messages/inbox/[a-z0-9]+_[0-9]+/'
            r'message_1\.json$',
          ),
        ),
      );
    });

    test('text is written the way Instagram writes it', () {
      // Each UTF-8 byte as \u00XX: the file itself is plain ASCII.
      expect(raw.codeUnits.every((c) => c < 0x80), isTrue);
      expect(raw, contains(['', '00d8', '00a7', '00d9', '0084'].join(r'\u')));
      final people = [
        for (final p in json['participants']! as List)
          fixMojibake((p as Map)['name']! as String),
      ];
      expect(people, demoNames);
      expect(fixMojibake(json['title']! as String), demoNames[1]);
      expect({
        for (final m in messages) fixMojibake(m['sender_name']! as String),
      }, demoNames.toSet());
    });

    test('messages are newest first, 3000 to 5000 of them', () {
      expect(messages.length, inInclusiveRange(3000, 5000));
      for (var i = 1; i < messages.length; i++) {
        expect(
          messages[i]['timestamp_ms']! as int,
          lessThanOrEqualTo(messages[i - 1]['timestamp_ms']! as int),
        );
      }
    });

    test('every message is between 08:30 and 13:00 UTC, so the days are the '
        'same from UTC-8 to UTC+11', () {
      for (final m in messages) {
        final t = DateTime.fromMillisecondsSinceEpoch(
          m['timestamp_ms']! as int,
          isUtc: true,
        );
        final minutes = t.hour * 60 + t.minute;
        expect(minutes, inInclusiveRange(8 * 60 + 30, 13 * 60 - 1));
      }
    });

    test('the only links are reels with made-up ids', () {
      final reel = RegExp(r'^https://www\.instagram\.com/reel/DEMO[0-9]{7}/$');
      var reels = 0;
      for (final m in messages) {
        final share = m['share'] as Map<String, Object?>?;
        if (share != null) {
          expect(share['link']! as String, matches(reel));
          reels++;
        }
        final content = m['content'] as String?;
        if (content == null) continue;
        final text = fixMojibake(content);
        expect(text.contains('http'), isFalse);
        expect(text.contains('www.'), isFalse);
        expect(RegExp(phoneNumber).hasMatch(text), isFalse);
      }
      expect(reels, 212);
      expect('http'.allMatches(raw).length, reels);
    });
  });

  group('what the real engine finds', () {
    test('WhatsApp sample', () async {
      final r = await analyse(DemoChat.whatsapp);
      expect(r.source, ChatSource.whatsapp);
      expect(r.participants, demoNames);
      expect(r.cardVariant, CardVariant.untyped);
      expect([r.startDate, r.endDate, r.days], ['2026-08-01', '2026-11-28', 120]);

      expect(r.totalMessages.total, 4444);
      expect(r.totalMessages.perSender, [2168, 2276]);
      expect(r.mediaShared.total, 253);
      expect(r.laughs.perSender, [329, 203]);
      expect(r.laughs.total, greaterThan(0));
      expect(r.customWord.word, demoWord);
      expect(r.customWord.perSender, [42, 231]);
      expect(r.conversationStarts.perSender, [73, 106]);
      expect(r.conversationStarts.leader, 1);

      // A daily streak of more than four weeks.
      expect(r.streak.days, 30);
      expect([r.streak.startDate, r.streak.endDate], ['2026-09-22', '2026-10-21']);
      expect(r.silentDays.count, 13);
      expect(r.mostActiveDay.date, '2026-10-03');
      expect(r.mostActiveDay.total, 87);

      // The first person replies faster, by far, and both replied often
      // enough for the strip to show.
      final fast = r.fastestReplier;
      expect(fast.available, isTrue);
      expect([fast.winner, fast.tie, fast.byLongWaits], [0, false, false]);
      expect([for (final s in fast.perSender) s.replies], [1168, 1157]);
      expect([for (final s in fast.perSender) s.percent], [99, 75]);
      expect(fast.perSender[1].longest, isNotNull);
      expect(fast.perSender[1].longest!.unit, 'day');
    });

    test('Instagram sample', () async {
      final r = await analyse(DemoChat.instagram);
      expect(r.source, ChatSource.instagram);
      expect(r.participants, demoNames);
      expect(r.cardVariant, CardVariant.instagram);
      expect([r.startDate, r.endDate, r.days], ['2026-07-20', '2026-11-16', 120]);

      expect(r.totalMessages.total, 3693);
      expect(r.totalMessages.perSender, [1858, 1835]);
      expect(r.reels.perSender, [87, 125]);
      expect(r.reels.total, greaterThan(0));
      expect(r.voice.perSender, [40, 27]);
      expect(r.laughs.perSender, [280, 135]);
      expect(r.laughs.total, greaterThan(0));
      expect(r.customWord.perSender, [37, 198]);
      expect(r.conversationStarts.perSender, [42, 57]);
      expect(r.conversationStarts.leader, 1);

      expect(r.streak.days, 26);
      expect([r.streak.startDate, r.streak.endDate], ['2026-09-20', '2026-10-15']);
      expect(r.silentDays.count, 11);

      final fast = r.fastestReplier;
      expect(fast.available, isTrue);
      expect([fast.winner, fast.tie, fast.byLongWaits], [0, false, false]);
      expect([for (final s in fast.perSender) s.replies], [944, 934]);
      expect([for (final s in fast.perSender) s.percent], [99, 77]);
    });

    test('the Instagram sample gives the same result in other time zones', () async {
      final here = jsonEncode((await analyse(DemoChat.instagram)).toJson());
      for (final offset in const [-8.0, -5.0, 0.0, 1.0, 5.5, 8.0, 11.0]) {
        final there = await analyse(DemoChat.instagram, utcOffset: offset);
        expect(jsonEncode(there.toJson()), here, reason: 'UTC$offset');
      }
    });
  });

  group('through the app\'s real runner (a background isolate)', () {
    test('WhatsApp sample: its bytes go the way of a picked file', () async {
      final runner = IsolateRunner();
      addTearDown(runner.dispose);
      final parsed = <List<int>>[];
      final info = await runner.inspect(
        PickedFile(name: 'sample', bytes: asset(DemoChat.whatsapp)),
        onProgress: (done, total) => parsed.add([done, total]),
      );
      expect(info.source, ChatSource.whatsapp);
      expect(info.participants, demoNames);
      expect(info.platform, 'android');
      expect(info.mediaTyping, MediaTyping.none);
      expect(parsed.last[0], parsed.last[1]);

      final result = await runner.analyze(
        period: Period.wholeChat,
        customWord: demoWord,
      );
      expect(
        jsonEncode(result.toJson()),
        jsonEncode((await analyse(DemoChat.whatsapp)).toJson()),
      );
    });

    test('Instagram sample: one conversation, then the same numbers', () async {
      final runner = IsolateRunner();
      addTearDown(runner.dispose);
      final list = await runner.openInstagram([
        PickedFile(name: 'sample', bytes: asset(DemoChat.instagram)),
      ]);
      expect(list, hasLength(1));
      final info = await runner.selectConversation(list.single.id);
      expect(info.source, ChatSource.instagram);
      expect(info.participants, demoNames);

      final result = await runner.analyze(
        period: Period.wholeChat,
        customWord: demoWord,
      );
      // The isolate uses this machine's time zone. What does not depend on
      // the hour of the day is the same everywhere.
      final expected = await analyse(DemoChat.instagram);
      expect(result.totalMessages.perSender, expected.totalMessages.perSender);
      expect(result.reels.perSender, expected.reels.perSender);
      expect(result.laughs.perSender, expected.laughs.perSender);
      expect(result.voice.perSender, expected.voice.perSender);
      expect(result.customWord.perSender, expected.customWord.perSender);
      expect(result.fastestReplier.winner, 0);
      expect(
        jsonEncode(result.fastestReplier.toJson()),
        jsonEncode(expected.fastestReplier.toJson()),
      );
    });
  });
}
