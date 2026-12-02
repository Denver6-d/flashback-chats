/// A chat export the user picked or shared.
///
/// - Android: [path] points at the app's private cache copy (made by the
///   system picker or the share receiver), deleted as soon as the chat text
///   is in memory.
/// - Web: [handle] is the browser's `File`. It is passed by reference to the
///   analysis worker; the page never reads its bytes. [path] is empty.
class PickedFile {
  const PickedFile({required this.name, this.path = '', this.handle});

  final String name;
  final String path;

  /// The browser `File` (a JS object) on the web; null elsewhere.
  final Object? handle;
}

/// The picker could not hand the file over.
class PickerException implements Exception {
  const PickerException([this.detail]);
  final String? detail;

  @override
  String toString() => 'PickerException(${detail ?? ''})';
}

/// Lets the user choose one exported chat file (`.zip` or `.txt`).
///
/// Android uses the system file picker, which needs no storage permission.
/// The web picker arrives with the web milestone (M3).
abstract class SourcePicker {
  /// False where picking is not available yet.
  bool get isSupported;

  /// Opens the system picker. Returns null when the user cancels.
  Future<PickedFile?> pickChatFile();

  /// Deletes the cache copy of [file], if there is one. Never deletes the
  /// user's own file.
  Future<void> discard(PickedFile file);

  /// Deletes cache copies left behind by an earlier run (called at startup).
  Future<void> clearLeftovers();
}
