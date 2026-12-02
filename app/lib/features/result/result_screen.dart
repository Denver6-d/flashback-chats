import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../phrases/phrases.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/fb_icon.dart';
import '../flow/chat_session.dart';
import 'detail_sheet.dart';
import 'result_model.dart';
import 'reveal.dart';
import 'summary_card.dart';

/// The result: a hint line and the 9:16 summary card. Every tile opens a
/// bottom sheet. On the first open the card reveals itself; later opens, and
/// users who asked the system for reduced motion, see the final state at once.
///
/// Only the card is inside the [RepaintBoundary] that gets exported: the hint
/// line is never part of the shared image.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.view});

  final ResultView view;

  @override
  State<ResultScreen> createState() => ResultScreenState();
}

class ResultScreenState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: Reveal.total,
  );
  final GlobalKey _cardKey = GlobalKey(debugLabel: 'summary-card');
  bool _started = false;

  /// The boundary around the card, and only the card.
  GlobalKey get cardKey => _cardKey;

  /// True once the card shows its final state.
  bool get isRevealed => _reveal.isCompleted;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final memory = widget.view.reveal;
    if (memory.played || MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = 1;
    } else {
      _reveal.forward();
    }
    memory.played = true;
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  void _openSheet(TileId tile, Phrases phrases) {
    showDetailSheet(
      context,
      buildSheet(tile, widget.view.result, widget.view.people, phrases),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final phrases = Phrases.of(Localizations.localeOf(context).languageCode);
    final data = buildCardData(widget.view.result, widget.view.people, phrases);
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: FbColors.backdrop,
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          28,
          safe.top > 18 ? safe.top + 6 : 18,
          28,
          safe.bottom > 16 ? safe.bottom + 6 : 16,
        ),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 26),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const FbIcon(FbIcons.tap, size: 18, color: FbColors.lime),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      l.resultHint,
                      key: const ValueKey('result-hint'),
                      style: rubik(13, color: FbColors.textSoft),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: cardCanvasSize.aspectRatio,
                  child: FittedBox(
                    child: ClipRRect(
                      // The design's 24 on a 333-wide card.
                      borderRadius: BorderRadius.circular(
                        24 * cardCanvasSize.width / cardDesignSize.width,
                      ),
                      child: RepaintBoundary(
                        key: _cardKey,
                        child: AnimatedBuilder(
                          animation: _reveal,
                          builder: (context, _) => SummaryCard(
                            data: data,
                            t: _reveal.value,
                            onTileTap: (tile) => _openSheet(tile, phrases),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
