import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/services.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../../widgets/guide_widgets.dart';
import '../../widgets/preparing_button.dart';
import '../flow/chat_flow.dart';

/// Meta Accounts Center, "Export your information" (docs/plan.md, 7.5).
/// The deep link is tried first; the entry point is the fallback.
final Uri instagramExportUrl = Uri.parse(
  'https://accountscenter.instagram.com/info_and_permissions/dyi/',
);
final Uri instagramAccountsCenterUrl = Uri.parse(
  'https://accountscenter.instagram.com/',
);

/// How to request the Instagram export, then pick the file or files.
class InstagramGuideScreen extends StatefulWidget {
  const InstagramGuideScreen({super.key, required this.onPickFiles});

  /// Starts picking and the rest of the flow. The progress of opening the
  /// export is shown inside the pick button.
  final Future<void> Function(BuildContext context, InspectProgress progress)
  onPickFiles;

  @override
  State<InstagramGuideScreen> createState() => _InstagramGuideScreenState();
}

class _InstagramGuideScreenState extends State<InstagramGuideScreen> {
  final InspectProgress _inspect = InspectProgress();
  bool _picking = false;

  @override
  void dispose() {
    // Leaving the guide stops an export that is still being opened.
    _inspect.close();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_picking || _inspect.isBusy) return;
    setState(() => _picking = true);
    try {
      await widget.onPickFiles(context, _inspect);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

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
            GuideStep(number: 3, text: l.igStep3, note: l.igStep3Note),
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
        ValueListenableBuilder<double?>(
          valueListenable: _inspect.value,
          builder: (context, fraction, _) => fraction == null
              ? FbButton(
                  key: const ValueKey('ig-pick'),
                  label: l.igPickFile,
                  outlineColor: FbColors.text,
                  foreground: FbColors.text,
                  height: 56,
                  fontSize: 17,
                  weight: FbWeight.bold,
                  onPressed: _picking ? null : _pick,
                )
              : PreparingButton(
                  keyPrefix: 'ig',
                  label: l.preparingFile,
                  fraction: fraction,
                  height: 56,
                ),
        ),
      ],
    );
  }
}
