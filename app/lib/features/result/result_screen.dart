import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../phrases/phrases.dart';
import '../../platform/services.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/app_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../../widgets/phone_column.dart';
import '../demo/demo_chat.dart';
import '../flow/chat_session.dart';
import 'card_export.dart';
import 'card_marks.dart';
import 'detail_sheet.dart';
import 'details_pane.dart';
import 'result_model.dart';
import 'reveal.dart';
import 'summary_card.dart';

/// Desktop: the tallest and the lowest the card gets, the room above and
/// below it, and the width of the pane beside it.
const double maxDesktopCardHeight = 820;
const double minDesktopCardHeight = 460;
const double desktopResultMargin = 32;
const double detailsPaneWidth = 440;

/// The result: a hint line, the 9:16 summary card and "Share to story".
///
/// Every tile opens a bottom sheet. On a desktop page there is a details pane
/// beside the card instead, with the actions in its header. On the first open the card reveals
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
  final Map<TileId, GlobalKey> _tileKeys = {
    for (final id in TileId.values) id: GlobalKey(debugLabel: id.name),
  };
  final ValueNotifier<TileId?> _hovered = ValueNotifier(null);
  final ValueNotifier<TileId?> _focused = ValueNotifier(null);

  /// The tile opened last.
  TileId? _selected;
  bool _sheetOpen = false;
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
    _closeSheetOnDesktop();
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
    _hovered.dispose();
    _focused.dispose();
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

  Future<void> _save() async {
    final png = _png;
    if (png != null) await Services.of(context).sharer.savePng(png);
  }

  /// The two sides as shown. A sample's people have names in the app's
  /// language, whatever the file calls them.
  List<Person> get _people {
    final view = widget.view;
    if (!view.demo) return view.people;
    return demoPeople([
      for (final person in view.people) person.name,
    ], AppLocalizations.of(context));
  }

  SheetContent _content(TileId tile, Phrases phrases) =>
      buildSheet(tile, widget.view.result, _people, phrases);

  void _onTile(TileId tile, Phrases phrases) {
    final desktop = AppLayout.of(context).isDesktop;
    setState(() => _selected = tile);
    if (desktop) return; // the pane beside the card shows it
    _sheetOpen = true;
    unawaited(
      showDetailSheet(
        context,
        _content(tile, phrases),
      ).whenComplete(() => _sheetOpen = false),
    );
  }

  /// The window has become a desktop page while a sheet was open: the pane
  /// takes over.
  void _closeSheetOnDesktop() {
    if (!_sheetOpen || !AppLayout.of(context).isDesktop) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _sheetOpen) Navigator.of(context).pop();
    });
  }

  void _mark(ValueNotifier<TileId?> mark, TileId tile, bool on) {
    if (on) {
      mark.value = tile;
    } else if (mark.value == tile) {
      mark.value = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final phrases = Phrases.of(Localizations.localeOf(context).languageCode);
    final layout = AppLayout.of(context);
    return Scaffold(
      // On a wide page the card stands on the app's own colour, with a thin
      // line around it.
      backgroundColor: layout.isWide ? FbColors.background : FbColors.backdrop,
      body: switch (layout) {
        AppLayout.phone => _phoneBody(phrases, layout),
        AppLayout.column => Center(
          child: SizedBox(
            width: maxAppWidth,
            child: _phoneBody(phrases, layout),
          ),
        ),
        AppLayout.desktop => _desktopBody(phrases, layout),
      },
    );
  }

  /// The card, scaled to the room it gets. Nothing but the card itself is in
  /// the boundary that is exported.
  Widget _card(Phrases phrases, AppLayout layout) {
    final data = buildCardData(
      widget.view.result,
      _people,
      phrases,
      sample: widget.view.demo,
    );
    Widget card = ClipRRect(
      borderRadius: BorderRadius.circular(cardCornerRadius),
      child: RepaintBoundary(
        key: _cardKey,
        child: AnimatedBuilder(
          animation: _reveal,
          builder: (context, _) => SummaryCard(
            data: data,
            t: _reveal.value,
            onTileTap: (tile) => _onTile(tile, phrases),
          ),
        ),
      ),
    );
    if (layout.isWide) {
      final selected = layout.isDesktop ? _selected : null;
      card = CardMarks(
        tiles: _tileKeys,
        selected: selected,
        selectable: layout.isDesktop,
        onHover: (tile, on) => _mark(_hovered, tile, on),
        onFocus: (tile, on) => _mark(_focused, tile, on),
        child: Stack(
          children: [
            card,
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: const ValueKey('card-marks'),
                  painter: CardMarksPainter(
                    card: _cardKey,
                    tiles: _tileKeys,
                    selected: selected,
                    hovered: _hovered,
                    focused: _focused,
                    reveal: _reveal,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return AspectRatio(
      aspectRatio: cardCanvasSize.aspectRatio,
      child: FittedBox(child: card),
    );
  }

  VoidCallback? get _onShare => _png == null || _sharing ? null : _share;

  Widget _phoneBody(Phrases phrases, AppLayout layout) {
    final l = AppLocalizations.of(context);
    final safe = MediaQuery.paddingOf(context);
    return Padding(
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
          Expanded(child: Center(child: _card(phrases, layout))),
          const SizedBox(height: 10),
          FbButton(
            key: const ValueKey('result-share'),
            label: l.shareToStory,
            height: 48,
            radius: 16,
            fontSize: 16,
            onPressed: _onShare,
          ),
        ],
      ),
    );
  }

  /// The card as tall as the window allows, and the details pane beside it.
  Widget _desktopBody(Phrases phrases, AppLayout layout) {
    final selected = _selected;
    return LayoutBuilder(
      builder: (context, box) {
        final height = (box.maxHeight - 2 * desktopResultMargin)
            .clamp(minDesktopCardHeight, maxDesktopCardHeight)
            .toDouble();
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: desktopResultMargin,
                ),
                child: SizedBox(
                  height: height,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tab goes through the whole card, then the pane.
                      FocusTraversalGroup(child: _card(phrases, layout)),
                      const SizedBox(width: 40),
                      FocusTraversalGroup(
                        child: SizedBox(
                          width: detailsPaneWidth,
                          child: DetailsPane(
                            selected: selected,
                            content: selected == null
                                ? null
                                : _content(selected, phrases),
                            canShare: Services.of(context).sharer.canShare,
                            onShare: _onShare,
                            onSave: _png == null ? null : _save,
                            onStartOver: () =>
                                Navigator.of(context)
                                    .popUntil((route) => route.isFirst),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
