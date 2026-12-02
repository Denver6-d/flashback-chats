import 'source_picker.dart';

SourcePicker createSourcePicker() => const UnavailablePicker();

/// Web placeholder until the web milestone (M3) adds the browser picker that
/// hands the file to the Web Worker.
class UnavailablePicker implements SourcePicker {
  const UnavailablePicker();

  @override
  bool get isSupported => false;

  @override
  Future<PickedFile?> pickChatFile() async => null;

  @override
  Future<void> discard(PickedFile file) async {}

  @override
  Future<void> clearLeftovers() async {}
}
