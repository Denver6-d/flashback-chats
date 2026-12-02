/// A chat export the user picked. On Android [path] points at the system
/// picker's private cache copy, which the app deletes as soon as the chat
/// text is in memory.
class PickedFile {
  const PickedFile({required this.name, required this.path});

  final String name;
  final String path;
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
