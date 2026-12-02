{{flutter_js}}
{{flutter_build_config}}

// Flashback: everything this page needs comes from this site.
// - CanvasKit is bundled (built with --no-web-resources-cdn).
// - Fonts the app does not bundle (emoji, symbols) come from our own
//   fonts/fallback/ folder, never from Google's servers.
// - No service worker is registered, so nothing is cached by one.
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: 'canvaskit/',
    fontFallbackBaseUrl: new URL('fonts/fallback/', document.baseURI).href,
  },
});
