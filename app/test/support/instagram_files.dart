// An invented Instagram export on disk, in two parts. All data is SYNTHETIC.
import 'dart:typed_data';

import 'package:flashback/platform/picker/source_picker.dart';

import '../../../packages/flashback_core/test/support/ig_zips.dart';
import '../../../packages/flashback_core/test/support/zip_builder.dart';
import 'fakes.dart';

const _sara = 'سارة مثال';
const _omar = 'Omar Example';

int _ms(int day, int hour, int minute) =>
    DateTime.utc(2026, 3, day, hour, minute).millisecondsSinceEpoch;

/// Message [i] of the long chat with Sara: 240 messages over 24 days, ten a
/// day, two minutes apart. Sara's first one each second day is a reel.
Map<String, Object?> _long(int i) {
  final day = 1 + i ~/ 10, n = i % 10;
  final sara = i.isEven;
  final reel = n == 0 && day.isEven;
  return igMessage(
    sara ? _sara : _omar,
    _ms(day, 10, n * 2),
    content: reel
        ? 'لقد أرسلتَ مرفقًا.'
        : sara
        ? 'صباح الخير هههههه'
        : 'صباح النور 😭',
    extra: reel
        ? {
            'share': {'link': 'https://www.instagram.com/reel/SYNTH$i/'},
          }
        : const {},
  );
}

Uint8List _longFile(int from, int to) =>
    igThreadFile([_sara, _omar], [for (var i = from; i < to; i++) _long(i)]);

/// Conversations, largest first: Sara (240 messages over three files, the
/// middle one in the second part), Khalid (80), a group, a deleted account.
List<PickedFile> twoParts(SyntheticFiles files) => [
  files.writeBytes(
    'instagram-example-part-1.zip',
    buildZip([
      ...igNoise(),
      TestZipEntry('$inbox/sara_1/message_1.json', _longFile(160, 240)),
      TestZipEntry('$inbox/sara_1/message_3.json', _longFile(0, 80)),
      TestZipEntry(
        '$inbox/sara_1/photos/1.jpg',
        fakeMedia(300000),
        deflate: false,
      ),
      TestZipEntry(
        '$inbox/group_2/message_1.json',
        igThreadFile(
          ['ليلى مثال', 'Khalid Example', _omar],
          [
            for (var i = 0; i < 30; i++)
              igMessage(
                i.isEven ? 'ليلى مثال' : _omar,
                _ms(5, 12, i),
                content: 'hi',
              ),
          ],
          title: 'شلة مثال',
        ),
      ),
    ]).bytes,
  ),
  files.writeBytes(
    'instagram-example-part-2.zip',
    buildZip([
      TestZipEntry('$inbox/sara_1/message_2.json', _longFile(80, 160)),
      TestZipEntry(
        '$inbox/khalid_3/message_1.json',
        igThreadFile(
          ['Khalid Example', _omar],
          [
            for (var i = 0; i < 80; i++)
              igMessage(
                i.isEven ? 'Khalid Example' : _omar,
                _ms(1 + i ~/ 8, 9, i % 8),
                content: 'hello $i',
              ),
          ],
        ),
      ),
      TestZipEntry(
        '$inbox/deleted_4/message_1.json',
        igThreadFile(
          ['Instagram User', _omar],
          [
            for (var i = 0; i < 6; i++)
              igMessage(
                i.isEven ? 'Instagram User' : _omar,
                _ms(2, 9, i),
                content: 'x',
              ),
          ],
        ),
      ),
      TestZipEntry('media/posts/1.jpg', fakeMedia(200000, 5), deflate: false),
    ]).bytes,
  ),
];
