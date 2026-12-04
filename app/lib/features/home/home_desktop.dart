import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';
import '../demo/demo_chat.dart';
import 'home_widgets.dart';

/// The widest the desktop home gets.
const double desktopHomeWidth = 1120;

/// The home of a desktop page: what the app is on one side, the two sources
/// on the other, and the language switch in the top corner.
class HomeDesktop extends StatelessWidget {
  const HomeDesktop({
    super.key,
    required this.onInstagram,
    required this.onWhatsApp,
    this.onDemo,
  });

  final VoidCallback onInstagram;
  final VoidCallback onWhatsApp;

  /// Opens a sample chat; null leaves the samples out.
  final ValueChanged<DemoChat>? onDemo;

  static const double _margin = 40;

  /// The strip with the language switch.
  static const double _top = 84;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final samples = onDemo;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(
                  height: _top,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: _margin),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: SizedBox(height: 44, child: LanguageToggle()),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _margin),
                  child: ConstrainedBox(
                    key: const ValueKey('home-content'),
                    constraints: const BoxConstraints(
                      maxWidth: desktopHomeWidth,
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: _Brand(key: ValueKey('home-brand')),
                        ),
                        const SizedBox(width: 72),
                        Expanded(
                          child: Column(
                            key: const ValueKey('home-sources'),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l.homeQuestion,
                                style: rubik(26, weight: FbWeight.bold),
                              ),
                              const SizedBox(height: 24),
                              HomeSourceCard(
                                key: const ValueKey('home-instagram'),
                                title: l.instagram,
                                subtitle: l.homeInstagramSub,
                                color: FbColors.pink,
                                foreground: FbColors.onPink,
                                icon: FbIcons.instagram,
                                onTap: onInstagram,
                              ),
                              const SizedBox(height: 20),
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
                                const SizedBox(height: 24),
                                HomeSamples(onDemo: samples),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // As tall as the top strip, so that the content is exactly in
                // the middle; less where the window is short.
                SizedBox(height: box.maxHeight >= 720 ? _top : 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final steps = [l.homeHow1, l.homeHow2, l.homeHow3];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: FbWordmark(size: 88, letterSpacing: -2),
        ),
        const SizedBox(height: 18),
        Text(l.homeTagline, style: rubik(24, weight: FbWeight.medium)),
        const SizedBox(height: 8),
        Text(
          l.homeExplain,
          style: rubik(17, color: FbColors.muted, height: 1.5),
        ),
        const SizedBox(height: 32),
        Text(
          l.homeHowTitle,
          style: rubik(15, weight: FbWeight.bold, color: FbColors.textSoft),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Row(
            key: ValueKey('home-step-${i + 1}'),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: FbColors.violetLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Center(
                    child: Text(
                      '${i + 1}',
                      style: rubik(
                        18,
                        weight: FbWeight.black,
                        color: FbColors.background,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  steps[i],
                  style: rubik(17, weight: FbWeight.medium),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 32),
        const HomePrivacyNote(),
      ],
    );
  }
}
