import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/app_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../demo/demo_chat.dart';

/// A source to pick a chat from; it opens that source's export guide.
class HomeSourceCard extends StatelessWidget {
  const HomeSourceCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.foreground,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color color;
  final Color foreground;
  final FbIconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Larger on a desktop page, with an arrow to the guide it opens.
    final desktop = AppLayout.of(context).isDesktop;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final badge = desktop ? 84.0 : 56.0;
    return Semantics(
      button: true,
      child: FbPressable(
        color: color,
        radius: desktop ? 32 : 28,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: desktop ? 176 : 120),
          child: Padding(
            padding: EdgeInsets.all(desktop ? 30 : 22),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: foreground,
                    borderRadius: BorderRadius.circular(desktop ? 26 : 18),
                  ),
                  child: SizedBox(
                    width: badge,
                    height: badge,
                    child: Center(
                      child: FbIcon(icon, size: badge / 2, color: color),
                    ),
                  ),
                ),
                SizedBox(width: desktop ? 24 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: rubik(
                          desktop ? 34 : 24,
                          weight: FbWeight.black,
                          color: foreground,
                        ),
                      ),
                      SizedBox(height: desktop ? 6 : 4),
                      Text(
                        subtitle,
                        style: rubik(
                          desktop ? 16 : 14,
                          weight: FbWeight.medium,
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ),
                if (desktop) ...[
                  const SizedBox(width: 16),
                  FbIcon(FbIcons.arrow, size: 28, color: foreground, flip: ltr),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// For a visitor without an export of their own: two sample chats, Instagram
/// first. A chip opens its sample straight away.
class HomeSamples extends StatelessWidget {
  const HomeSamples({super.key, required this.onDemo});

  final ValueChanged<DemoChat> onDemo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final desktop = AppLayout.of(context).isDesktop;
    Widget chip(DemoChat demo, String label, Color color) => Semantics(
      button: true,
      child: FbPressable(
        key: ValueKey('home-demo-${demo.name}'),
        radius: 14,
        border: const BorderSide(color: FbColors.outline),
        onTap: () => onDemo(demo),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox(width: 8, height: 8),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: rubik(
                      desktop ? 15 : 14,
                      weight: FbWeight.medium,
                      color: FbColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      key: const ValueKey('home-samples'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.homeNoFile,
          style: rubik(desktop ? 15 : 14, color: FbColors.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            chip(DemoChat.instagram, l.demoInstagram, FbColors.pink),
            chip(DemoChat.whatsapp, l.demoWhatsapp, FbColors.lime),
          ],
        ),
      ],
    );
  }
}

/// Small pill that switches between Arabic and English.
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FbPressable(
      key: const ValueKey('language-toggle'),
      radius: 14,
      border: const BorderSide(color: FbColors.outline),
      onTap: () =>
          AppLocale.of(context).toggle(Localizations.localeOf(context)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            child: Text(
              l.otherLanguage,
              style: rubik(
                14,
                weight: FbWeight.medium,
                color: FbColors.textSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the analysis happens, with the lock.
class HomePrivacyNote extends StatelessWidget {
  const HomePrivacyNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FbColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            const FbIcon(FbIcons.lock, size: 22, color: FbColors.violetLight),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l.homePrivacy,
                style: rubik(14, color: FbColors.textSoft, height: 1.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
