import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import 'detail_sheet.dart';
import 'result_model.dart';

/// Beside the card on a desktop page: the actions, and under them what a
/// phone shows in the bottom sheet of the selected tile.
class DetailsPane extends StatelessWidget {
  const DetailsPane({
    super.key,
    required this.selected,
    required this.content,
    required this.canShare,
    required this.onShare,
    required this.onSave,
    required this.onStartOver,
  });

  final TileId? selected;

  /// Null until a tile is selected.
  final SheetContent? content;

  /// Null while the image is not ready.
  final VoidCallback? onShare;

  /// Whether the browser can share files; otherwise there is no share button.
  final bool canShare;
  final VoidCallback? onSave;
  final VoidCallback onStartOver;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final content = this.content;
    Widget small(String key, String label, VoidCallback? onPressed) => Expanded(
      child: FbButton(
        key: ValueKey(key),
        label: label,
        outlineColor: FbColors.outline,
        foreground: FbColors.text,
        height: 48,
        radius: 16,
        fontSize: 15,
        weight: FbWeight.bold,
        onPressed: onPressed,
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FbColors.surface,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FbButton(
                  key: const ValueKey('result-save'),
                  label: l.saveImage,
                  height: 52,
                  radius: 16,
                  fontSize: 17,
                  onPressed: onSave,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (canShare) ...[
                      small('result-share', l.share, onShare),
                      const SizedBox(width: 10),
                    ],
                    small('result-start-over', l.startOver, onStartOver),
                  ],
                ),
              ],
            ),
          ),
          const ColoredBox(color: FbColors.outline, child: SizedBox(height: 1)),
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              child: content == null
                  ? _Hint(text: l.paneHint)
                  : SingleChildScrollView(
                      // Every tile's details start at the top.
                      key: ValueKey('pane-${selected?.name}'),
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                      child: DetailContent(content: content),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FbIcon(FbIcons.tap, size: 36, color: FbColors.lime),
            const SizedBox(height: 16),
            Text(
              text,
              key: const ValueKey('pane-hint'),
              textAlign: TextAlign.center,
              style: rubik(17, color: FbColors.textSoft, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
