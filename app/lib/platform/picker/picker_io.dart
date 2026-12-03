import 'dart:io';

import 'package:file_picker/file_picker.dart';

import 'source_picker.dart';

/// True when [path] is a copy the app made inside its own cache: by the
/// Android picker (`<cache>/file_picker/…`) or by the share receiver
/// (`<cache>/shared_import/…`). Only such copies are ever deleted: on desktop
/// the picker returns the user's original file.
bool isPickerCacheCopy(String path, {required bool android}) {
  if (!android) return false;
  final normalized = path.replaceAll(r'\', '/');
  return normalized.contains('/cache/file_picker/') ||
      normalized.contains('/cache/shared_import/');
}

/// The system file picker (Android; also desktop during development).
class FilePickerSource implements SourcePicker {
  const FilePickerSource();

  @override
  bool get isSupported => true;

  @override
  Future<PickedFile?> pickChatFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['zip', 'txt'],
    );
    if (file == null) return null;
    final path = file.path;
    if (path == null) {
      throw const PickerException('the picked file has no local path');
    }
    return PickedFile(name: file.name, path: path);
  }

  @override
  Future<List<PickedFile>> pickZipFiles({void Function()? onPreparing}) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
      onFileLoading: (status) {
        if (status == FilePickerStatus.picking) onPreparing?.call();
      },
    );
    return [
      for (final file in files)
        PickedFile(
          name: file.name,
          path:
              file.path ??
              (throw const PickerException('a picked file has no local path')),
        ),
    ];
  }

  @override
  Future<void> discard(PickedFile file) async {
    if (!isPickerCacheCopy(file.path, android: Platform.isAndroid)) return;
    try {
      final f = File(file.path);
      if (f.existsSync()) await f.delete();
    } on FileSystemException {
      // Startup cleanup removes whatever could not be deleted now.
    }
  }

  @override
  Future<void> clearLeftovers() async {
    if (!Platform.isAndroid) return;
    try {
      await FilePicker.clearTemporaryFiles();
    } on Exception {
      // Nothing to clear, or the plugin is not attached yet.
    }
  }
}
