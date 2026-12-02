// Builds the website into app/build/web. Run from the repository root:
//   dart run tool/build_web.dart
//
// 1. flutter build web, with CanvasKit bundled (no CDN) and no source maps;
// 2. compiles the analysis worker (packages/flashback_worker) with
//    dart compile js into build/web/flashback_worker.js;
// 3. removes Flutter's legacy service worker file, which the page never
//    registers (see app/web/flutter_bootstrap.js);
// 4. checks that the output is complete and self-contained.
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
    '_headers',
  ]) {
    if (!File('$buildDir/$required').existsSync()) {
      _fail('$required is missing from $buildDir');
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
