import 'package:web/web.dart' as web;

import 'demo_link.dart';

/// The page's own address. Only the address bar is touched: the app requests
/// nothing and stores nothing.
class WebDemoLink implements DemoLink {
  const WebDemoLink();

  @override
  String? get requested => Uri.base.queryParameters['demo'];

  @override
  void clear() {
    final location = web.window.location;
    if (location.search.isEmpty) return;
    try {
      web.window.history.replaceState(null, '', location.pathname);
    } on Object {
      // The address stays; the app works the same.
    }
  }
}
