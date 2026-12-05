// Builds the website into app/build/web. Run from the repository root:
//   dart run tool/build_web.dart
//
// 1. flutter build web, with CanvasKit bundled (no CDN) and no source maps;
// 2. compiles the analysis worker (packages/flashback_worker) with
//    dart compile js into build/web/flashback_worker.js;
// 3. lists the self-hosted emoji and symbol fonts (app/web/fonts/fallback)
//    in the built FontManifest.json, so the engine loads and registers them
//    in one batch as the page starts: before any pick, and without one
//    costly font-collection rebuild per font. Only the website gets them;
//    they are not in the Android app;
// 4. removes Flutter's legacy service worker file, which the page never
//    registers (see app/web/flutter_bootstrap.js);
// 5. checks that the output is complete and self-contained.
import 'dart:convert';
import 'dart:io';

const buildDir = 'app/build/web';

Future<int> _run(String executable, List<String> args, {String? dir}) async {
  stdout.writeln('> $executable ${args.join(' ')}');
  final process = await Process.start(
    executable,
    args,
    workingDirectory: dir,
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}

/// Must match fallbackFontFamilies in app/lib/platform/fallback_fonts.dart.
String fallbackFamily(int index) => 'FlashbackFallback$index';

void _addFallbackFontsToManifest() {
  final list = File('app/lib/platform/fallback_font_files.dart')
      .readAsStringSync();
  final files = [
    for (final m in RegExp(r"^  '([^']+)',$", multiLine: true).allMatches(list))
      m.group(1)!,
  ];
  if (files.isEmpty) _fail('no fallback fonts listed');
  final manifestFile = File('$buildDir/assets/FontManifest.json');
  final manifest = (jsonDecode(manifestFile.readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  manifest.removeWhere(
    (f) => (f['family'] as String).startsWith('FlashbackFallback'),
  );
  for (var i = 0; i < files.length; i++) {
    if (!File('$buildDir/fonts/fallback/${files[i]}').existsSync()) {
      _fail('fallback font ${files[i]} is missing');
    }
    manifest.add({
      'family': fallbackFamily(i),
      'fonts': [
        // Asset paths are relative to assets/; the fonts live next to it.
        {'asset': '../fonts/fallback/${files[i]}'},
      ],
    });
  }
  manifestFile.writeAsStringSync(jsonEncode(manifest));
  stdout.writeln('FontManifest.json: ${files.length} fallback fonts added');
}

void _fail(String message) {
  stderr.writeln('build_web: FAILED, $message');
  exit(1);
}

Future<void> main(List<String> args) async {
  if (await _run('flutter', [
        'build',
        'web',
        '--release',
        '--no-web-resources-cdn',
        '--no-source-maps',
        '--no-wasm-dry-run',
      ], dir: 'app') !=
      0) {
    _fail('flutter build web');
  }

  if (await _run('dart', [
        'compile',
        'js',
        '-O2',
        '--no-source-maps',
        '-o',
        '$buildDir/flashback_worker.js',
        'packages/flashback_worker/web/worker.dart',
      ]) !=
      0) {
    _fail('dart compile js (worker)');
  }
  _addFallbackFontsToManifest();

  for (final leftover in [
    'flashback_worker.js.deps',
    'flutter_service_worker.js',
    'flutter.js.map',
  ]) {
    final f = File('$buildDir/$leftover');
    if (f.existsSync()) f.deleteSync();
  }

  // The site must not depend on anything outside itself.
  for (final required in [
    'index.html',
    'flutter_bootstrap.js',
    'main.dart.js',
    'flashback_worker.js',
    'canvaskit/canvaskit.wasm',
    'fonts/fallback/LICENSES.md',
    // The two sample chats of "try a sample": the site's own files.
    'assets/assets/demo/instagram_demo.zip',
    'assets/assets/demo/whatsapp_demo.zip',
    '_headers',
    // Each third-party font's licence ships with it (THIRD_PARTY_NOTICES.md),
    // and Flutter's NOTICES covers the engine, CanvasKit and the packages.
    'assets/NOTICES',
    'assets/assets/fonts/OFL.txt',
    'assets/assets/licenses/MaterialIcons-LICENSE.txt',
    'fonts/roboto/LICENSE.txt',
  ]) {
    if (!File('$buildDir/$required').existsSync()) {
      _fail('$required is missing from $buildDir');
    }
  }
  // Every self-hosted fallback font carries its OFL text in its folder.
  for (final folder in Directory('$buildDir/fonts/fallback')
      .listSync()
      .whereType<Directory>()) {
    final hasFont = folder
        .listSync(recursive: true)
        .any((f) => f is File && f.path.endsWith('.woff2'));
    if (hasFont && !File('${folder.path}/OFL.txt').existsSync()) {
      _fail('${folder.path} has a font but no OFL.txt');
    }
  }
  final bootstrap = File('$buildDir/flutter_bootstrap.js').readAsStringSync();
  if (!bootstrap.contains("fontFallbackBaseUrl: new URL('fonts/fallback/'")) {
    _fail('flutter_bootstrap.js does not point fonts at our own origin');
  }
  // Our own load() call, after Flutter's loader code.
  final load = bootstrap.substring(bootstrap.lastIndexOf('_flutter.loader.load('));
  if (load.contains('serviceWorker')) {
    _fail('flutter_bootstrap.js registers a service worker');
  }
  final index = File('$buildDir/index.html').readAsStringSync();
  if (RegExp(r'''(src|href)=["']https?://''').hasMatch(index)) {
    _fail('index.html loads something from another origin');
  }
  stdout.writeln('build_web: OK ($buildDir)');
}
