// Builds SYNTHETIC Instagram exports in memory. Everything is invented.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flashback_core/flashback_core.dart';

import 'zip_builder.dart';

const String inbox = 'your_instagram_activity/messages/inbox';

/// Three hours ahead of UTC, so tests do not depend on the machine's zone.
double localPlus3(double utcMs) => utcMs + 3 * 3600000;

/// Instagram's encoding: each UTF-8 byte becomes one character.
String mojibake(String s) => latin1.decode(utf8.encode(s));

/// One message; [extra] adds keys such as `share`.
Map<String, Object?> igMessage(
  String sender,
  int utcMs, {
  String? content,
  Map<String, Object?> extra = const {},
}) =>
    {
      'sender_name': mojibake(sender),
      'timestamp_ms': utcMs,
      if (content != null) 'content': mojibake(content),
      ...extra,
      'is_geoblocked_for_viewer': false,
    };

/// A thread file. [messages] are given oldest first and written newest first.
Uint8List igThreadFile(
  List<String> people,
  List<Map<String, Object?>> messages, {
  String? title,
}) =>
    Uint8List.fromList(utf8.encode(_escape(jsonEncode({
      'participants': [
        for (final p in people) {'name': mojibake(p)},
      ],
      'messages': messages.reversed.toList(),
      'title': mojibake(title ?? (people.isEmpty ? '' : people.first)),
      'is_still_participant': true,
      'thread_path': 'inbox/example',
      'magic_words': null,
    }))));

/// Instagram writes every character above ASCII as `\u00XX`.
String _escape(String json) => json.replaceAllMapped(
      RegExp('[\u0080-￿]'),
      (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
    );

/// What every export also contains and the app must never open.
List<TestZipEntry> igNoise({int mediaBytes = 200000}) => [
      TestZipEntry('personal_information/personal_information.json',
          utf8.encode('{"private": true}')),
      TestZipEntry('media/posts/202601/1.jpg', fakeMedia(mediaBytes),
          deflate: false),
      TestZipEntry('your_instagram_activity/messages/ai_conversations.json',
          utf8.encode('{"ai": []}')),
      TestZipEntry(
          'your_instagram_activity/messages/message_requests/stranger_1/'
          'message_1.json',
          igThreadFile(['Stranger', 'Omar Example'], [
            igMessage('Stranger', 1000, content: 'hello'),
          ])),
      TestZipEntry('your_instagram_activity/messages/photos/1.jpg',
          fakeMedia(1000, 3), deflate: false),
    ];

ByteSource sourceOf(BuiltZip zip) => MemoryByteSource(zip.bytes);
