import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import 'picker/picker_web.dart'
    if (dart.library.io) 'picker/picker_io.dart'
    as picker_impl;
import 'picker/source_picker.dart';
import 'runner/analysis_runner.dart';
import 'runner/runner_web.dart'
    if (dart.library.io) 'runner/isolate_runner.dart'
    as runner_impl;
import 'share/card_sharer.dart';
import 'share/incoming_shares.dart';

/// Everything the UI needs from the platform, behind small interfaces so the
/// flow can be tested with fakes.
class AppServices {
  const AppServices({
    required this.picker,
    required this.newRunner,
    required this.sharer,
    required this.openUrl,
    this.shares = const NoIncomingShares(),
  });

  /// Android: system picker, background isolate, system share sheet.
  /// Web: picker and runner are placeholders until the web milestone (M3).
  factory AppServices.platform() => AppServices(
    picker: picker_impl.createSourcePicker(),
    newRunner: runner_impl.createAnalysisRunner,
    sharer: const SystemCardSharer(),
    openUrl: openInBrowser,
    shares: picker_impl.createIncomingShares(),
  );

  final SourcePicker picker;

  /// A fresh runner for one picked chat.
  final AnalysisRunner Function() newRunner;
  final CardSharer sharer;

  /// Opens [url] in the external browser. Returns false when it could not.
  final Future<bool> Function(Uri url) openUrl;

  /// Files shared with the app from another app's share sheet (Android).
  final IncomingShares shares;
}

/// Opens [url] outside the app. The app itself never talks to the network.
Future<bool> openInBrowser(Uri url) async {
  try {
    return await launchUrl(url, mode: LaunchMode.externalApplication);
  } on Exception {
    return false;
  }
}

/// Gives the widget tree access to the [AppServices].
class Services extends InheritedWidget {
  const Services({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Services>()!.services;

  @override
  bool updateShouldNotify(Services oldWidget) => services != oldWidget.services;
}
