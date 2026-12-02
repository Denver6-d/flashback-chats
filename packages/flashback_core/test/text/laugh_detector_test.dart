// Every row of the laugh table in docs/plan.md, section 8.1.
import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

void main() {
  void yes(List<String> texts) {
    for (final t in texts) {
      expect(containsLaugh(t), isTrue, reason: '"$t" should be a laugh');
    }
  }

  void no(List<String> texts) {
    for (final t in texts) {
      expect(containsLaugh(t), isFalse, reason: '"$t" should not be a laugh');
    }
  }

  test('Arabic ه: three or more in a row, anywhere', () {
    yes(['ههه', 'ههههههههه', 'والله ههههه', 'هههههاي', 'قال ههه وراح']);
    no(['هه', 'ه', 'هاي', 'هلا', 'هاييي', 'هاييييي', 'كتابه هنا']);
  });

  test('tatweel, diacritics and zero-width characters are removed first', () {
    yes([
      'هـهـهـ', // tatweel between the letters
      'هَهَهَ', // fatha on each letter
      'ه\u{200F}ه\u{200F}ه',
      'ه\u{200C}ه\u{200C}ه',
    ]);
  });

  test('Heh variants ھ and ە count as ه', () {
    yes(['\u{6BE}\u{6BE}\u{6BE}', 'ه\u{6D5}ه']);
  });

  test('ة is not folded for laughs', () {
    no(['ةةة', 'ههة']);
    expect(containsLaugh('هه\u{629}'), isFalse);
  });

  test('Arabic ها repeated twice or more', () {
    yes(['هاها', 'هاهاها', 'هاهاه', 'يا هاهاها']);
    no(['ها', 'ها ها', 'هاه']);
  });

  test('Arabic خ: three or more', () {
    yes(['خخخ', 'خخخخخ', 'يا خخخخ']);
    no(['خخ', 'خ', 'أخ', 'مخ']);
  });

  test('lol with stretched letters, as a whole token', () {
    yes(['lol', 'LOL', 'Hi lol', 'lool', 'lolll', 'llooll', 'lol!', '(lol)',
      'lol😊', 'ok lol.', 'lol2']);
    no(['lollipop', 'lo', 'ol', 'trolol', 'lolo', 'xlol', 'lolx', 'l o l']);
  });

  test('lmao and lmfao', () {
    yes(['lmao', 'LMAO', 'lmaooo', 'lmfao', 'lmfaoooo', 'that was lmao']);
    no(['lma', 'lmo', 'lmaoz', 'almao']);
  });

  test('haha and hehe need two or more repeats', () {
    yes(['haha', 'hahaha', 'hahah', 'HAHA', 'haaahaaa', 'hehe', 'hehehe',
      'heheh', 'well haha ok']);
    no(['ha', 'hah', 'he', 'heh', 'aha', 'ahaha', 'hahaz', 'hehey', 'the',
      'hahe']);
  });

  test('a Latin laugh glued to letters of another script is not a token', () {
    no(['مlol', 'lolم', 'élol']);
    yes(['مرحبا lol', 'lol،']);
  });

  test('emoji', () {
    yes(['😂', '🤣', '😆', '😹', '💀', 'هاييي \n\n😂😂😂', 'ok 💀']);
    // 😭 counts as a laugh, even a single one (owner decision, 2 Dec 2026).
    yes(['😭', 'ok 😭', 'لا 😭😭😭', 'wait\n😭']);
    // Neighbours of 😭 in Unicode are not laughs.
    no(['😬', '😮', '😢', '😥']);
    // 😭 left this list on 2 Dec 2026 (owner decision, see above).
    no(['😊', '❤️', '👍', '🥷🏻💞']);
  });

  test('plain text', () {
    no(['', 'hello', 'هلا', 'Hi', '.', 'فديتني تركي', 'see you later']);
  });

  test('the verified fixture lines', () {
    expect(containsLaugh('Hi lol'), isTrue);
    expect(containsLaugh('ههههههههه'), isTrue);
    expect(containsLaugh('هاييييي'), isFalse);
  });
}
