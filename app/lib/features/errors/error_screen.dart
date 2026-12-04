import 'package:flashback_core/flashback_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/app_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';

/// The friendly error screens of the designs (10 to 16), plus three for
/// failures the designs do not cover.
enum ErrorKind {
  /// Instagram export in HTML instead of JSON.
  htmlExport,
  group,
  notAChat,
  oneSided,
  calendar,

  /// A part of a split Instagram export is missing.
  missingPart,

  /// The browser cannot run the Web Worker (web milestone).
  unsupportedBrowser,

  /// A chat with no message that can be counted.
  emptyChat,

  /// A password-protected zip.
  protectedZip,

  /// Anything that is not one of the core's typed errors.
  unexpected,
}

/// Which screen a typed core error gets.
ErrorKind errorKindFor(FlashbackErrorCode code) => switch (code) {
  FlashbackErrorCode.groupChat => ErrorKind.group,
  FlashbackErrorCode.oneSidedChat => ErrorKind.oneSided,
  FlashbackErrorCode.nonGregorianCalendar => ErrorKind.calendar,
  FlashbackErrorCode.emptyChat => ErrorKind.emptyChat,
  FlashbackErrorCode.encryptedZip => ErrorKind.protectedZip,
  FlashbackErrorCode.htmlExport => ErrorKind.htmlExport,
  FlashbackErrorCode.missingPart => ErrorKind.missingPart,
  FlashbackErrorCode.notWhatsApp ||
  FlashbackErrorCode.notInstagram ||
  FlashbackErrorCode.corruptZip ||
  FlashbackErrorCode.unsupportedZip ||
  FlashbackErrorCode.noChatInZip ||
  FlashbackErrorCode.ambiguousChatInZip => ErrorKind.notAChat,
};

/// What the screen's buttons do.
enum ErrorAction {
  /// Back to the guide, and open the file picker again.
  pickAgain,

  /// Back to the guide.
  backToGuide,
  openInstagramGuide,
  copyLink,
}

class _ErrorSpec {
  const _ErrorSpec({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    required this.primary,
    required this.primaryAction,
    this.secondary,
    this.secondaryAction,
  });

  final FbIconData icon;
  final Color color;
  final String title;
  final String body;
  final String primary;
  final ErrorAction primaryAction;
  final String? secondary;
  final ErrorAction? secondaryAction;
}

_ErrorSpec _specFor(ErrorKind kind, AppLocalizations l) => switch (kind) {
  ErrorKind.htmlExport => _ErrorSpec(
    icon: FbIcons.fileCode,
    color: FbColors.pink,
    title: l.errHtmlTitle,
    body: l.errHtmlBody,
    primary: l.errOpenInstagramGuide,
    primaryAction: ErrorAction.openInstagramGuide,
    secondary: l.errPickAnotherFile,
    secondaryAction: ErrorAction.pickAgain,
  ),
  ErrorKind.group => _ErrorSpec(
    icon: FbIcons.group,
    color: FbColors.violetLight,
    title: l.errGroupTitle,
    body: l.errGroupBody,
    primary: l.errPickAnotherChat,
    primaryAction: ErrorAction.backToGuide,
  ),
  ErrorKind.notAChat => _ErrorSpec(
    icon: FbIcons.fileQuestion,
    color: FbColors.pink,
    title: l.errNotChatTitle,
    body: l.errNotChatBody,
    primary: l.errPickAnotherFile,
    primaryAction: ErrorAction.pickAgain,
    secondary: l.errOpenGuide,
    secondaryAction: ErrorAction.backToGuide,
  ),
  ErrorKind.oneSided => _ErrorSpec(
    icon: FbIcons.person,
    color: FbColors.lime,
    title: l.errOneSidedTitle,
    body: l.errOneSidedBody,
    primary: l.errPickAnotherChat,
    primaryAction: ErrorAction.backToGuide,
  ),
  ErrorKind.calendar => _ErrorSpec(
    icon: FbIcons.calendar,
    color: FbColors.lime,
    title: l.errCalendarTitle,
    body: l.errCalendarBody,
    primary: l.errCalendarOk,
    primaryAction: ErrorAction.backToGuide,
  ),
  ErrorKind.missingPart => _ErrorSpec(
    icon: FbIcons.puzzle,
    color: FbColors.violetLight,
    title: l.errMissingPartTitle,
    body: l.errMissingPartBody,
    primary: l.errPickAllParts,
    primaryAction: ErrorAction.pickAgain,
  ),
  ErrorKind.unsupportedBrowser => _ErrorSpec(
    icon: FbIcons.globe,
    color: FbColors.pink,
    title: l.errBrowserTitle,
    body: l.errBrowserBody,
    primary: l.errCopyLink,
    primaryAction: ErrorAction.copyLink,
  ),
  ErrorKind.emptyChat => _ErrorSpec(
    icon: FbIcons.fileQuestion,
    color: FbColors.violetLight,
    title: l.errEmptyTitle,
    body: l.errEmptyBody,
    primary: l.errPickAnotherChat,
    primaryAction: ErrorAction.backToGuide,
  ),
  ErrorKind.protectedZip => _ErrorSpec(
    icon: FbIcons.lock,
    color: FbColors.pink,
    title: l.errProtectedTitle,
    body: l.errProtectedBody,
    primary: l.errPickAnotherFile,
    primaryAction: ErrorAction.pickAgain,
  ),
  ErrorKind.unexpected => _ErrorSpec(
    icon: FbIcons.warning,
    color: FbColors.pink,
    title: l.errUnexpectedTitle,
    body: l.errUnexpectedBody,
    primary: l.errPickAnotherFile,
    primaryAction: ErrorAction.pickAgain,
  ),
};

/// A friendly, full-screen explanation of why a file cannot be used, with
/// one or two ways forward.
class ErrorScreen extends StatelessWidget {
  const ErrorScreen({super.key, required this.kind, required this.onAction});

  final ErrorKind kind;
  final void Function(ErrorAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final spec = _specFor(kind, AppLocalizations.of(context));
    return FbPage(
      top: 56,
      bottom: 32,
      children: [
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: FbWordmark(size: 20),
        ),
        SizedBox(height: AppLayout.of(context).isDesktop ? 48 : 94),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: FbColors.surface,
              borderRadius: BorderRadius.circular(30),
            ),
            child: SizedBox(
              width: 96,
              height: 96,
              child: Center(
                child: FbIcon(spec.icon, size: 48, color: spec.color),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          spec.title,
          key: ValueKey('error-${kind.name}'),
          style: rubik(30, weight: FbWeight.black, height: 1.25),
        ),
        const SizedBox(height: 22),
        Text(
          spec.body,
          style: rubik(17, color: FbColors.textSoft, height: 1.75),
        ),
        const SizedBox(height: 22),
        const Spacer(),
        FbButton(
          key: const ValueKey('error-primary'),
          label: spec.primary,
          onPressed: () => onAction(spec.primaryAction),
        ),
        if (spec.secondary != null) ...[
          const SizedBox(height: 14),
          FbButton(
            key: const ValueKey('error-secondary'),
            label: spec.secondary!,
            outlineColor: FbColors.outline,
            foreground: FbColors.text,
            height: 52,
            fontSize: 16,
            weight: FbWeight.bold,
            onPressed: () => onAction(spec.secondaryAction!),
          ),
        ],
      ],
    );
  }
}
