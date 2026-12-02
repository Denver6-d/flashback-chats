// The five byte-exact fixtures from docs/whatsapp-formats.md must parse to
// exactly the sequence below. These expectations are the contract for M1.
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

const _o = 0, _s = 1; // Omar, Sara

const _t = MessageKind.text;
const _photo = MessageKind.photo;
const _sticker = MessageKind.sticker;
const _voice = MessageKind.voice;
const _doc = MessageKind.document;
const _loc = MessageKind.location;
const _video = MessageKind.video;
const _contact = MessageKind.contact;
const _deleted = MessageKind.deleted;
const _blank = MessageKind.blank;
const _unknown = MessageKind.mediaUnknown;
const _call = MessageKind.call;
const _gif = MessageKind.gif;

// Rows 1..20 of the Android exports.
const _androidSenders = [
  _o, _s, _o, _o, _o, _s, _o, _o, _o, _s, //
  _o, _o, _o, _o, _o, _o, _o, _s, _s, _o,
];
const _androidMinutes = [
  0, 0, 0, 1, 1, 1, 1, 2, 2, 5, //
  5, 6, 6, 6, 6, 7, 7, 7, 8, 9,
];
const _androidMediaKinds = [
  _t, _t, _t, _photo, _sticker, _sticker, _voice, _doc, _loc, _t, //
  _photo, _video, _contact, _deleted, _t, _blank, _blank, _blank, _video, _loc,
];
const _androidNoMediaKinds = [
  _t, _t, _t, _unknown, _unknown, _unknown, _unknown, _unknown, _loc, _t, //
  _unknown, _unknown, _contact, _deleted, _t, _blank, _blank, _blank, _unknown,
  _loc,
];

const _multiLine = 'هاييي \n\n😂😂😂';
const _laugh = 'ههههههههه';
const _caption = 'فديتني تركي';
const _edited = 'هاييييي';

// iPhone sender names, built from code points so nothing is lost in editing.
const _omarIos = 'عمر\u{1F977}\u{1F3FB}\u{1F49E}.';
const _saraIos = '\u{64B}سارة\u{1F49E}.';

void main() {
  late Map<String, Uint8List> fx;

  setUpAll(() async {
    fx = await loadFixtures('whatsapp');
  });

  void checkAndroid(
    String file, {
    required bool arabic,
    required bool media,
  }) {
    test(file, () async {
      final p = await parseBytes(fx[file]!);
      final meta = p.chat.meta;
      final extra = arabic ? 0 : 1; // English exports have a row 21

      expect(meta.participants, ['Omar', 'سارة']);
      expect(meta.platform, 'android');
      expect(meta.minutePrecision, isTrue, reason: 'no seconds on Android');
      expect(meta.systemLines, 1, reason: 'the "encrypted" notice');
      expect(meta.skippedLines, 0);
      expect(meta.demotedHeaders, 0);
      expect(meta.dateOrder,
          arabic ? DateOrder.dayMonthYear : DateOrder.monthDayYear);
      expect(meta.warnings, contains(ChatWarning.dateOrderAmbiguous),
          reason: 'a single day cannot settle day/month; the default is used');
      expect(meta.mediaTyping, media ? MediaTyping.full : MediaTyping.none);

      expect(p.rows, hasLength(20 + extra));
      final kinds = media ? _androidMediaKinds : _androidNoMediaKinds;
      for (var i = 0; i < 20; i++) {
        final row = p.rows[i];
        expect(row.kind, kinds[i], reason: 'row ${i + 1} kind');
        expect(row.sender, _androidSenders[i], reason: 'row ${i + 1} sender');
        expect(row.tMs, at(2026, 12, 1, 21, _androidMinutes[i]),
            reason: 'row ${i + 1} time');
      }

      // Text content.
      expect(p.rows[0].text, 'هلا');
      expect(p.rows[1].text, 'Hi lol');
      expect(p.rows[2].text, _multiLine,
          reason: 'three lines, one empty, trailing space kept');
      expect(p.rows[2].text.split('\n'), hasLength(3));
      expect(p.rows[8].text, '',
          reason: 'the empty line after a live location is not a caption');
      expect(p.rows[9].text, _laugh);
      expect(p.rows[10].text, media ? _caption : '',
          reason: 'the caption is lost without media');
      expect(p.rows[14].text, _edited, reason: 'edit marker stripped');
      for (final i in [3, 4, 5, 6, 7, 11, 12, 13, 15, 16, 17, 18, 19]) {
        expect(p.rows[i].text, '', reason: 'row ${i + 1} has no user text');
      }

      // hasText signal on the table.
      final table = p.chat.table;
      expect(table.length, p.rows.length);
      for (var i = 0; i < table.length; i++) {
        expect(table.hasText(i), media && (i == 10 || i == 20),
            reason: 'row ${i + 1} hasText');
        expect(table.kindAt(i), p.rows[i].kind);
        expect(table.senderAt(i), p.rows[i].sender);
        expect(table.timeAt(i), p.rows[i].tMs);
      }

      if (!arabic) {
        final last = p.rows[20];
        expect(last.sender, _s);
        expect(last.tMs, at(2026, 12, 1, 21, 25));
        expect(last.kind, media ? _doc : _unknown);
        expect(last.text, media ? 'WhatsApp Chat - $_omarIos' : '');
      }

      expect(meta.firstMs, at(2026, 12, 1, 21, 0));
      expect(meta.lastMs, at(2026, 12, 1, 21, arabic ? 9 : 25));
    });
  }

  group('Android fixtures', () {
    checkAndroid('android_ar_media.txt', arabic: true, media: true);
    checkAndroid('android_ar_nomedia.txt', arabic: true, media: false);
    checkAndroid('android_en_media.txt', arabic: false, media: true);
    checkAndroid('android_en_nomedia.txt', arabic: false, media: false);
  });

  group('iPhone fixture', () {
    const senders = [
      _o, _o, _s, _o, _o, _o, _s, _o, _o, _o, _s, //
      _o, _o, _o, _o, _o, _o, _o, _s, _s, _o,
    ];
    const kinds = [
      _t, _t, _t, _t, _photo, _sticker, _sticker, _voice, _doc, _loc, _t, //
      _photo, _video, _contact, _deleted, _t, _photo, _call, _call, _gif, _loc,
    ];
    // hour, minute, second
    const clock = [
      [20, 59, 36], [21, 0, 19], [21, 0, 27], [21, 0, 49], [21, 1, 8], //
      [21, 1, 15], [21, 1, 40], [21, 2, 0], [21, 2, 35], [21, 2, 56],
      [21, 5, 20], [21, 5, 55], [21, 6, 10], [21, 6, 43], [21, 6, 48],
      [21, 6, 55], [21, 7, 26], [21, 7, 29], [21, 7, 43], [21, 8, 49],
      [21, 9, 7],
    ];

    test('ios_ar_nomedia.txt', () async {
      final p = await parseBytes(fx['ios_ar_nomedia.txt']!);
      final meta = p.chat.meta;

      expect(meta.participants, [_omarIos, _saraIos]);
      expect(meta.participants[1].codeUnitAt(0), 0x064B,
          reason: 'the leading combining mark is part of the name');
      expect(meta.platform, 'iphone');
      expect(meta.systemLines, 0);
      expect(meta.dateOrder, DateOrder.monthDayYear);
      expect(meta.warnings, contains(ChatWarning.dateOrderAmbiguous));
      expect(meta.mediaTyping, MediaTyping.full);
      expect(p.chat.format.hasSeconds, isTrue);
      expect(meta.minutePrecision, isFalse, reason: 'iPhone has seconds');

      expect(p.rows, hasLength(21));
      for (var i = 0; i < 21; i++) {
        final row = p.rows[i];
        expect(row.kind, kinds[i], reason: 'row $i kind');
        expect(row.sender, senders[i], reason: 'row $i sender');
        expect(row.tMs, at(2026, 12, 1, clock[i][0], clock[i][1], clock[i][2]),
            reason: 'row $i time (seconds kept)');
      }

      expect(p.rows[0].text, '.');
      expect(p.rows[1].text, 'هلا');
      expect(p.rows[2].text, 'Hi lol');
      expect(p.rows[3].text, _multiLine);
      expect(p.rows[10].text, _laugh);
      expect(p.rows[11].text, _caption);
      expect(p.rows[15].text, _edited, reason: 'edit marker stripped');
      expect(p.rows[8].text, '',
          reason: 'a document line starts with its file name, not a caption');
      for (final i in [4, 5, 6, 7, 9, 12, 13, 14, 16, 17, 18, 19, 20]) {
        expect(p.rows[i].text, '', reason: 'row $i has no user text');
      }

      final table = p.chat.table;
      for (var i = 0; i < table.length; i++) {
        expect(table.hasText(i), i == 11, reason: 'row $i hasText');
      }
    });

    test('the sticker placeholder "تم حذف الملصقات" is a sticker, not deleted',
        () async {
      final p = await parseBytes(fx['ios_ar_nomedia.txt']!);
      expect(p.rows[5].kind, MessageKind.sticker);
      expect(p.rows[6].kind, MessageKind.sticker);
      expect(p.kinds.where((k) => k == MessageKind.deleted), hasLength(1));
      expect(p.rows[14].kind, MessageKind.deleted);
    });
  });

  group('the five exports describe the same conversation', () {
    test('Arabic and English Android exports agree row by row', () async {
      for (final mode in ['media', 'nomedia']) {
        final ar = await parseBytes(fx['android_ar_$mode.txt']!);
        final en = await parseBytes(fx['android_en_$mode.txt']!);
        expect(en.kinds.sublist(0, 20), ar.kinds, reason: mode);
        expect(en.senders.sublist(0, 20), ar.senders, reason: mode);
        expect(en.times.sublist(0, 20), ar.times, reason: mode);
        for (var i = 0; i < 20; i++) {
          expect(en.rows[i].text, ar.rows[i].text, reason: '$mode row ${i + 1}');
        }
      }
    });

    test('iPhone differs from Android only where the format loses information',
        () async {
      final android = await parseBytes(fx['android_ar_media.txt']!);
      final ios = await parseBytes(fx['ios_ar_nomedia.txt']!);
      // iPhone row i (1..20) is Android row i; iPhone row 0 is an extra ".".
      final expectedDifferences = {
        16: (MessageKind.blank, MessageKind.photo), // view-once photo
        17: (MessageKind.blank, MessageKind.call),
        18: (MessageKind.blank, MessageKind.call),
        19: (MessageKind.video, MessageKind.gif), // Android cannot tell a GIF
      };
      for (var i = 1; i <= 20; i++) {
        final a = android.rows[i - 1], b = ios.rows[i];
        expect(b.sender, a.sender, reason: 'row $i sender');
        // The two phones stamp the same message up to a minute apart
        // (row 7: 9:01 on Android, 9:02:00 on the iPhone).
        expect((b.tMs - a.tMs).abs(), lessThan(120000), reason: 'row $i time');
        final diff = expectedDifferences[i];
        if (diff == null) {
          expect(b.kind, a.kind, reason: 'row $i kind');
          expect(b.text, a.text, reason: 'row $i text');
        } else {
          expect((a.kind, b.kind), diff, reason: 'row $i');
        }
      }
    });
  });
}
