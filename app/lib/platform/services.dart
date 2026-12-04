import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import 'demo_link.dart';
import 'language/language_store.dart';
import 'picker/source_picker.dart';
import 'platform_web.dart' if (dart.library.io) 'platform_io.dart' as platform;
import 'runner/analysis_runner.dart';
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
    this.analysisReady = _alwaysReady,
    this.language = const DeviceLanguage(),
    this.wideLayouts = false,
    this.loadSample = loadBundledSample,
    this.demoLink = const NoDemoLink(),
  });

  /// Android: system picker, background isolate, system share sheet.
  /// Web: browser picker, Web Worker, Web Share API or download.
  factory AppServices.platform() => platform.createPlatformServices();

  static Future<bool> _alwaysReady() async => true;

  final SourcePicker picker;

  /// A fresh runner for one picked chat.
  final AnalysisRunner Function() newRunner;
  final CardSharer sharer;

  /// Opens [url] in the external browser. Returns false when it could not.
  final Future<bool> Function(Uri url) openUrl;

  /// Files shared with the app from another app's share sheet (Android).
  final IncomingShares shares;

  /// Completes with false when this browser cannot run the analysis off the
  /// page's thread (no Web Worker within 5 seconds). Always true on Android.
  final Future<bool> Function() analysisReady;

  /// The language to start in. Web: Arabic, or what the visitor switched to
  /// before. Android: the device's.
  final LanguageStore language;

  /// Whether wide windows get their own layouts (AppLayout). Only the website.
  final bool wideLayouts;

  /// The bytes of a sample chat that ships with the app (an asset).
  final Future<Uint8List> Function(String asset) loadSample;

  /// The website's `?demo=` link. Nothing on Android.
  final DemoLink demoLink;
}

/// Reads a sample chat from the app's own assets: from the APK on Android,
/// from the site itself on the web. Never from anywhere else.
Future<Uint8List> loadBundledSample(String asset) async {
  final data = await rootBundle.load(asset);
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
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
