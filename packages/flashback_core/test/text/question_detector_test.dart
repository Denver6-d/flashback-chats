import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

void main() {
  test('questions', () {
    for (final text in [
      '?',
      '؟',
      '??',
      'where are you?',
      'وينك؟',
      'وينك ؟ تعال',
      'really?!',
      'first line\nsecond line?',
      'ok.fine?',
      'it is 3.5/10?',
      'and/or?',
      // A question next to a link, or right after it.
      'https://youtube.com/watch?v=x have you seen it?',
      'شفت هذا؟ https://youtube.com/watch?v=x',
      'did you see https://example.com/reel/abc?',
      'did you see (https://example.com/reel/abc?v=1)?',
      'شفت https://example.com/reel/abc؟',
      'where? https://example.com/?a=1',
      'https://example.com/?a=1\nwhat do you think?',
    ]) {
      expect(asksQuestion(text), isTrue, reason: text);
    }
  });

  test('not questions: no question mark, or only inside links', () {
    for (final text in [
      '',
      'good night',
      'تصبح على خير',
      'https://youtube.com/watch?v=x',
      'HTTPS://YouTube.com/watch?v=x',
      'http://example.com?a=1&b=2',
      'www.example.com/?a=1',
      'youtube.com/watch?v=x',
      'm.youtube.com/watch?v=x&t=5',
      'example.com?id=5',
      'https://www.instagram.com/reel/abc/?igsh=MTIz==',
      'https://vm.tiktok.com/abc/?k=1&name=a?b',
      'شوف https://youtu.be/abc?si=xyz حلو',
      'one https://a.com/?x=1 two https://b.com/?y=2',
      'line\nhttps://a.com/?x=1\nline',
      'whatsapp://send?text=hi',
      'https://maps.app.goo.gl/abc?g_st=ic',
    ]) {
      expect(asksQuestion(text), isFalse, reason: text);
    }
  });

  test('links are cut out, the words around them stay', () {
    expect(withoutLinks('a https://x.com/y?z=1 b'), 'a   b');
    expect(withoutLinks('see https://x.com/y?'), 'see  ?');
    expect(withoutLinks('no links, e.g. here: 10.5'), 'no links, e.g. here: 10.5');
  });

  test('a very long text without spaces is quick', () {
    final watch = Stopwatch()..start();
    expect(asksQuestion('${'ab.' * 20000}?'), isTrue);
    expect(asksQuestion('${'a' * 60000}?'), isTrue);
    expect(watch.elapsedMilliseconds, lessThan(2000));
  });
}
