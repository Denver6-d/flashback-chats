import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/app_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../demo/demo_chat.dart';
import 'home_desktop.dart';
import 'home_widgets.dart';

/// Home: pick the source. Instagram is listed first, then WhatsApp.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onInstagram,
    required this.onWhatsApp,
    this.onDemo,
  });

  final VoidCallback onInstagram;
  final VoidCallback onWhatsApp;

  /// Opens a sample chat; null leaves the samples out.
  final ValueChanged<DemoChat>? onDemo;

  @override
  Widget build(BuildContext context) {
    if (AppLayout.of(context).isDesktop) {
      return HomeDesktop(
        onInstagram: onInstagram,
        onWhatsApp: onWhatsApp,
        onDemo: onDemo,
      );
    }
    final samples = onDemo;
    final l = AppLocalizations.of(context);
    return FbPage(
      top: 56,
      bottom: 32,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: const FbWordmark(size: 56, letterSpacing: -1),
              ),
            ),
            const SizedBox(width: 12),
            const LanguageToggle(),
          ],
        ),
        const SizedBox(height: 6),
        Text(l.homeTagline, style: rubik(16, color: FbColors.muted)),
        const SizedBox(height: 40),
        Text(l.homeQuestion, style: rubik(22, weight: FbWeight.bold)),
        const SizedBox(height: 28),
        HomeSourceCard(
          key: const ValueKey('home-instagram'),
          title: l.instagram,
          subtitle: l.homeInstagramSub,
          color: FbColors.pink,
          foreground: FbColors.onPink,
          icon: FbIcons.instagram,
          onTap: onInstagram,
        ),
        const SizedBox(height: 14),
        HomeSourceCard(
          key: const ValueKey('home-whatsapp'),
          title: l.whatsapp,
          subtitle: l.homeWhatsappSub,
          color: FbColors.lime,
          foreground: FbColors.background,
          icon: FbIcons.whatsapp,
          onTap: onWhatsApp,
        ),
        if (samples != null) ...[
          const SizedBox(height: 20),
          HomeSamples(onDemo: samples),
        ],
        const SizedBox(height: 28),
        const Spacer(),
        const HomePrivacyNote(),
      ],
    );
  }
}
