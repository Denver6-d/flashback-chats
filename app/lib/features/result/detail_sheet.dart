import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/user_text.dart';
import '../../widgets/app_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../../widgets/phone_column.dart';
import 'result_model.dart';

/// Opens the bottom sheet of one tile.
Future<void> showDetailSheet(BuildContext context, SheetContent content) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // In the middle of a wider page, the sheet is as wide as the column.
    constraints: AppLayout.of(context).isWide
        ? const BoxConstraints(maxWidth: maxAppWidth)
        : null,
    backgroundColor: const Color(0x00000000),
    barrierColor: const Color(0xB805040C),
    builder: (context) => DetailSheet(content: content),
  );
}

/// A tile's details: title, headline, one bar per person and the sentences
/// from the phrase builders.
class DetailSheet extends StatelessWidget {
  const DetailSheet({super.key, required this.content});

  final SheetContent content;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.85),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: FbColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 14, 24, 28 + media.padding.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: FbColors.outline,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: const SizedBox(width: 44, height: 5),
                ),
              ),
              const SizedBox(height: 14),
              DetailContent(
                content: content,
                trailing: Semantics(
                  button: true,
                  label: l.close,
                  child: FbPressable(
                    key: const ValueKey('sheet-close'),
                    color: FbColors.background,
                    radius: 14,
                    onTap: () => Navigator.of(context).pop(),
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: FbIcon(
                          FbIcons.close,
                          size: 18,
                          color: FbColors.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a tile's details are: the same in the bottom sheet of a phone and in
/// the pane of a desktop page.
class DetailContent extends StatelessWidget {
  const DetailContent({super.key, required this.content, this.trailing});

  final SheetContent content;

  /// Beside the title.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  userSentence(
                    content.title,
                    key: const ValueKey('sheet-title'),
                    style: rubik(13, color: FbColors.muted),
                  ),
                  const SizedBox(height: 2),
                  userSentence(
                    content.headline,
                    key: const ValueKey('sheet-headline'),
                    style: rubik(26, weight: FbWeight.black),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
        for (var i = 0; i < content.rows.length; i++) ...[
          const SizedBox(height: 14),
          _RowBar(row: content.rows[i], index: i),
        ],
        for (var i = 0; i < content.notes.length; i++) ...[
          SizedBox(height: i == 0 ? 14 : 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: FbColors.background,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: userSentence(
                content.notes[i],
                key: ValueKey('sheet-note-$i'),
                style: rubik(15, color: FbColors.textSoft, height: 1.7),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RowBar extends StatelessWidget {
  const _RowBar({required this.row, required this.index});

  final SheetRow row;
  final int index;

  @override
  Widget build(BuildContext context) {
    final style = rubik(16, weight: FbWeight.bold);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: userTextStyle(row.name, style),
              ),
            ),
            const SizedBox(width: 12),
            Text(row.value, key: ValueKey('sheet-value-$index'), style: style),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: ColoredBox(
              color: FbColors.background,
              child: FractionallySizedBox(
                key: ValueKey('sheet-bar-$index'),
                alignment: AlignmentDirectional.centerStart,
                widthFactor: row.fraction.clamp(0.0, 1.0).toDouble(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: row.color,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
        for (var i = 0; i < row.details.length; i++) ...[
          SizedBox(height: i == 0 ? 8 : 2),
          userSentence(
            row.details[i],
            key: ValueKey('sheet-detail-$index-$i'),
            style: rubik(13, color: FbColors.textSoft, height: 1.5),
          ),
        ],
      ],
    );
  }
}
