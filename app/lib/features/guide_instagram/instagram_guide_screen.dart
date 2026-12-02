import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/services.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../../widgets/guide_widgets.dart';

/// Meta Accounts Center, "Download your information" (docs/plan.md, 7.5).
/// The deep link is tried first; the entry point is the fallback.
final Uri instagramExportUrl = Uri.parse(
  'https://accountscenter.instagram.com/info_and_permissions/dyi/',
);
final Uri instagramAccountsCenterUrl = Uri.parse(
  'https://accountscenter.instagram.com/',
);

/// How to request the Instagram export. Static until the Instagram
/// milestone (M4): the "file arrived" button only shows a short notice.
class InstagramGuideScreen extends StatelessWidget {
  const InstagramGuideScreen({super.key});

  Future<void> _openExportPage(BuildContext context) async {
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).igOpenFailed;
    final opened =
        await services.openUrl(instagramExportUrl) ||
        await services.openUrl(instagramAccountsCenterUrl);
    if (!opened) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FbPage(
      gap: 20,
      children: [
        const FbBackButton(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.igGuideTitle, style: rubik(32, weight: FbWeight.black)),
            const SizedBox(height: 6),
            Text(
              l.igGuideSub,
              style: rubik(15, color: FbColors.muted, height: 1.6),
            ),
          ],
        ),
        FbButton(
          key: const ValueKey('ig-open-export'),
          label: l.igOpenExport,
          color: FbColors.pink,
          foreground: FbColors.onPink,
          height: 60,
          weight: FbWeight.bold,
          trailing: const FbIcon(
            FbIcons.external,
            size: 20,
            color: FbColors.onPink,
          ),
          onPressed: () => _openExportPage(context),
        ),
        Text(l.igChooseThree, style: rubik(14, color: FbColors.muted)),
        Column(
          children: [
            GuideStep(number: 1, text: l.igStep1),
            const SizedBox(height: 10),
            GuideStep(
              number: 2,
              text: l.igStep2,
              note: l.igStep2Note,
              highlight: true,
            ),
            const SizedBox(height: 10),
            GuideStep(number: 3, text: l.igStep3),
          ],
        ),
        FbNote(
          icon: const FbIcon(
            FbIcons.clock,
            size: 20,
            color: FbColors.violetLight,
          ),
          text: l.igWait,
        ),
        const Spacer(),
        FbButton(
          key: const ValueKey('ig-pick'),
          label: l.igPickFile,
          outlineColor: FbColors.text,
          foreground: FbColors.text,
          height: 56,
          fontSize: 17,
          weight: FbWeight.bold,
          onPressed: () {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(l.comingSoon)));
          },
        ),
      ],
    );
  }
}
