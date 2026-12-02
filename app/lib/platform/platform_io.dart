import 'dart:io';

import 'picker/picker_io.dart';
import 'runner/isolate_runner.dart';
import 'services.dart';
import 'share/card_sharer.dart';
import 'share/incoming_shares.dart';

/// Android (and desktop during development): system picker, a background
/// Dart isolate per chat, the system share sheet, and WhatsApp shares.
AppServices createPlatformServices() => AppServices(
  picker: const FilePickerSource(),
  newRunner: IsolateRunner.new,
  sharer: const SystemCardSharer(),
  openUrl: openInBrowser,
  shares: Platform.isAndroid
      ? ChannelIncomingShares()
      : const NoIncomingShares(),
);
