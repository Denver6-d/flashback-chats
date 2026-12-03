// Names, nicknames and the custom word with letters Rubik lacks (Kurdish) are
// drawn wholly in Noto Sans Arabic on the website, so their letters join.
import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback/platform/fallback_font_files.dart';
import 'package:flashback/platform/fallback_fonts.dart';
import 'package:flashback/theme/typography.dart';
import 'package:flashback/theme/user_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump.dart';
import 'support/sample_results.dart';

/// Every piece of text on screen that holds [part], with its font family.
List<String?> familiesOf(WidgetTester tester, String part) {
  final out = <String?>[];
  for (final element in find.byType(RichText).evaluate()) {
    final span = (element.widget as RichText).text;
    void visit(InlineSpan s, TextStyle? inherited) {
      if (s is! TextSpan) return;
      final style = inherited == null ? s.style : inherited.merge(s.style);
      if (s.text?.contains(part) ?? false) out.add(style?.fontFamily);
      for (final child in s.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    }

    visit(span, null);
  }
  return out;
}

void main() {
  const name = 'ڕێبوار';
  const word = 'گچپ ڕڵێۆ';

  setUp(() => debugWebFonts = true);
  tearDown(() => debugWebFonts = null);

  test('which texts need the Arabic fallback font', () {
    for (final text in ['ڕێبوار', 'ڵ', 'ۆ', 'ە', 'ھ', 'Ali ڕ', 'x ێ y']) {
      expect(needsArabicFallback(text), isTrue, reason: text);
    }
    for (final text in [
      '', 'سارة', 'علي', 'Omar', 'گچپ ژڤ', 'کی', '٣۳', 'سارة 🌸', '李', 'ሀ',
      'قبل رد \u{2068}علي\u{2069}', //
    ]) {
      expect(needsArabicFallback(text), isFalse, reason: text);
    }
  });

  test('the Arabic fallback family is the Noto Sans Arabic file', () {
    final index = fallbackFontFamilies.indexOf(arabicFallbackFamily);
    expect(fallbackFontFiles[index], startsWith('notosansarabic/'));
  });

  test('the style changes family only, and only on the website', () {
    final base = rubik(24, weight: FbWeight.black);
    final own = userTextStyle(name, base);
    expect(own.fontFamily, arabicFallbackFamily);
    expect(own.fontFamilyFallback!.first, fbFontFamily);
    expect(
      [own.fontSize, own.fontWeight, own.color],
      [base.fontSize, base.fontWeight, base.color],
    );
    expect(identical(userTextStyle('سارة', base), base), isTrue);
    debugWebFonts = false;
    expect(identical(userTextStyle(name, base), base), isTrue);
  });

  test('a sentence: only the names and the quoted word change', () {
    final style = rubik(15);
    final text = userSentence(
      'رد \u{2068}$name\u{2069} و«$word» ثم \u{2068}سارة\u{2069}.',
      style: style,
    );
    final parts = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
    expect(text.textSpan!.toPlainText(), contains(name));
    expect(
      [
        for (final p in parts)
          (p.text, p.style?.fontFamily == arabicFallbackFamily),
      ],
      [
        ('رد ', false),
        ('\u{2068}$name\u{2069}', true),
        (' و', false),
        ('«$word»', true),
        (' ثم ', false),
        ('\u{2068}سارة\u{2069}', false),
        ('.', false),
      ],
    );
    // Without such letters it is a plain text, as before.
    expect(userSentence('رد علي.', style: style).data, 'رد علي.');
  });

  testWidgets('the card and the sheets draw the name in one font', (
    tester,
  ) async {
    const people = [Person(name, Gender.he), Person('سارة', Gender.she)];
    final view = viewOf(
      sampleResult(word: word, winner: 0, starts: const [9, 4]),
      people: people,
    );
    await pumpInApp(tester, ResultScreen(view: view));
    await tester.pump(const Duration(seconds: 3));
    // Header, "starts more" and the strip; then the word's tile.
    expect(familiesOf(tester, name), hasLength(greaterThanOrEqualTo(3)));
    expect(familiesOf(tester, name).toSet(), {arabicFallbackFamily});
    expect(familiesOf(tester, word).toSet(), {arabicFallbackFamily});
    expect(familiesOf(tester, 'سارة').toSet(), {fbFontFamily});

    for (final tile in [TileId.fastest, TileId.messages, TileId.word]) {
      await tapKey(tester, 'tile-${tile.name}');
      await tester.pump(const Duration(seconds: 1));
      expect(familiesOf(tester, name).toSet(), {arabicFallbackFamily});
      expect(familiesOf(tester, word).toSet(), {arabicFallbackFamily});
      await tapKey(tester, 'sheet-close');
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the text fields of the setup screen follow what is typed', (
    tester,
  ) async {
    final controller = UserTextController(text: 'سارة');
    addTearDown(controller.dispose);
    String? family() => controller
        .buildTextSpan(
          context: tester.element(find.byType(SizedBox)),
          style: rubik(18),
          withComposing: false,
        )
        .style!
        .fontFamily;
    await tester.pumpWidget(const SizedBox());
    expect(family(), fbFontFamily);
    controller.text = name;
    expect(family(), arabicFallbackFamily);
  });
}
