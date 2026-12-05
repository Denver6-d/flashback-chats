// Documentation gate. Run from the repo root:
//   dart run tool/check_docs.dart
//
// For README.md, THIRD_PARTY_NOTICES.md and every Markdown file under docs/
// and app/assets/demo/:
//  - every relative link `[text](path)` points at a file or folder that
//    exists;
//  - every image, `![alt](path)` or `<img src="path">`, exists;
//  - every link to a heading of the same file (`#heading`) has its heading.
// Links to other sites are not opened: nothing here uses the network.
//
// Also: the pictures under docs/media/ are at most 3 MB together.
import 'dart:io';

const maxMediaBytes = 3 * 1024 * 1024;

final _link = RegExp(r'!?\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)');
final _img = RegExp(r'''<img[^>]*\ssrc=["']([^"']+)["']''');
final _href = RegExp(r'''<a[^>]*\shref=["']([^"']+)["']''');
final _heading = RegExp(r'^#{1,6}\s+(.*)$');
final _fence = RegExp(r'^\s*(```|~~~)');

/// GitHub's anchor of a heading: lower case, punctuation removed, spaces
/// to hyphens. Letters of every script are kept.
String anchorOf(String heading) {
  final text = heading
      .replaceAll(RegExp(r'`'), '')
      .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
      .trim()
      .toLowerCase();
  final out = StringBuffer();
  for (final rune in text.runes) {
    final c = String.fromCharCode(rune);
    if (c == ' ') {
      out.write('-');
    } else if (c == '-' || c == '_' || RegExp(r'[\p{L}\p{N}\p{M}]', unicode: true).hasMatch(c)) {
      out.write(c);
    }
  }
  return out.toString();
}

/// A link's target as written, with its percent escapes resolved when it
/// has valid ones.
String _decode(String target) {
  try {
    return Uri.decodeComponent(target);
  } on ArgumentError {
    return target;
  }
}

void main() {
  final files = <File>[
    File('README.md'),
    File('THIRD_PARTY_NOTICES.md'),
    for (final dir in ['docs', 'app/assets/demo'])
      ...Directory(dir)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.md')),
  ];
  final errors = <String>[];
  var links = 0;

  for (final file in files) {
    final path = file.path.replaceAll('\\', '/');
    final folder = path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '.';
    final anchors = <String>{};
    final targets = <String>[];
    var fenced = false;
    for (final line in file.readAsLinesSync()) {
      if (_fence.hasMatch(line)) {
        fenced = !fenced;
        continue;
      }
      if (fenced) continue;
      final heading = _heading.firstMatch(line);
      if (heading != null) anchors.add(anchorOf(heading[1]!));
      // Inline code is not a link.
      final text = line.replaceAll(RegExp(r'`[^`]*`'), '');
      for (final pattern in [_link, _img, _href]) {
        for (final m in pattern.allMatches(text)) {
          targets.add(m[1]!);
        }
      }
    }
    for (final target in targets) {
      if (RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false).hasMatch(target)) {
        continue; // another site, or mailto:
      }
      links++;
      if (target.startsWith('#')) {
        final anchor = _decode(target.substring(1)).toLowerCase();
        if (!anchors.contains(anchor)) {
          errors.add('$path: no heading for "$target"');
        }
        continue;
      }
      final clean = _decode(target.split('#').first);
      final resolved = clean.startsWith('/') ? clean.substring(1) : '$folder/$clean';
      if (FileSystemEntity.typeSync(resolved) == FileSystemEntityType.notFound) {
        errors.add('$path: "$target" does not exist');
      }
    }
  }

  final media = Directory('docs/media');
  var mediaBytes = 0;
  if (media.existsSync()) {
    for (final f in media.listSync(recursive: true).whereType<File>()) {
      mediaBytes += f.lengthSync();
    }
    if (mediaBytes > maxMediaBytes) {
      errors.add('docs/media: $mediaBytes bytes (limit $maxMediaBytes)');
    }
  }

  if (errors.isEmpty) {
    stdout.writeln(
      'check_docs: OK (${files.length} files, $links local links and images, '
      'docs/media $mediaBytes bytes)',
    );
  } else {
    stderr.writeln('check_docs: FAILED');
    errors.forEach(stderr.writeln);
    exitCode = 1;
  }
}
