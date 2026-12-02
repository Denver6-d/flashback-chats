import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../phrases/phrases.dart';
import '../../platform/services.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../flow/chat_session.dart';
import 'card_export.dart';
import 'detail_sheet.dart';
import 'result_model.dart';
import 'reveal.dart';
import 'summary_card.dart';

/// The result: a hint line, the 9:16 summary card and "Share to story".
///
/// Every tile opens a bottom sheet. On the first open the card reveals
/// itself; later opens, and users who asked the system for reduced motion,
/// see the final state at once.
///
/// Only the card is inside the [RepaintBoundary] that gets exported: the hint
/// line and the button are never part of the shared image. The image is
/// rendered as soon as the card shows its final state, so the share sheet can
/// open the moment the button is tapped (browsers require that).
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
  final Completer<Uint8List> _export = Completer<Uint8List>();
  Uint8List? _png;
  bool _started = false;
  bool _sharing = false;

  /// The boundary around the card, and only the card.
  GlobalKey get cardKey => _cardKey;

  /// True once the card shows its final state.
  bool get isRevealed => _reveal.isCompleted;

  /// The exported 1080x1920 PNG, rendered right after the reveal ends.
  Future<Uint8List> get exportedPng => _export.future;

  /// True when the image is ready and the share button is enabled.
  bool get canShare => _png != null;

  @override
  void initState() {
    super.initState();
    _export.future.ignore();
    _reveal.addStatusListener((status) {
      if (status == AnimationStatus.completed) _scheduleExport();
    });
  }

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

  /// Renders the image after the frame that paints the card's final state.
  void _scheduleExport() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _export.isCompleted) return;
      try {
        final png = await renderCardPng(_cardKey);
        _export.complete(png);
        if (mounted) setState(() => _png = png);
      } on Object catch (error, stack) {
        _export.completeError(error, stack);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _share() async {
    final png = _png;
    if (png == null || _sharing) return;
    final sharer = Services.of(context).sharer;
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).shareFailed;
    setState(() => _sharing = true);
    try {
      final shared = await sharer.sharePng(png);
      if (!shared) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failed)));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const SizedBox(height: 10),
            FbButton(
              key: const ValueKey('result-share'),
              label: l.shareToStory,
              height: 48,
              radius: 16,
              fontSize: 16,
              onPressed: _png == null || _sharing ? null : _share,
            ),
          ],
        ),
      ),
    );
  }
}
