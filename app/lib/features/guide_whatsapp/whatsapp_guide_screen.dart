import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../../widgets/guide_widgets.dart';
import '../../platform/picker/source_picker.dart';
import '../flow/chat_flow.dart';

/// Which phone the export steps are shown for.
enum GuidePhone { android, iphone }

/// How to export a chat from WhatsApp, then pick the file.
class WhatsAppGuideScreen extends StatefulWidget {
  const WhatsAppGuideScreen({
    super.key,
    required this.onPickFile,
    this.sharedFile,
    this.onSharedFile,
  });

  /// Starts picking and the rest of the flow. The inspection's progress is
  /// shown inside the pick button through the given [InspectProgress].
  final Future<void> Function(BuildContext context, InspectProgress progress)
  onPickFile;

  /// A file shared with the app: it is inspected as soon as the guide opens,
  /// exactly like a picked file.
  final PickedFile? sharedFile;
  final Future<void> Function(
    BuildContext context,
    PickedFile file,
    InspectProgress progress,
  )?
  onSharedFile;

  @override
  State<WhatsAppGuideScreen> createState() => _WhatsAppGuideScreenState();
}

class _WhatsAppGuideScreenState extends State<WhatsAppGuideScreen> {
  GuidePhone _phone = defaultTargetPlatform == TargetPlatform.iOS
      ? GuidePhone.iphone
      : GuidePhone.android;
  final InspectProgress _inspect = InspectProgress();
  bool _picking = false;

  Future<void> _pick() async {
    if (_picking || _inspect.isBusy) return;
    setState(() => _picking = true);
    try {
      await widget.onPickFile(context, _inspect);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final shared = widget.sharedFile;
    final onShared = widget.onSharedFile;
    if (shared != null && onShared != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onShared(context, shared, _inspect);
      });
    }
  }

  @override
  void dispose() {
    // Leaving the guide stops an inspection that is still running.
    _inspect.close();
    super.dispose();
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
        ValueListenableBuilder<double?>(
          valueListenable: _inspect.value,
          builder: (context, fraction, _) => fraction == null
              ? FbButton(
                  key: const ValueKey('wa-pick'),
                  label: l.pickFile,
                  onPressed: _picking ? null : _pick,
                  leading: const FbIcon(
                    FbIcons.upload,
                    size: 20,
                    color: FbColors.background,
                  ),
                )
              : _PreparingButton(label: l.preparingFile, fraction: fraction),
        ),
      ],
    );
  }
}

/// The pick button while the picked file is inspected: the same size and
/// place, filled from the start side as the work progresses.
class _PreparingButton extends StatelessWidget {
  const _PreparingButton({required this.label, required this.fraction});

  final String label;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final percent = (fraction * 100).floor();
    return Semantics(
      key: const ValueKey('wa-preparing'),
      label: label,
      value: '$percent%',
      liveRegion: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 58,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: FbColors.surface),
              FractionallySizedBox(
                key: const ValueKey('wa-preparing-bar'),
                alignment: AlignmentDirectional.centerStart,
                widthFactor: fraction.clamp(0.0, 1.0).toDouble(),
                child: const ColoredBox(color: Color(0x66C8F560)),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: rubik(17, weight: FbWeight.bold)),
                    const SizedBox(width: 8),
                    Text(
                      '$percent%',
                      key: const ValueKey('wa-preparing-percent'),
                      textDirection: TextDirection.ltr,
                      style: rubik(15, color: FbColors.textSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
