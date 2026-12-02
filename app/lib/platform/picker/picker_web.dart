import '../share/incoming_shares.dart';
import 'source_picker.dart';

SourcePicker createSourcePicker() => const UnavailablePicker();

/// Browsers cannot be share targets for files here.
IncomingShares createIncomingShares() => const NoIncomingShares();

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
