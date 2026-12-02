import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'features/flow/chat_flow.dart';
import 'features/home/home_screen.dart';
import 'l10n/app_localizations.dart';
import 'platform/services.dart';
import 'platform/share/incoming_shares.dart';
import 'theme/app_theme.dart';

/// The chosen app language. Null follows the device: Arabic for Arabic
/// devices, English for English ones, Arabic for everything else.
class LocaleController extends ValueNotifier<Locale?> {
  LocaleController([super.value]);

  /// Switches to the other supported language. [current] is the language the
  /// app is showing now.
  void toggle(Locale current) {
    value = current.languageCode == 'ar'
        ? const Locale('en')
        : const Locale('ar');
  }
}

/// Gives the widget tree access to the [LocaleController].
class AppLocale extends InheritedNotifier<LocaleController> {
  const AppLocale({
    super.key,
    required LocaleController controller,
    required super.child,
  }) : super(notifier: controller);

  static LocaleController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppLocale>()!.notifier!;
}

/// Arabic first: it is the default and the fallback.
const List<Locale> supportedAppLocales = [Locale('ar'), Locale('en')];

/// Root widget of Flashback Chats.
class FlashbackApp extends StatefulWidget {
  const FlashbackApp({super.key, this.services, this.locale, this.home});

  /// Platform services; null uses the real ones for this platform.
  final AppServices? services;

  /// Forces a language (tests). Null follows the device.
  final Locale? locale;

  /// Replaces the home screen (tests).
  final Widget? home;

  @override
  State<FlashbackApp> createState() => _FlashbackAppState();
}

class _FlashbackAppState extends State<FlashbackApp> {
  late final LocaleController _locale = LocaleController(widget.locale);
  late final AppServices _services = widget.services ?? AppServices.platform();
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<IncomingShare>? _shares;

  @override
  void initState() {
    super.initState();
    // Privacy: remove any picked-file copy an earlier run left in the cache.
    _services.picker.clearLeftovers();
    _shares = _services.shares.incoming.listen(_onShare);
    _services.shares.takeInitial().then((share) {
      if (share != null && mounted) _onShare(share);
    });
    // Web: no analysis off the page's thread means no analysis at all.
    _services.analysisReady().then((ready) {
      if (ready || !mounted || widget.home != null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final navigator = _navigator.currentState;
        if (navigator != null) ChatFlow.showUnsupportedBrowser(navigator);
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  /// A chat export shared from another app goes through the same flow as a
  /// picked file. A custom [FlashbackApp.home] (tests of a single screen)
  /// has no flow to start.
  void _onShare(IncomingShare share) {
    if (widget.home != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = _navigator.currentState;
      if (navigator != null) ChatFlow.receiveShare(navigator, share);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _shares?.cancel();
    _locale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Services(
      services: _services,
      child: AppLocale(controller: _locale, child: _buildApp()),
    );
  }

  Widget _buildApp() {
    return ValueListenableBuilder<Locale?>(
      valueListenable: _locale,
      builder: (context, locale, _) => MaterialApp(
        navigatorKey: _navigator,
        debugShowCheckedModeBanner: false,
        onGenerateTitle: (context) => AppLocalizations.of(context).appName,
        theme: buildFlashbackTheme(),
        locale: locale,
        supportedLocales: supportedAppLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          // Keep large system fonts from breaking the fixed layouts.
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: media.textScaler.clamp(
                minScaleFactor: 0.9,
                maxScaleFactor: 1.2,
              ),
            ),
            child: child!,
          );
        },
        home: widget.home ?? const _Home(),
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      onInstagram: () => ChatFlow.openInstagramGuide(context),
      onWhatsApp: () => ChatFlow.openWhatsAppGuide(context),
    );
  }
}
