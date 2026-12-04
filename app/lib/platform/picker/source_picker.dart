import 'dart:typed_data';

/// A chat export the user picked or shared.
///
/// - Android: [path] points at the app's private cache copy (made by the
///   system picker or the share receiver), deleted as soon as the chat text
///   is in memory.
/// - Web: [handle] is the browser's `File`. It is passed by reference to the
///   analysis worker; the page never reads its bytes. [path] is empty.
/// - A sample chat that ships with the app: [bytes] is the file itself, and
///   it takes the same way through the analysis as a picked one.
class PickedFile {
  const PickedFile({
    required this.name,
    this.path = '',
    this.handle,
    this.bytes,
  });

  final String name;
  final String path;

  /// The browser `File` (a JS object) on the web; null elsewhere.
  final Object? handle;

  /// The whole file, for a bundled sample; null for a picked file.
  final Uint8List? bytes;
}

/// The picker could not hand the file over.
class PickerException implements Exception {
  const PickerException([this.detail]);
  final String? detail;

  @override
  String toString() => 'PickerException(${detail ?? ''})';
}

/// Lets the user choose an exported chat: one file for WhatsApp (`.zip` or
/// `.txt`), one or more `.zip` parts for Instagram.
///
/// Android uses the system file picker, which needs no storage permission.
abstract class SourcePicker {
  /// False where picking is not available yet.
  bool get isSupported;

  /// Opens the system picker. Returns null when the user cancels.
  Future<PickedFile?> pickChatFile();

  /// Opens the system picker for one or more `.zip` files. Empty when the user
  /// cancels. [onPreparing] is called when files were chosen but are not ready
  /// yet: Android copies them into the app's cache first.
  Future<List<PickedFile>> pickZipFiles({void Function()? onPreparing});

  /// Deletes the cache copy of [file], if there is one. Never deletes the
  /// user's own file.
  Future<void> discard(PickedFile file);

  /// Deletes cache copies left behind by an earlier run (called at startup).
  Future<void> clearLeftovers();
}
