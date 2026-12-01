// Fixture gate (docs/plan.md, section 10). Run from the repo root:
//   dart run tool/check_fixtures.dart
//
// For every file under any test/fixtures/ directory:
//  - the file must be smaller than 20 KB;
//  - the folder that holds it must contain a MANIFEST.md that includes the
//    word SYNTHETIC and explains where the files come from.
// Fixture files themselves are never required to carry a marker, because
// verified fixtures must stay byte-exact.
import 'dart:io';

const maxBytes = 20 * 1024;
const marker = 'SYNTHETIC';
const manifestName = 'MANIFEST.md';
const skipDirs = {'.git', '.dart_tool', 'build', 'node_modules', '.idea'};

Iterable<File> _walk(Directory dir) sync* {
  for (final e in dir.listSync(followLinks: false)) {
    final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (e is Directory) {
      if (!skipDirs.contains(name)) yield* _walk(e);
    } else if (e is File) {
      yield e;
    }
  }
}

void main() {
  final errors = <String>[];
  final manifestOk = <String, bool>{};
  var checked = 0;

  for (final f in _walk(Directory.current)) {
    final p = f.path.replaceAll('\\', '/');
    if (!p.contains('/test/fixtures/')) continue;
    final name = p.substring(p.lastIndexOf('/') + 1);
    if (name == manifestName || name == '.gitkeep') continue;
    checked++;

    final size = f.lengthSync();
    if (size >= maxBytes) {
      errors.add('$p: $size bytes (limit ${maxBytes - 1})');
    }

    final folder = p.substring(0, p.lastIndexOf('/'));
    final ok = manifestOk.putIfAbsent(folder, () {
      final m = File('$folder/$manifestName');
      return m.existsSync() && m.readAsStringSync().contains(marker);
    });
    if (!ok) {
      errors.add('$p: folder has no $manifestName containing "$marker"');
    }
  }

  if (errors.isEmpty) {
    stdout.writeln('check_fixtures: OK ($checked fixture file(s) checked)');
  } else {
    stderr.writeln('check_fixtures: FAILED');
    errors.forEach(stderr.writeln);
    exitCode = 1;
  }
}
