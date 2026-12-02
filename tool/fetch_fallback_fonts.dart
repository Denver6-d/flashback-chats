// Copies the fallback fonts the Flutter web engine would fetch from Google
// into app/web/fonts/fallback/, at the same relative paths, so the site can
// serve them itself (fontFallbackBaseUrl in app/web/flutter_bootstrap.js).
//
// Run from the repository root after a Flutter upgrade:
//   dart run tool/fetch_fallback_fonts.dart
//
// This is a developer tool. It downloads public font files only; it is not
// part of the app and handles no chat data. The list of fonts below is what
// the app needs: emoji (every slice, any chat may contain any emoji), the
// and the symbol fonts the engine picks for common symbols. (Roboto, which
// the engine needs at start, is bundled by `flutter build web
// --no-web-resources-cdn` itself.)
import 'dart:io';

const String gstatic = 'https://fonts.gstatic.com/s/';
const String outDir = 'app/web/fonts/fallback';

/// Font names exactly as in the engine's font_fallback_data.dart.
final List<RegExp> wanted = [
  RegExp(r"^Noto Color Emoji \d+$"),
  RegExp(r"^Noto Sans Symbols 2 \d+$"),
  RegExp(r"^Noto Sans Symbols$"),
  RegExp(r"^Noto Sans Math$"),
];

String _flutterRoot() {
  final which = Process.runSync(
    Platform.isWindows ? 'where' : 'which',
    ['flutter'],
    runInShell: true,
  );
  final first = (which.stdout as String).split(RegExp(r'\r?\n')).first.trim();
  return File(first).parent.parent.path;
}

Future<void> _download(HttpClient client, String path) async {
  final target = File('$outDir/$path');
  if (target.existsSync() && target.lengthSync() > 0) return;
  final request = await client.getUrl(Uri.parse('$gstatic$path'));
  final response = await request.close();
  if (response.statusCode != 200) {
    throw HttpException('HTTP ${response.statusCode} for $path');
  }
  target.parent.createSync(recursive: true);
  final sink = target.openWrite();
  await response.pipe(sink);
  stdout.writeln('  $path (${target.lengthSync()} bytes)');
}

Future<void> main() async {
  final engine = File(
    '${_flutterRoot()}/bin/cache/flutter_web_sdk/lib/ui/src/engine/'
    'font_fallback_data.dart',
  ).readAsStringSync();
  final entry = RegExp(r"NotoFont\(\s*'([^']+)',\s*'([^']+)'");
  final paths = <String>[];
  for (final m in entry.allMatches(engine)) {
    if (wanted.any((w) => w.hasMatch(m.group(1)!))) paths.add(m.group(2)!);
  }

  stdout.writeln('Fetching ${paths.length} font files into $outDir');
  final client = HttpClient()..userAgent = 'font-fetch';
  try {
    for (final path in paths) {
      await _download(client, path);
    }
  } finally {
    client.close();
  }
  stdout.writeln('Done. Check that $outDir/LICENSES.md is still current.');
}
