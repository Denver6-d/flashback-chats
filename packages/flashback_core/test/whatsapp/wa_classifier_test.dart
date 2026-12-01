import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

const _rlm = '\u{200F}';
const _lrm = '\u{200E}';

void main() {
  final c = WaClassifier();

  MessageKind android(String body) {
    c.classify(WaStyle.android, body);
    return c.kind;
  }

  MessageKind iphone(String body) {
    c.classify(WaStyle.iphone, body);
    return c.kind;
  }

  group('Android', () {
    test('untyped media', () {
      expect(android('<Media omitted>'), MessageKind.mediaUnknown);
      expect(android('<media omitted>'), MessageKind.mediaUnknown);
      expect(android('<تم استبعاد الوسائط>'), MessageKind.mediaUnknown);
      expect(c.text, '');
    });

    test('attachments by file name, in both languages', () {
      const cases = {
        'IMG-20261128-WA0004.jpg': MessageKind.photo,
        'STK-20261201-WA0000.webp': MessageKind.sticker,
        'PTT-20261201-WA0002.opus': MessageKind.voice,
        'AUD-20261201-WA0009.mp3': MessageKind.audioFile,
        'VID-20261201-WA0004.mp4': MessageKind.video,
        'DOC-20261201-WA0003.png': MessageKind.document,
        'خالد.vcf': MessageKind.contact,
        'report final.pdf': MessageKind.document,
      };
      cases.forEach((name, kind) {
        expect(android('$name (file attached)'), kind, reason: name);
        expect(android('$_rlm$name (الملف مرفق)'), kind, reason: name);
        expect(c.text, '');
      });
    });

    test('a file sent as a document stays a document even if it is an image',
        () {
      expect(android('DOC-20261201-WA0003.png (file attached)'),
          MessageKind.document);
    });

    test('caption is the text after the attachment line', () {
      expect(android('IMG-20261128-WA0004.jpg (file attached)\nفديتني تركي'),
          MessageKind.photo);
      expect(c.text, 'فديتني تركي');
      expect(android('VID-20261201-WA0004.mp4 (file attached)\nline 1\nline 2'),
          MessageKind.video);
      expect(c.text, 'line 1\nline 2');
      // A contact card is not media and has no caption.
      expect(android('خالد.vcf (file attached)\nx'), MessageKind.contact);
      expect(c.text, '');
    });

    test('location and live location', () {
      expect(android('location: https://maps.google.com/?q=33.3,44.3'),
          MessageKind.location);
      expect(android('$_rlmالموقع: https://maps.google.com/?q=33.3,44.3'),
          MessageKind.location);
      expect(android('live location shared\n'), MessageKind.location);
      expect(c.text, '');
      expect(android('$_rlmتمت مشاركة الموقع المباشر\n'), MessageKind.location);
    });

    test('deleted and edited', () {
      expect(android('You deleted this message'), MessageKind.deleted);
      expect(android('$_rlmلقد حذفت أنت هذه الرسالة'), MessageKind.deleted);
      expect(android('hello <This message was edited>'), MessageKind.text);
      expect(c.text, 'hello');
      expect(android('هاييييي <تم تعديل هذه الرسالة>'), MessageKind.text);
      expect(c.text, 'هاييييي');
    });

    test('empty body is blank (view-once photo or call)', () {
      expect(android(''), MessageKind.blank);
    });

    test('ordinary text stays text, even when it mentions token words', () {
      for (final body in [
        'hello',
        'I said you deleted this message yesterday',
        'media omitted',
        'حذف',
        'تم حذف الملصقات من الهاتف',
        'see (file attached)',
        'location: the usual place',
        'line one\n<Media omitted> is what it printed',
      ]) {
        expect(android(body), MessageKind.text, reason: body);
        expect(c.text, body);
      }
    });
  });

  group('iPhone Arabic (verified)', () {
    test('typed placeholders', () {
      const cases = {
        'لم يتم إدراج الصورة': MessageKind.photo,
        'تم حذف الملصقات': MessageKind.sticker,
        'لم يتم إدراج المقاطع الصوتية': MessageKind.voice,
        'لم يتم إدراج الفيديوهات': MessageKind.video,
        'لم يتم إدراج صورة GIF': MessageKind.gif,
        'لم يتم إدراج بطاقة جهة اتصال': MessageKind.contact,
        'تم حذف هذه الرسالة.': MessageKind.deleted,
        'موقع: https://maps.google.com/?q=33.3,44.3': MessageKind.location,
        'مكالمة صوتية, ${_rlm}لم يتم الرد': MessageKind.call,
        'مكالمة صوتية تم إسكاتها, ${_rlm}وضع التركيز': MessageKind.call,
        'مكالمة صوتية, ${_rlm}15 ثانية': MessageKind.call,
      };
      cases.forEach((token, kind) {
        expect(iphone('$_rlm$token'), kind, reason: token);
        expect(c.text, '');
      });
    });

    test('STICKER TRAP: "تم حذف الملصقات" says "deleted" but is a sticker', () {
      expect(iphone('$_rlmتم حذف الملصقات'), MessageKind.sticker);
      expect(iphone('$_rlmتم حذف هذه الرسالة.'), MessageKind.deleted);
    });

    test('caption comes before the placeholder on the same line', () {
      expect(iphone('فديتني تركي $_rlmلم يتم إدراج الصورة'), MessageKind.photo);
      expect(c.text, 'فديتني تركي');
      expect(iphone('look\nat this $_rlmلم يتم إدراج الفيديوهات'),
          MessageKind.video);
      expect(c.text, 'look\nat this');
    });

    test('a document line starts with the file name, which is not a caption',
        () {
      expect(iphone('gymbro-1.png $_rlmلم يتم إدراج المستند'),
          MessageKind.document);
      expect(c.text, '');
    });

    test('edited marker is stripped', () {
      expect(iphone('هاييييي $_rlm<تم تعديل هذه الرسالة>'), MessageKind.text);
      expect(c.text, 'هاييييي');
    });

    test('a marked body that matches no token is a system line', () {
      expect(
          iphone('$_rlmالرسائل والمكالمات مشفرة تمامًا بين الطرفين.'),
          MessageKind.system);
    });

    test('ordinary text stays text', () {
      for (final body in ['.', 'هلا', 'تم حذف الملصقات', 'لم يتم إدراج الصورة']) {
        expect(iphone(body), MessageKind.text, reason: body);
        expect(c.text, body);
      }
    });
  });

  group('iPhone English (not yet verified on a phone)', () {
    test('placeholders and attachments', () {
      const cases = {
        'image omitted': MessageKind.photo,
        'sticker omitted': MessageKind.sticker,
        'audio omitted': MessageKind.voice,
        'video omitted': MessageKind.video,
        'GIF omitted': MessageKind.gif,
        'document omitted': MessageKind.document,
        'Contact card omitted': MessageKind.contact,
        '<attached: 00000012-PHOTO-2026-01-05-21-08-40.jpg>': MessageKind.photo,
        '<attached: 00000013-STICKER-2026-01-05-21-09-10.webp>':
            MessageKind.sticker,
        '<attached: 00000014-AUDIO-2026-01-05-21-10-00.opus>': MessageKind.voice,
        '<attached: 00000015-VIDEO-2026-01-05-21-11-00.mp4>': MessageKind.video,
        '<attached: 00000016-GIF-2026-01-05-21-11-30.mp4>': MessageKind.gif,
        '<attached: 00000017-a very long report name that goes past sixty-four characters.pdf>':
            MessageKind.document,
        '<attached: 00000018-Khalid.vcf>': MessageKind.contact,
        'Missed voice call': MessageKind.call,
        'Location: https://maps.google.com/?q=1,2': MessageKind.location,
      };
      cases.forEach((token, kind) {
        expect(iphone('$_lrm$token'), kind, reason: token);
      });
    });

    test('edited marker', () {
      expect(iphone('noon $_lrm<This message was edited>'), MessageKind.text);
      expect(c.text, 'noon');
    });
  });

  test('group system lines', () {
    expect(isGroupSystemLine('Omar Test created group "Trip"'), isTrue);
    expect(isGroupSystemLine('You were added'), isTrue);
    expect(isGroupSystemLine('Omar Test added Sara Test'), isTrue);
    expect(isGroupSystemLine('Omar Test removed Khalid Test'), isTrue);
    expect(isGroupSystemLine('Khalid Test left'), isTrue);
    expect(isGroupSystemLine('Omar changed the group name from "a" to "b"'),
        isTrue);
    expect(isGroupSystemLine("Omar changed this group's icon"), isTrue);
    expect(isGroupSystemLine("Omar deleted this group's icon"), isTrue);
    expect(isGroupSystemLine('Your security code with Sara changed.'), isFalse);
    expect(isGroupSystemLine('You blocked this contact. Tap to unblock.'),
        isFalse);
    expect(
        isGroupSystemLine(
            'Messages and calls are end-to-end encrypted. Only people in this chat can read, listen to, or share them.'),
        isFalse);
    expect(
        isGroupSystemLine(
            'الرسائل والمكالمات مشفرة تمامًا بين الطرفين. ولا يمكن إلا للأشخاص المشاركين في هذه الدردشة قراءتها'),
        isFalse);
  });
}
