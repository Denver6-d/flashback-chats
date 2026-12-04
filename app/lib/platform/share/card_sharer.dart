import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// File name of the exported card image.
const String cardFileName = 'flashback.png';

/// Hands the exported card image to the system share sheet (docs/plan.md,
/// section 12, Q15). No app-specific story intent and no Meta app ID.
abstract class CardSharer {
  /// Whether an image can be shared at all. Asked by the website's desktop
  /// layout, which shows its share button only then.
  bool get canShare;

  /// Shares [png] (the 1080x1920 card). Returns false when sharing could not
  /// be opened.
  Future<bool> sharePng(Uint8List png);

  /// Saves [png] as a file. Only the website's desktop layout offers it.
  Future<void> savePng(Uint8List png);
}

/// The system share sheet through `share_plus`: Android share sheet, and
/// `navigator.share` with a download fallback on the web.
class SystemCardSharer implements CardSharer {
  const SystemCardSharer();

  @override
  bool get canShare => true;

  @override
  Future<bool> sharePng(Uint8List png) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(png, mimeType: 'image/png', name: cardFileName),
          ],
          fileNameOverrides: const [cardFileName],
        ),
      );
      return true;
    } on Exception {
      return false;
    }
  }

  /// Android has no button for it: the share sheet can save the image.
  @override
  Future<void> savePng(Uint8List png) => sharePng(png);
}
