import 'package:material_ui/material_ui.dart';

import '../../phrases/phrases.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../flow/chat_session.dart';

/// The result of an analysis. The summary card arrives in the next step of
/// this milestone; this screen shows the headline numbers meanwhile.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.view});

  final ResultView view;

  @override
  Widget build(BuildContext context) {
    final phrases = Phrases.of(Localizations.localeOf(context).languageCode);
    final result = view.result;
    final total = result.totalMessages.total;
    return FbPage(
      background: FbColors.backdrop,
      gap: 12,
      children: [
        const FbBackButton(),
        Text(
          '${phrases.periodLabel(result.effectivePeriod)} · '
          '${phrases.sourceLabel(result.source)}',
          style: rubik(13, color: FbColors.muted),
        ),
        Text.rich(
          TextSpan(
            text: '${isolate(view.people[0].name)} ',
            children: [
              TextSpan(
                text: phrases.and,
                style: const TextStyle(color: FbColors.pink),
              ),
              TextSpan(text: ' ${isolate(view.people[1].name)}'),
            ],
          ),
          key: const ValueKey('card-names'),
          style: rubik(24, weight: FbWeight.black),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              phrases.digits(total),
              key: const ValueKey('card-total'),
              textDirection: TextDirection.ltr,
              style: rubik(38, weight: FbWeight.black, color: FbColors.lime),
            ),
            const SizedBox(width: 6),
            Text(
              phrases.unitAfterDigits(total, Counted.message),
              style: rubik(15, weight: FbWeight.bold),
            ),
          ],
        ),
      ],
    );
  }
}
