// Privacy gate (docs/plan.md, section 10). Run from the repo root:
//   dart run tool/check_privacy.dart
//
// Fails (exit 1) when:
//  1. pubspec.lock contains a denied package (network, analytics, crash
//     reporting, ads, remote fonts, cloud backends);
//  2. a Dart file in app/lib, packages/flashback_core/lib or the web worker
//     package uses a network API; or a file of the website (app/web) uses a
//     network API, names another site, or the CSP headers are missing;
//  3. flashback_core imports a platform or Flutter library.
import 'dart:io';

/// Denied package names. A trailing or leading `*` is a wildcard.
const deniedPackages = <String>[
  // HTTP / networking clients
  'http', 'dio', 'chopper', 'retrofit', 'graphql*', 'grpc', 'socket_io*',
  'cached_network_image', 'flutter_cache_manager', 'network_image*',
  // Cloud backends
  'firebase*', 'cloud_firestore', 'supabase*', 'appwrite*', 'amplify*',
  // Crash reporting / monitoring
  'sentry*', '*crashlytics*', 'bugsnag*', 'datadog*', 'instabug*',
  'newrelic*', 'embrace*',
  // Analytics / attribution
  '*analytics*', 'amplitude*', 'mixpanel*', 'segment*', 'posthog*',
  'appsflyer*', 'adjust*', 'branch*', 'onesignal*', 'smartlook*', 'clarity*',
  // Ads
  'google_mobile_ads', '*_ads', 'facebook*', 'applovin*', 'unity_ads*',
  // Remote fonts
  'google_fonts',
];

/// Network APIs that must never appear in shipped source.
final networkApis = <String, RegExp>{
  'HttpClient': RegExp(r'\bHttpClient\b'),
  'Socket': RegExp(r'\b(Raw|Secure)?(Datagram)?Socket\b'),
  'WebSocket': RegExp(r'\bWebSocket\b'),
  'XMLHttpRequest': RegExp(r'\bXMLHttpRequest\b'),
  'fetch(': RegExp(r'\bfetch\s*\('),
  'sendBeacon': RegExp(r'\bsendBeacon\b'),
  'EventSource': RegExp(r'\bEventSource\b'),
  'RTCPeerConnection': RegExp(r'\bRTCPeerConnection\b'),
  'package:http': RegExp(r'''['"]package:http/'''),
};

/// Imports forbidden in the pure-Dart core.
final coreForbiddenImport = RegExp(
  r'''^\s*(import|export)\s+['"](dart:io|dart:html|dart:ui|dart:ffi|dart:js[a-z_]*|package:web/|package:flutter/)''',
  multiLine: true,
);

const sourceDirs = [
  'app/lib',
  'packages/flashback_core/lib',
  'packages/flashback_worker/lib',
  'packages/flashback_worker/web',
];

/// The website's own files, copied as-is into the build: no network API and
/// no address of another site in any of them.
const webDir = 'app/web';
const webCodeExtensions = ['.js', '.html', '.json', '.css'];
final externalUrl = RegExp(r'https?://');
const coreDir = 'packages/flashback_core/lib';

bool _matches(String pattern, String name) {
  if (pattern.startsWith('*') && pattern.endsWith('*')) {
    return name.contains(pattern.substring(1, pattern.length - 1));
  }
  if (pattern.endsWith('*')) {
    return name.startsWith(pattern.substring(0, pattern.length - 1));
  }
  if (pattern.startsWith('*')) return name.endsWith(pattern.substring(1));
  return name == pattern;
}

Iterable<File> _dartFiles(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return const [];
  return d
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
}

void main() {
  final errors = <String>[];

  // 1. Lockfile.
  final lock = File('pubspec.lock');
  if (!lock.existsSync()) {
    errors.add('pubspec.lock not found; run from the repo root after pub get.');
  } else {
    final names = RegExp(r'^  ([a-z0-9_]+):\s*$', multiLine: true)
        .allMatches(lock.readAsStringSync())
        .map((m) => m.group(1)!);
    for (final name in names) {
      for (final p in deniedPackages) {
        if (_matches(p, name)) {
          errors.add('pubspec.lock: denied package "$name" (rule "$p")');
        }
      }
    }
  }

  // 2. Network APIs in shipped source.
  for (final dir in sourceDirs) {
    for (final f in _dartFiles(dir)) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final e in networkApis.entries) {
          if (e.value.hasMatch(lines[i])) {
            errors.add('${f.path}:${i + 1}: network API "${e.key}"');
          }
        }
      }
    }
  }

  // 2b. The website's own files.
  final web = Directory(webDir);
  if (web.existsSync()) {
    for (final f in web.listSync(recursive: true).whereType<File>()) {
      final path = f.path.replaceAll(r'\', '/');
      final code = webCodeExtensions.any(path.endsWith);
      final headers = path.endsWith('/_headers');
      if (!code && !headers) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (externalUrl.hasMatch(lines[i])) {
          errors.add('$path:${i + 1}: address of another site');
        }
        if (!code) continue;
        for (final e in networkApis.entries) {
          if (e.value.hasMatch(lines[i])) {
            errors.add('$path:${i + 1}: network API "${e.key}"');
          }
        }
      }
    }
    final headers = File('$webDir/_headers');
    if (!headers.existsSync()) {
      errors.add('$webDir/_headers is missing (Content-Security-Policy)');
    } else {
      final text = headers.readAsStringSync();
      for (final required in [
        "default-src 'self'",
        "connect-src 'self'",
        'Referrer-Policy: no-referrer',
        '! Report-To',
        '! NEL',
      ]) {
        if (!text.contains(required)) {
          errors.add('$webDir/_headers: missing "$required"');
        }
      }
    }
  }

  // 3. Core purity.
  for (final f in _dartFiles(coreDir)) {
    for (final m in coreForbiddenImport.allMatches(f.readAsStringSync())) {
      errors.add('${f.path}: forbidden import "${m.group(2)}" in flashback_core');
    }
  }

  if (errors.isEmpty) {
    stdout.writeln('check_privacy: OK');
  } else {
    stderr.writeln('check_privacy: FAILED');
    errors.forEach(stderr.writeln);
    exitCode = 1;
  }
}
