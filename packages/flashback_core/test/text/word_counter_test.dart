// Custom-word matching, docs/plan.md section 8.3.
import 'package:flashback_core/flashback_core.dart';
import 'package:test/test.dart';

int count(String word, String text) =>
    CustomWordMatcher.tryCreate(word)!.count(text);

void main() {
  group('normalizeForWords', () {
    test('lower-cases Latin', () {
      expect(normalizeForWords('HeLLo'), 'hello');
    });

    test('removes tatweel, diacritics and zero-width characters', () {
      expect(normalizeForWords('حـبـيـبـي'), 'حبيبي');
      expect(normalizeForWords('حَبِيبِي'), 'حبيبي');
      expect(normalizeForWords('حبي\u{200C}بي\u{200F}'), 'حبيبي');
    });

    test('folds alef forms, ya forms, waw-hamza and ta marbuta', () {
      expect(normalizeForWords('أإآ\u{671}'), 'اااا'.substring(0, 1),
          reason: 'four alefs in a row then collapse to one');
      expect(normalizeForWords('أحمد'), 'احمد');
      expect(normalizeForWords('إلى'), 'الي');
      expect(normalizeForWords('آسف'), 'اسف');
      expect(normalizeForWords('مستشفى'), 'مستشفي');
      expect(normalizeForWords('شيئ'), 'شيي');
      expect(normalizeForWords('مؤمن'), 'مومن');
      expect(normalizeForWords('سارة'), 'ساره');
    });

    test('drops standalone hamza', () {
      expect(normalizeForWords('شيء'), 'شي');
      expect(normalizeForWords('ماء'), 'ما');
    });

    test('collapses a letter repeated three or more times', () {
      expect(normalizeForWords('حبيييبي'), 'حبيبي');
      expect(normalizeForWords('هاييييي'), 'هاي');
      expect(normalizeForWords('sooooo'), 'so');
      expect(normalizeForWords('الله'), 'الله', reason: 'a double is kept');
      expect(normalizeForWords('good'), 'good');
      expect(normalizeForWords('1000'), '1000', reason: 'digits are not letters');
    });
  });

  test('tokenize splits on anything that is not a letter or digit', () {
    expect(tokenize(normalizeForWords('يا حبيبي، كيفك؟ I am fine!! 😂ok')),
        ['يا', 'حبيبي', 'كيفك', 'i', 'am', 'fine', 'ok']);
    expect(tokenize(''), isEmpty);
    expect(tokenize('😂😂 ... !!'), isEmpty);
  });

  group('matching', () {
    test('whole tokens only', () {
      expect(count('لا', 'لا لا والله لازم بلاد'), 2,
          reason: '"لا" must not match inside والله, لازم or بلاد');
      expect(count('cat', 'cat catalog concat Cat. cat!'), 3);
    });

    test('counts every occurrence', () {
      expect(count('حبيبي', 'حبيبي يا حبيبي حبيبي'), 3);
      expect(count('حبيبي', 'مرحبا'), 0);
      expect(count('حبيبي', ''), 0);
    });

    test('one or two attached prefix letters from و ف ب ك ل', () {
      for (final t in ['وحبيبي', 'فحبيبي', 'بحبيبي', 'كحبيبي', 'لحبيبي',
        'وبحبيبي', 'فلحبيبي']) {
        expect(count('حبيبي', t), 1, reason: t);
      }
    });

    test('other prefixes, three prefix letters and suffixes do not match', () {
      for (final t in ['ياحبيبي', 'الحبيبي', 'وبلحبيبي', 'حبيبيي', 'حبيبين',
        'محبيبي']) {
        expect(count('حبيبي', t), 0, reason: t);
      }
    });

    test('accepted consequence: «ال» is not a prefix', () {
      expect(count('حب', 'الحب'), 0);
      expect(count('حب', 'بحب ولحب'), 2);
    });

    test('accepted consequence: a real word can look like prefix + word', () {
      expect(count('حر', 'بحر'), 1);
      expect(count('لا', 'كلا'), 1);
    });

    test('prefixes apply to Arabic words only', () {
      expect(count('ok', 'bok kok ok'), 1);
    });

    test('the word and the text are normalised the same way', () {
      expect(count('حبيبي', 'حبيييييبي'), 1);
      expect(count('حبييييبي', 'حبيبي'), 1);
      expect(count('سارة', 'ساره وسارة'), 2);
      expect(count('أحمد', 'احمد إحمد آحمد'), 3);
      expect(count('Hello', 'HELLO hello heLLo'), 3);
      expect(count('هاي', 'هاييي هاييييي هاي'), 3);
      expect(count('شيء', 'شي شيء'), 2);
    });

    test('short phrases match consecutive tokens', () {
      expect(count('يا حبيبي', 'يا حبيبي قلت يا حبيبي'), 2);
      expect(count('يا حبيبي', 'يا، حبيبي'), 1,
          reason: 'punctuation between the tokens is ignored');
      expect(count('يا حبيبي', 'حبيبي يا'), 0);
      expect(count('good night', 'Good night! good   NIGHT. good day'), 2);
    });

    test('in a phrase only the first token may carry a prefix', () {
      expect(count('يا حبيبي', 'ويا حبيبي'), 1);
      expect(count('يا حبيبي', 'يا وحبيبي'), 0);
    });

    test('phrase occurrences do not overlap', () {
      expect(count('ha ha', 'ha ha ha ha ha'), 2);
    });
  });

  group('input limits', () {
    test('empty or symbol-only input is rejected', () {
      expect(CustomWordMatcher.tryCreate(''), isNull);
      expect(CustomWordMatcher.tryCreate('   '), isNull);
      expect(CustomWordMatcher.tryCreate('😂!!'), isNull);
      expect(CustomWordMatcher.tryCreate('ء'), isNull);
    });

    test('at most three words and thirty characters', () {
      expect(CustomWordMatcher.tryCreate('one two three'), isNotNull);
      expect(CustomWordMatcher.tryCreate('one two three four'), isNull);
      expect(CustomWordMatcher.tryCreate('a' * 30), isNotNull);
      expect(CustomWordMatcher.tryCreate('ab' * 16), isNull);
    });

    test('tokens are exposed normalised', () {
      expect(CustomWordMatcher.tryCreate('  Yaa حبيييبي ')!.tokens,
          ['yaa', 'حبيبي']);
    });
  });
}
