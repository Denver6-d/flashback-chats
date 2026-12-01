// The fast matcher must agree with a slow, obviously-correct reference built
// from normalizeForWords + tokenize, on many random texts.
import 'dart:math';

import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

const _prefixLetters = {'و', 'ف', 'ب', 'ك', 'ل'};

int referenceCount(String word, String text) {
  final w = tokenize(normalizeForWords(word.trim()));
  final t = tokenize(normalizeForWords(text));
  final arabic = w.first.codeUnitAt(0) >= 0x0600 && w.first.codeUnitAt(0) <= 0x06FF;

  bool firstMatches(String token) {
    if (token == w.first) return true;
    if (!arabic || !token.endsWith(w.first)) return false;
    final prefix = token.substring(0, token.length - w.first.length);
    return prefix.isNotEmpty &&
        prefix.length <= 2 &&
        prefix.split('').every(_prefixLetters.contains);
  }

  var hits = 0;
  var i = 0;
  while (i + w.length <= t.length) {
    var ok = firstMatches(t[i]);
    for (var k = 1; ok && k < w.length; k++) {
      ok = t[i + k] == w[k];
    }
    if (ok) {
      hits++;
      i += w.length;
    } else {
      i++;
    }
  }
  return hits;
}

void main() {
  const pieces = [
    'حبيبي', 'وحبيبي', 'بحبيبي', 'حبيييبي', 'يا', 'ويا', 'يا حبيبي', 'لا', 'كلا',
    'والله', 'سارة', 'ساره', 'أحمد', 'احمد', 'شيء', 'هاييي', 'الحب', 'حب',
    'Hello', 'hello', 'HELLO', 'ok', 'OK', 'good', 'night', 'Good night',
    'sooo', 'so', 'ha', 'ha ha', 'Été', 'été', 'Привет', 'привет',
    '😂', '🥷🏻💞', '،', '.', '!', '؟', '\n', '  ', '-', '123', '٣٤',
    'حـبـيـبـي', 'حَبِيبِي', '\u{200F}', '\u{200C}',
  ];
  const words = [
    'حبيبي', 'يا حبيبي', 'لا', 'سارة', 'أحمد', 'شيء', 'هاي', 'حب',
    'hello', 'Good night', 'ha ha', 'so', 'ok', 'été', 'привет', '123',
    'يا حبيبي والله',
  ];

  test('fast count equals the reference on 4000 random texts', () {
    final rnd = Random(20261201);
    for (var round = 0; round < 4000; round++) {
      final sb = StringBuffer();
      final n = rnd.nextInt(12);
      for (var i = 0; i < n; i++) {
        sb.write(pieces[rnd.nextInt(pieces.length)]);
        // Mostly separated, sometimes glued together.
        if (rnd.nextInt(5) != 0) sb.write(rnd.nextBool() ? ' ' : '، ');
      }
      final text = sb.toString();
      final word = words[rnd.nextInt(words.length)];
      expect(CustomWordMatcher.tryCreate(word)!.count(text),
          referenceCount(word, text),
          reason: 'word "$word" in "$text"');
    }
  });

  test('normalizeForWords returns the same string when nothing changes', () {
    const s = 'hello حبيبي 123';
    expect(identical(normalizeForWords(s), s), isTrue);
    expect(normalizeForWords('Hello'), 'hello');
    expect(normalizeForWords('ÉTÉ'), 'été');
  });

  test('a long text grows the internal buffer', () {
    final long = 'حبيبي ' * 5000;
    expect(CustomWordMatcher.tryCreate('حبيبي')!.count(long), 5000);
    expect(normalizeForWords('A' * 3000), 'a');
  });
}
