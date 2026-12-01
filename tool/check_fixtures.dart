// Fixture gate (docs/plan.md, section 10). Run from the repo root:
//   dart run tool/check_fixtures.dart
//
// Every file under any test/fixtures/ directory must be smaller than 20 KB
// and contain the ASCII marker SYNTHETIC. This keeps real chat exports out of
// the repository.
import 'dart:io';

const maxBytes = 20 * 1024;
const marker = 'SYNTHETIC';
const skipDirs = {'.git', '.dart_tool', 'build', 'node_modules', '.idea'};

bool _contains(List<int> haystack, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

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
  final markerBytes = marker.codeUnits;
  var checked = 0;

  for (final f in _walk(Directory.current)) {
    final p = f.path.replaceAll('\\', '/');
    if (!p.contains('/test/fixtures/')) continue;
    checked++;
    final size = f.lengthSync();
    if (size >= maxBytes) {
      errors.add('$p: $size bytes (limit ${maxBytes - 1})');
      continue;
    }
    if (!_contains(f.readAsBytesSync(), markerBytes)) {
      errors.add('$p: missing marker "$marker"');
    }
  }

  if (errors.isEmpty) {
    stdout.writeln('check_fixtures: OK ($checked file(s) checked)');
  } else {
    stderr.writeln('check_fixtures: FAILED');
    errors.forEach(stderr.writeln);
    exitCode = 1;
  }
}
