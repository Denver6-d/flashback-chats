import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'source_picker.dart';

/// The browser's own file picker: an `<input type="file">`. The picked `File`
/// is handed on by reference; its bytes are only ever read by the analysis
/// worker. On iPhone it opens the Files app.
class WebFilePicker implements SourcePicker {
  const WebFilePicker();

  /// Extensions and types of a WhatsApp export (`.zip` from both phones, or a
  /// bare `.txt`).
  static const String accept = '.zip,.txt,application/zip,text/plain';

  @override
  bool get isSupported => true;

  @override
  Future<PickedFile?> pickChatFile() {
    final done = Completer<PickedFile?>();
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = accept;
    input.style.display = 'none';
    web.document.body?.append(input);

    void finish(PickedFile? file) {
      if (!done.isCompleted) done.complete(file);
      input.remove();
    }

    input.onchange = ((web.Event _) {
      final files = input.files;
      final file = files != null && files.length > 0 ? files.item(0) : null;
      finish(file == null ? null : PickedFile(name: file.name, handle: file));
    }).toJS;
    // Closing the picker without a file (Safari 16.4+, Chrome 113+).
    input.addEventListener('cancel', ((web.Event _) => finish(null)).toJS);
    // Must run while the tap is still being handled: browsers only open a
    // file picker in response to a user gesture.
    input.click();
    return done.future;
  }

  /// Nothing to delete: the browser made no copy.
  @override
  Future<void> discard(PickedFile file) async {}

  @override
  Future<void> clearLeftovers() async {}
}
