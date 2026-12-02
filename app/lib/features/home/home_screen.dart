import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';

/// Home: pick the source. Instagram is listed first, then WhatsApp.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onInstagram,
    required this.onWhatsApp,
  });

  final VoidCallback onInstagram;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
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
            const _LanguageToggle(),
          ],
        ),
        const SizedBox(height: 6),
        Text(l.homeTagline, style: rubik(16, color: FbColors.muted)),
        const SizedBox(height: 40),
        Text(l.homeQuestion, style: rubik(22, weight: FbWeight.bold)),
        const SizedBox(height: 28),
        _SourceCard(
          key: const ValueKey('home-instagram'),
          title: l.instagram,
          subtitle: l.homeInstagramSub,
          color: FbColors.pink,
          foreground: FbColors.onPink,
          icon: FbIcons.instagram,
          onTap: onInstagram,
        ),
        const SizedBox(height: 14),
        _SourceCard(
          key: const ValueKey('home-whatsapp'),
          title: l.whatsapp,
          subtitle: l.homeWhatsappSub,
          color: FbColors.lime,
          foreground: FbColors.background,
          icon: FbIcons.whatsapp,
          onTap: onWhatsApp,
        ),
        const SizedBox(height: 28),
        const Spacer(),
        DecoratedBox(
          decoration: BoxDecoration(
            color: FbColors.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                const FbIcon(
                  FbIcons.lock,
                  size: 22,
                  color: FbColors.violetLight,
                ),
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
        ),
      ],
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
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
    return Semantics(
      button: true,
      child: FbPressable(
        color: color,
        radius: 28,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 120),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: foreground,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: Center(
                      child: FbIcon(icon, size: 28, color: color),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: rubik(
                          24,
                          weight: FbWeight.black,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: rubik(
                          14,
                          weight: FbWeight.medium,
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small pill that switches between Arabic and English.
class _LanguageToggle extends StatelessWidget {
  const _LanguageToggle();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FbPressable(
      key: const ValueKey('language-toggle'),
      radius: 14,
      border: const BorderSide(color: FbColors.outline),
      onTap: () => AppLocale.of(context).toggle(Localizations.localeOf(context)),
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
