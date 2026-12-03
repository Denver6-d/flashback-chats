import 'dart:ui' show Locale;

/// Which language the app starts in, and where the user's choice is kept.
abstract interface class LanguageStore {
  /// The language to start in; null follows the device.
  Locale? get initial;

  /// Remembers the language the user switched to.
  void save(Locale chosen);
}

/// Android: follows the device, and the choice lasts until the app closes.
class DeviceLanguage implements LanguageStore {
  const DeviceLanguage();

  @override
  Locale? get initial => null;

  @override
  void save(Locale chosen) {}
}
