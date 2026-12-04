import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'card_sharer.dart';

/// Shares the card image on the web (docs/plan.md, section 12).
///
/// - Where the browser can share files (`navigator.canShare({files})`, for
///   example Safari on iPhone over https), the system share sheet opens.
/// - Otherwise the PNG is downloaded.
///
/// The share call happens while the tap is still being handled (browsers
/// require a user gesture); the PNG was rendered before the tap.
class WebCardSharer implements CardSharer {
  /// Asked once, with a file like the real one.
  @override
  late final bool canShare = _canShare(_shareData(_file(Uint8List(1))));

  web.ShareData _shareData(web.File file) => web.ShareData(files: [file].toJS);

  bool _canShare(web.ShareData data) {
    final navigator = web.window.navigator;
    return (navigator as JSObject).has('canShare') && navigator.canShare(data);
  }

  @override
  Future<bool> sharePng(Uint8List png) async {
    final file = _file(png);
    final navigator = web.window.navigator;
    final data = _shareData(file);
    if (_canShare(data)) {
      try {
        await navigator.share(data).toDart;
        return true;
      } catch (e) {
        // The user closed the share sheet: nothing else to do.
        if ('$e'.contains('AbortError')) return true;
        // Sharing was refused (for example the tap expired): download.
      }
    }
    _download(file);
    return true;
  }

  @override
  Future<void> savePng(Uint8List png) async => _download(_file(png));

  web.File _file(Uint8List png) => web.File(
    [png.toJS].toJS,
    cardFileName,
    web.FilePropertyBag(type: 'image/png'),
  );

  void _download(web.Blob blob) {
    final url = web.URL.createObjectURL(blob);
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = cardFileName;
    anchor.style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    // The URL lives in this page only; free it once the download started.
    Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  }
}
