import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/gen_phrases_preview.dart';

void main() {
  test('docs/phrases-preview.md is up to date with the phrase builders', () {
    final file = File(previewPath);
    expect(
      file.existsSync(),
      isTrue,
      reason: 'run: dart run tool/gen_phrases_preview.dart',
    );
    final onDisk = file.readAsStringSync().replaceAll('\r\n', '\n');
    expect(
      onDisk,
      buildPreview(),
      reason:
          'the phrase builders changed: run '
          '"dart run tool/gen_phrases_preview.dart" in app/ and review the '
          'wording',
    );
  });

  test('the preview covers the requested values for he and for she', () {
    final preview = buildPreview();
    expect(values, [0, 1, 2, 3, 11, 100, 101]);
    // One sentence per value and gender, Arabic.
    for (final phrase in [
      'أرسل علي رسائل أكثر من سارة، بفارق رسالة واحدة.',
      'أرسلت سارة رسائل أكثر من علي، بفارق رسالتين.',
      'أرسل علي رسائل أكثر من سارة، بفارق ثلاث رسائل.',
      'أرسلت سارة رسائل أكثر من علي، بفارق إحدى عشرة رسالة.',
      'أرسل علي رسائل أكثر من سارة، بفارق مئة رسالة.',
      'أرسلت سارة رسائل أكثر من علي، بفارق 101 رسالة.',
      'ضحك علي أكثر من سارة، بفارق ثلاث مرات.',
      'ضحكت سارة أكثر من علي، بفارق ثلاث مرات.',
      'تعادل تام: العدد نفسه لكل منكما.',
    ]) {
      expect(preview, contains(phrase));
    }
    // And English.
    expect(preview, contains('Ali sent 1 more message than Sara.'));
    expect(preview, contains('Sara sent 101 more messages than Ali.'));
    expect(preview, contains('Sara laughed 100 more times than Ali.'));
    // No invisible isolate marks in the document.
    expect(preview.contains('\u{2068}'), isFalse);
    expect(preview.contains('\u{2069}'), isFalse);
  });

  test('the preview never says the app reads a chat', () {
    final preview = buildPreview();
    for (final banned in ['نقرأ', 'نطّلع']) {
      expect(preview, isNot(contains(banned)));
    }
    final sentences = preview.split('## 1. Counts').last.toLowerCase();
    expect(
      RegExp(r'\b(we read|reads your|look at your)\b').hasMatch(sentences),
      isFalse,
    );
  });
}
