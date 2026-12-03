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

  /// The parts of an Instagram export.
  static const String acceptZip = '.zip,application/zip';

  @override
  Future<PickedFile?> pickChatFile() async {
    final files = await _pick(accept, multiple: false);
    return files.isEmpty ? null : files.first;
  }

  @override
  Future<List<PickedFile>> pickZipFiles({void Function()? onPreparing}) =>
      _pick(acceptZip, multiple: true);

  Future<List<PickedFile>> _pick(String accept, {required bool multiple}) {
    final done = Completer<List<PickedFile>>();
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..multiple = multiple
      ..accept = accept;
    input.style.display = 'none';
    web.document.body?.append(input);

    void finish(List<PickedFile> files) {
      if (!done.isCompleted) done.complete(files);
      input.remove();
    }

    input.onchange = ((web.Event _) {
      final files = input.files;
      finish([
        for (var i = 0; i < (files?.length ?? 0); i++)
          if (files!.item(i) case final file?)
            PickedFile(name: file.name, handle: file),
      ]);
    }).toJS;
    // Closing the picker without a file (Safari 16.4+, Chrome 113+).
    input.addEventListener('cancel', ((web.Event _) => finish(const [])).toJS);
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
