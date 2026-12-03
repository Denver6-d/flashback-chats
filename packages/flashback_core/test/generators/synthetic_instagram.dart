// Seeded generator of large SYNTHETIC Instagram threads, in the shape of
// docs/instagram-formats.md. Everything is invented.
import 'dart:math';
import 'dart:typed_data';

import '../support/ig_zips.dart';
import '../support/zip_builder.dart';

/// Messages per file in a real export.
const int messagesPerFile = 10000;

/// A generated thread and what a correct parser must find in it.
class SyntheticThread {
  SyntheticThread(this.files, this.countable, this.reels, this.laughs);

  /// `message_1.json` first, which is the newest.
  final List<Uint8List> files;
  final List<int> countable;
  final List<int> reels;
  final List<int> laughs;

  int get bytes => files.fold(0, (sum, f) => sum + f.length);

  /// The thread inside a zip, with media that must not be read.
  BuiltZip zip() => buildZip([
        ...igNoise(mediaBytes: 2000000),
        for (var i = 0; i < files.length; i++)
          TestZipEntry('$inbox/big_1/message_${i + 1}.json', files[i]),
      ]);
}

const _texts = [
  ('صباح الخير', false),
  ('شلونك اليوم', false),
  ('ههههههه', true),
  ('تمام الحمد لله', false),
  ('😭😭😭', true),
  ('وينك؟', false),
  ('good night', false),
  ('lol', true),
  ('اي والله صدق كلامك', false),
  ('شوف https://example.com/a?b=c حلو', false),
];

SyntheticThread generateThread({required int messages, int seed = 5}) {
  final random = Random(seed);
  const people = ['سارة مثال', 'Omar Example'];
  final countable = [0, 0], reels = [0, 0], laughs = [0, 0];
  final all = <Map<String, Object?>>[];
  var time = DateTime.utc(2023).millisecondsSinceEpoch;
  for (var i = 0; i < messages; i++) {
    time += 1000 + random.nextInt(900000);
    final s = random.nextInt(2);
    final dice = random.nextInt(100);
    if (dice < 4) {
      all.add(igMessage(people[s], time, content: 'لقد أرسلتَ مرفقًا.', extra: {
        'share': {
          'link': 'https://www.instagram.com/reel/SYNTH$i/',
          'share_text': mojibake('نص المنشور ههههه 😂 رقم $i'),
        },
      }));
      countable[s]++;
      reels[s]++;
    } else if (dice < 6) {
      all.add(igMessage(people[s], time, extra: {
        'audio_files': [
          {'uri': '$inbox/big_1/audio/$i.mp4', 'creation_timestamp': time},
        ],
      }));
      countable[s]++;
    } else if (dice < 7) {
      all.add(igMessage(people[s], time, content: 'Liked a message'));
    } else {
      final (text, laugh) = _texts[random.nextInt(_texts.length)];
      all.add(igMessage(people[s], time, content: '$text $i', extra: {
        'is_unsent_image_by_messenger_kid_parent': false,
      }));
      countable[s]++;
      if (laugh) laughs[s]++;
    }
  }
  // The newest messages are in message_1.
  final files = <Uint8List>[];
  for (var end = messages; end > 0; end -= messagesPerFile) {
    files.add(igThreadFile(
        people, all.sublist(max(0, end - messagesPerFile), end)));
  }
  return SyntheticThread(files, countable, reels, laughs);
}
