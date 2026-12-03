import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

import '../support/ig_zips.dart';

void main() {
  group('text repair', () {
    test('bytes written as characters become text again', () {
      for (final s in ['سلام', 'ڕێبوار', 'ههههه 😂😭', 'é', 'a ❤️ b', '👩‍👩‍👧']) {
        expect(fixMojibake(mojibake(s)), s);
      }
    });

    test('everything else stays as it is', () {
      for (final s in ['', 'plain ascii', 'سلام', '😂', 'café', 'ÿ', 'aÙ']) {
        expect(fixMojibake(s), s, reason: s);
      }
    });
  });

  group('lines that Instagram writes', () {
    const rlm = '\u{200F}', lrm = '\u{200E}';

    test('every documented line', () {
      const lines = {
        'تم إرسال مرفق بواسطة $rlm${lrm}سارة مثال$lrm$rlm.':
            IgSystemLine.attachment,
        'تم إرسال مرفق بواسطة Omar Example.': IgSystemLine.attachment,
        'لقد أرسلتَ مرفقًا.': IgSystemLine.attachment,
        'Sara Example sent an attachment.': IgSystemLine.attachment,
        'You sent an attachment.': IgSystemLine.attachment,
        'Liked a message': IgSystemLine.reaction,
        'Reacted 😂 to your message ': IgSystemLine.reaction,
        'Reacted ❤️ to your message': IgSystemLine.reaction,
        'Reacted 👨‍👩‍👧 to your message ': IgSystemLine.reaction,
        'Reacted 👍🏽 to your message ': IgSystemLine.reaction,
        'Audio call ended': IgSystemLine.call,
        'Video chat ended': IgSystemLine.call,
        'You missed an audio call': IgSystemLine.call,
        'You missed a video chat': IgSystemLine.call,
        'You started an audio call': IgSystemLine.call,
        'You started a video chat': IgSystemLine.call,
      };
      lines.forEach(
          (line, meaning) => expect(igSystemLine(line), meaning, reason: line));
    });

    test('what a person types stays text', () {
      for (final line in [
        '',
        'liked a message',
        'Liked a message!',
        'Liked a message from you',
        'Reacted badly to your message',
        'Reacted with joy to your message',
        'Reacted لطيف to your message',
        'Reacted  to your message',
        'I missed an audio call',
        'Audio call ended early',
        'أرسلت مرفقًا',
        'تم إرسال مرفق بواسطة .',
        ' sent an attachment.',
        'line one\nline two sent an attachment.',
        '${'x' * 200} sent an attachment.',
      ]) {
        expect(igSystemLine(line), isNull, reason: line);
      }
    });

    test('templates use known placeholders and no outer spaces', () {
      for (final t in igTemplates) {
        expect(t.text.replaceAll('<NAME>', '').replaceAll('<EMOJI>', ''),
            isNot(contains('<')),
            reason: t.text);
        expect(t.text, t.text.trim());
      }
    });
  });

  test('every shape of a shared link', () {
    const kinds = {
      'https://www.instagram.com/reel/ABC/': MessageKind.reel,
      'https://www.instagram.com/reels/ABC/': MessageKind.reel,
      'https://WWW.Instagram.com/Reel/ABC': MessageKind.reel,
      'https://instagram.com/reel/ABC/?igsh=x': MessageKind.reel,
      'http://m.instagram.com/reel/ABC': MessageKind.reel,
      'www.instagram.com/reel/ABC': MessageKind.reel,
      'https://www.instagram.com/reel': MessageKind.reel,
      'https://www.instagram.com/p/ABC/': MessageKind.postShare,
      'https://www.instagram.com/stories/someone/1': MessageKind.storyShare,
      'https://media0.giphy.com/media/x/giphy.gif': MessageKind.gif,
      'https://media3.giphy.com/media/x/200.webp': MessageKind.gif,
      'https://giphy.com/gifs/x': MessageKind.gif,
      'https://www.instagram.com/someone/': MessageKind.linkShare,
      'https://www.instagram.com/someone/someone': MessageKind.linkShare,
      'https://www.instagram.com/someone/reel/ABC/': MessageKind.linkShare,
      'https://www.instagram.com/reelish/ABC/': MessageKind.linkShare,
      'https://www.instagram.com/': MessageKind.linkShare,
      'https://www.instagram.com': MessageKind.linkShare,
      'https://notinstagram.com/reel/ABC/': MessageKind.linkShare,
      'https://instagram.com.example.com/reel/ABC/': MessageKind.linkShare,
      'https://example.com/reel/ABC/': MessageKind.linkShare,
      'https://youtu.be/abc': MessageKind.linkShare,
      'https://youtube.com/watch?v=abc': MessageKind.linkShare,
      'https://t.me/abc': MessageKind.linkShare,
      'https://vt.tiktok.com/abc/': MessageKind.linkShare,
      'not a link at all': MessageKind.linkShare,
      '': MessageKind.linkShare,
    };
    kinds.forEach(
        (link, kind) => expect(igShareKind(link), kind, reason: link));
    // A broken link never throws, whatever it is taken for.
    igShareKind('https://www.instagram.com/reel/%');
    igShareKind('https://www.instagram.com/%E0%A4%A/x');
  });

  group('one message', () {
    IgMessage of(Map<String, Object?> keys, {String? content}) =>
        IgMessage.from(
            igMessage('سارة مثال', 1000, content: content, extra: keys))!;

    test('the sender, the time and the share text are read and repaired', () {
      final m = of({
        'share': {
          'link': 'https://www.instagram.com/p/x/',
          'share_text': mojibake('نص المنشور 😂'),
        },
      }, content: 'لقد أرسلتَ مرفقًا.');
      expect([m.sender, m.utcMs], ['سارة مثال', 1000]);
      expect(m.kind, MessageKind.postShare);
      expect(m.text, '', reason: 'an attachment line is never text');
      expect(m.shareText, 'نص المنشور 😂');
    });

    test('keys decide, in this order', () {
      const file = [
        {'uri': 'x'},
      ];
      const reel = {'link': 'https://www.instagram.com/reel/x/'};
      expect(
          of({'call_duration': 0, 'audio_files': file}).kind, MessageKind.call);
      expect(of({'audio_files': file, 'photos': file}).kind, MessageKind.voice);
      expect(of({'photos': file, 'share': reel}).kind, MessageKind.photo);
      expect(of({'videos': file}).kind, MessageKind.video);
      expect(of({'share': reel}).kind, MessageKind.reel);
      expect(of({'share': <String, Object?>{}}).kind, MessageKind.otherShare);
      expect(of({}, content: 'You sent an attachment.').kind,
          MessageKind.otherShare);
      expect(of({}, content: 'hello').kind, MessageKind.text);
      expect(of({}).kind, MessageKind.blank);
      expect(of({}, content: '  ').kind, MessageKind.blank);
      expect(of({'photos': <Object?>[]}, content: 'x').kind, MessageKind.text);
    });

    test('reactions on a message do not change it', () {
      final m = of({
        'reactions': [
          {'reaction': mojibake('😂'), 'actor': 'Omar'},
        ],
      }, content: 'hello');
      expect([m.kind, m.text], [MessageKind.text, 'hello']);
    });

    test('a typed comment with a share is kept, as that kind', () {
      final m = of({
        'share': {'link': 'https://www.instagram.com/reel/x/'},
      }, content: 'شوف هذا هههه');
      expect([m.kind, m.text], [MessageKind.reel, 'شوف هذا هههه']);
    });

    test('something that is not a message is skipped', () {
      for (final json in [
        null,
        'x',
        <String, Object?>{},
        {'sender_name': 'a'},
        {'timestamp_ms': 1},
        {'sender_name': 1, 'timestamp_ms': 1},
        {'sender_name': 'a', 'timestamp_ms': '1'},
      ]) {
        expect(IgMessage.from(json), isNull);
      }
    });
  });
}
