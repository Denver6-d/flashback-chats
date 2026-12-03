// "Share to story": the exported image is the card and nothing else.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flashback/app.dart';
import 'package:flashback/features/flow/chat_session.dart';
import 'package:flashback/features/result/card_export.dart';
import 'package:flashback/features/result/result_model.dart';
import 'package:flashback/features/result/result_screen.dart';
import 'package:flashback/features/result/summary_card.dart';
import 'package:flashback/phrases/phrases.dart';
import 'package:flashback/platform/share/card_sharer.dart';
import 'package:flashback/theme/colors.dart';
import 'package:flashback/widgets/common.dart';
import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/goldens.dart';
import 'support/pump.dart';
import 'support/sample_results.dart';

ResultScreenState stateOf(WidgetTester tester) =>
    tester.state<ResultScreenState>(find.byType(ResultScreen));

bool shareEnabled(WidgetTester tester) =>
    tester
        .widget<FbButton>(find.byKey(const ValueKey('result-share')))
        .onPressed !=
    null;

/// Lets the engine finish rendering the PNG (real time), then rebuilds.
Future<void> waitForExport(WidgetTester tester) async {
  final state = stateOf(tester);
  for (var i = 0; i < 100 && !state.canShare; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(state.canShare, isTrue, reason: 'the image was rendered');
}

/// Width, height and RGBA pixels of a PNG.
Future<(int, int, Uint8List)> decodePng(
  WidgetTester tester,
  Uint8List png,
) async {
  return (await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final result = (image.width, image.height, data!.buffer.asUint8List());
    image.dispose();
    codec.dispose();
    return result;
  }))!;
}

/// The colour of pixel ([x], [y]) as 0xRRGGBB, and its alpha.
(int, int) pixel(Uint8List rgba, int width, int x, int y) {
  final i = (y * width + x) * 4;
  return ((rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2], rgba[i + 3]);
}

/// Pumps the result screen with the reveal already played.
Future<FakeServices> pumpRevealed(
  WidgetTester tester,
  AnalysisResult result, {
  String language = 'ar',
}) async {
  final fake = FakeServices();
  await pumpInApp(
    tester,
    ResultScreen(
      view: viewOf(
        result,
        people: language == 'ar' ? arabicPeople : englishPeople,
        reveal: RevealMemory()..played = true,
      ),
    ),
    language: language,
    services: fake.services,
  );
  return fake;
}

/// The custom word of the samples, per language.
String wordFor(String language) =>
    language == 'ar' ? 'صباح الخير' : 'good morning';

void main() {
  test('the export is 1080x1920: the 360x640 card at pixel ratio 3', () {
    expect(cardCanvasSize, const Size(360, 640));
    expect(cardExportPixelRatio, 3);
    expect(cardExportSize, const Size(1080, 1920));
    expect(cardFileName, 'flashback.png');
  });

  testWidgets('sharing is enabled when the reveal ends, and shares one PNG', (
    tester,
  ) async {
    final fake = FakeServices();
    await pumpInApp(
      tester,
      ResultScreen(view: viewOf(sampleResult())),
      services: fake.services,
    );
    expect(find.text('شارك في الستوري'), findsOneWidget);
    expect(shareEnabled(tester), isFalse, reason: 'still revealing');

    await tester.pump(const Duration(milliseconds: 1500));
    expect(shareEnabled(tester), isFalse, reason: 'still revealing');
    await tapKey(tester, 'result-share');
    expect(fake.sharer.shared, isEmpty);

    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    expect(stateOf(tester).isRevealed, isTrue);
    await waitForExport(tester);
    expect(shareEnabled(tester), isTrue);

    await tapKey(tester, 'result-share');
    await tester.pump();
    expect(fake.sharer.shared, hasLength(1));
    final png = fake.sharer.shared.single;
    expect(png.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    final (width, height, _) = await decodePng(tester, png);
    expect([width, height], [1080, 1920]);
    expect(tester.takeException(), isNull);
  });

  /// The card alone, with nothing around it, rendered the way the export
  /// renders it: the reference the shared image must equal.
  Future<Uint8List> bareCardPng(WidgetTester tester, String language) async {
    usePhone(tester, size: cardCanvasSize, dpr: cardExportPixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      FlashbackApp(
        key: UniqueKey(),
        services: FakeServices().services,
        locale: Locale(language),
        home: RepaintBoundary(
          key: key,
          child: SummaryCard(
            data: buildCardData(
              sampleResult(word: wordFor(language)),
              language == 'ar' ? arabicPeople : englishPeople,
              Phrases.of(language),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return (await tester.runAsync(() => renderCardPng(key)))!;
  }

  /// Shares the sample result from the real result screen, after checking
  /// that the hint line and the button are on the screen around the card.
  Future<Uint8List> sharedPng(
    WidgetTester tester,
    String language, {
    AnalysisResult? result,
  }) async {
    final fake = await pumpRevealed(
      tester,
      result ?? sampleResult(word: wordFor(language)),
      language: language,
    );
    expect(find.byKey(const ValueKey('result-hint')), findsOneWidget);
    expect(find.byKey(const ValueKey('result-share')), findsOneWidget);
    await waitForExport(tester);
    await tapKey(tester, 'result-share');
    await tester.pump();
    return fake.sharer.shared.single;
  }

  for (final language in ['ar', 'en']) {
    testWidgets('the shared PNG is exactly the bare card: no hint line, no '
        'button, no backdrop ($language)', (tester) async {
      final reference = await bareCardPng(tester, language);
      final png = await sharedPng(tester, language);

      final (width, height, rgba) = await decodePng(tester, png);
      final (rw, rh, refRgba) = await decodePng(tester, reference);
      expect([width, height], [1080, 1920]);
      expect([rw, rh], [1080, 1920]);
      // Pixel for pixel the card rendered on its own: nothing else from the
      // screen can be in the image.
      expect(rgba, refRgba);

      // Full bleed: the four corners are the card's own background, opaque.
      // On screen the card has rounded corners over a darker backdrop; none
      // of that is in the image.
      const card = 0x0D0B1A;
      expect(FbColors.background.toARGB32() & 0xFFFFFF, card);
      for (final (x, y) in [
        (0, 0),
        (width - 1, 0),
        (0, height - 1),
        (width - 1, height - 1),
      ]) {
        expect(pixel(rgba, width, x, y), (card, 255), reason: '($x, $y)');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'the shared PNG matches its golden image ($language)',
      skip: skipGoldens,
      (tester) async {
        final png = await sharedPng(tester, language);
        await expectPngGolden(tester, png, 'goldens/story_$language.png');
      },
    );

    testWidgets(
      'the shared PNG of an Instagram chat matches its golden ($language)',
      skip: skipGoldens,
      (tester) async {
        final png = await sharedPng(
          tester,
          language,
          result: sampleResult(
            source: ChatSource.instagram,
            variant: CardVariant.instagram,
            media: const [520, 1180],
            word: wordFor(language),
          ),
        );
        final (width, height, _) = await decodePng(tester, png);
        expect([width, height], [1080, 1920]);
        await expectPngGolden(
          tester,
          png,
          'goldens/story_instagram_$language.png',
        );
      },
    );
  }

  testWidgets('a reopened result can be shared at once', (tester) async {
    final fake = await pumpRevealed(tester, sampleResult());
    expect(stateOf(tester).isRevealed, isTrue);
    await waitForExport(tester);
    expect(shareEnabled(tester), isTrue);
    await tapKey(tester, 'result-share');
    await tester.pump();
    await tapKey(tester, 'result-share');
    await tester.pump();
    expect(fake.sharer.shared, hasLength(2));
    expect(fake.sharer.shared[0], fake.sharer.shared[1]);
  });

  testWidgets('when sharing cannot be opened, a notice is shown', (
    tester,
  ) async {
    final fake = await pumpRevealed(tester, sampleResult());
    fake.sharer.succeed = false;
    await waitForExport(tester);
    await tapKey(tester, 'result-share');
    await tester.pump();
    expect(find.text('لم نستطع فتح المشاركة. جرّب مرة أخرى.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('the direct render gives the same image as the shared one', (
    tester,
  ) async {
    final fake = await pumpRevealed(tester, untypedSample());
    await waitForExport(tester);
    final state = stateOf(tester);
    final direct = (await tester.runAsync(() => renderCardPng(state.cardKey)))!;
    await tapKey(tester, 'result-share');
    await tester.pump();
    expect(fake.sharer.shared.single, direct);
  });
}
