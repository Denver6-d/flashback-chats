import 'dart:ui' show Locale;

import 'package:web/web.dart' as web;

import 'language_store.dart';

/// The website: Arabic for everyone, whatever the browser's language, until
/// the visitor switches. Their choice is the only thing the site ever stores
/// (docs/plan.md, section 10); app/web/manifest_locale.js reads it too.
class WebLanguageStore implements LanguageStore {
  const WebLanguageStore();

  static const String _key = 'flashback.language';

  @override
  Locale get initial => Locale(_stored() == 'en' ? 'en' : 'ar');

  /// Storage can be switched off in the browser: every access can throw.
  static String? _stored() {
    try {
      return web.window.localStorage.getItem(_key);
    } on Object {
      return null;
    }
  }

  @override
  void save(Locale chosen) {
    web.document.documentElement?.setAttribute('lang', chosen.languageCode);
    try {
      web.window.localStorage.setItem(_key, chosen.languageCode);
    } on Object {
      // The choice lasts until the page is closed.
    }
  }
}
