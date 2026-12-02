import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../../widgets/guide_widgets.dart';

/// Which phone the export steps are shown for.
enum GuidePhone { android, iphone }

/// How to export a chat from WhatsApp, then pick the file.
class WhatsAppGuideScreen extends StatefulWidget {
  const WhatsAppGuideScreen({super.key, required this.onPickFile});

  /// Starts picking and the rest of the flow. The button shows a busy state
  /// until the returned future completes.
  final Future<void> Function(BuildContext context) onPickFile;

  @override
  State<WhatsAppGuideScreen> createState() => _WhatsAppGuideScreenState();
}

class _WhatsAppGuideScreenState extends State<WhatsAppGuideScreen> {
  GuidePhone _phone = defaultTargetPlatform == TargetPlatform.iOS
      ? GuidePhone.iphone
      : GuidePhone.android;
  bool _busy = false;

  Future<void> _pick() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPickFile(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final steps = _phone == GuidePhone.android
        ? [
            GuideStep(number: 1, text: l.waAndroid1, compact: true),
            GuideStep(
              number: 2,
              text: l.waAndroid2,
              note: l.waAndroid2Note,
              highlight: true,
              compact: true,
            ),
            GuideStep(
              number: 3,
              text: l.waAndroid3,
              note: l.waNoMediaNote,
              compact: true,
            ),
            GuideStep(number: 4, text: l.waAndroid4, compact: true),
          ]
        : [
            GuideStep(number: 1, text: l.waIphone1, compact: true),
            GuideStep(
              number: 2,
              text: l.waIphone2,
              note: l.waIphone2Note,
              highlight: true,
              compact: true,
            ),
            GuideStep(
              number: 3,
              text: l.waIphone3,
              note: l.waNoMediaNote,
              compact: true,
            ),
            GuideStep(number: 4, text: l.waIphone4, compact: true),
          ];

    return FbPage(
      gap: 16,
      children: [
        const FbBackButton(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.waGuideTitle, style: rubik(32, weight: FbWeight.black)),
            const SizedBox(height: 4),
            Text(
              l.waGuideSub,
              style: rubik(15, color: FbColors.muted, height: 1.5),
            ),
          ],
        ),
        FbSegmented<GuidePhone>(
          values: GuidePhone.values,
          labels: [l.android, l.iphone],
          selected: _phone,
          semanticLabel: l.phoneType,
          onChanged: (phone) => setState(() => _phone = phone),
        ),
        Column(
          children: [
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              steps[i],
            ],
          ],
        ),
        FbNote(
          boxed: true,
          fontSize: 13,
          icon: const FbIcon(
            FbIcons.info,
            size: 18,
            color: FbColors.violetLight,
          ),
          text: l.waPrivacyHint,
        ),
        const Spacer(),
        FbButton(
          key: const ValueKey('wa-pick'),
          label: l.pickFile,
          onPressed: _busy ? null : _pick,
          leading: const FbIcon(
            FbIcons.upload,
            size: 20,
            color: FbColors.background,
          ),
        ),
      ],
    );
  }
}
