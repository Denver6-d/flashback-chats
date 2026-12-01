// Developer aid: prints which header-looking lines of a SYNTHETIC fixture are
// accepted as headers. Usage: dart run tool/debug_sniff.dart <fixture path>
import 'dart:io';

import 'package:flashback_core/flashback_core.dart';

Future<void> main(List<String> args) async {
  final src = MemoryByteSource(File(args[0]).readAsBytesSync());
  final f = await sniffWhatsApp(src, now: DateTime(2026, 12, 2));
  stdout.writeln('style=${f.style.name} order=${f.dateOrder.name} '
      'ambiguous=${f.dateOrderAmbiguous} demoted=${f.demotedHeaders} '
      'participants=${f.participants.length} many=${f.manySenders}');
  stdout.writeln('accept=${f.accept.join()}');
}
