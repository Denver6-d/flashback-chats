import 'dart:typed_data';

import '../io/byte_source.dart';
import '../model/errors.dart';
import '../zip/zip_index.dart';
import 'ig_json.dart';

/// One conversation of an export, for the list the user picks from. Plain
/// data: a name and sizes, never message text.
class IgConversation {
  const IgConversation({
    required this.id,
    required this.name,
    required this.isGroup,
    required this.isDeletedAccount,
    required this.isIncomplete,
    required this.bytes,
  });

  factory IgConversation.fromJson(Map<String, Object?> json) => IgConversation(
        id: (json['id']! as num).toInt(),
        name: json['name']! as String,
        isGroup: json['isGroup']! as bool,
        isDeletedAccount: json['isDeletedAccount']! as bool,
        isIncomplete: json['isIncomplete']! as bool,
        bytes: (json['bytes']! as num).toInt(),
      );

  /// Stays the same as long as the export is open.
  final int id;
  final String name;

  /// More than two people in the newest file's list of participants: not
  /// supported.
  final bool isGroup;

  /// The other person's account is gone ("Instagram User").
  final bool isDeletedAccount;

  /// Message files of this conversation are in a part that was not picked.
  final bool isIncomplete;

  /// The size of its message files together: a free stand-in for the number
  /// of messages.
  final int bytes;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'isGroup': isGroup,
        'isDeletedAccount': isDeletedAccount,
        'isIncomplete': isIncomplete,
        'bytes': bytes,
      };
}

/// How Instagram names an account that no longer exists. It is a person like
/// any other.
const String deletedAccountName = 'Instagram User';

/// One message file inside one of the picked parts.
class _MessageFile {
  _MessageFile(this.index, this.entry);

  final ZipIndex index;
  final ZipEntry entry;

  bool sameAs(_MessageFile o) =>
      entry.crc32 == o.entry.crc32 &&
      entry.uncompressedSize == o.entry.uncompressedSize;
}

/// One conversation. It is known by its folder, never by its title: two
/// conversations can have the same title.
class _ThreadFolder {
  _ThreadFolder(this.folder);

  final String folder;

  /// The `message_<N>.json` files by N. More than one for a number only when
  /// two different exports were picked together.
  final Map<int, List<_MessageFile>> files = {};

  late final List<int> numbers = files.keys.toList()..sort();

  int get bytes {
    var sum = 0;
    for (final list in files.values) {
      sum += list.first.entry.uncompressedSize;
    }
    return sum;
  }

  /// Numbers must run from 1 without a gap.
  bool get isComplete =>
      numbers.isNotEmpty && numbers.last == numbers.length && numbers.first == 1;

  /// The newest messages, as far as they are in the picked parts.
  _MessageFile get newest => files[numbers.first]!.first;

  _MessageFile get smallest => [
        for (final list in files.values) list.first,
      ].reduce((a, b) =>
          b.entry.uncompressedSize < a.entry.uncompressedSize ? b : a);

  void add(int number, _MessageFile file) {
    final list = files.putIfAbsent(number, () => []);
    if (!list.any(file.sameAs)) list.add(file); // the same part picked twice
  }
}

/// The path of a conversation file: the current layout, or the older one
/// without `your_instagram_activity/`; both may sit in one extra folder.
final RegExp _threadPath = RegExp(
  r'^(?:[^/]+/)?(?:your_instagram_activity/)?messages/inbox/([^/]+)/(.+)$',
);
final RegExp _messageFile = RegExp(r'^message_(\d{1,6})\.(json|html)$');
final RegExp _folderNumber = RegExp(r'_\d+$');

/// How much of a message file is read for its participants.
const int _headBytes = 16 * 1024;

/// An Instagram export: one zip, or several parts picked together.
///
/// Opening it reads only the zips' directories. Message files are the only
/// entries that are ever inflated.
class IgExport {
  IgExport._(this._threads);

  final List<_ThreadFolder> _threads;

  /// Opens [parts]. Throws `notInstagram`, `htmlExport`, `missingPart`,
  /// `noChatInZip`, or the zip reader's errors.
  static Future<IgExport> open(List<ByteSource> parts) async {
    final folders = <String, _ThreadFolder>{};
    var html = false, instagram = false;
    for (final part in parts) {
      if (!await ZipIndex.looksLikeZip(part)) {
        throw const FlashbackException(FlashbackErrorCode.notInstagram);
      }
      final index = await ZipIndex.read(part);
      for (final entry in index.entries) {
        final name = entry.name;
        if (name.contains('your_instagram_activity/')) instagram = true;
        if (entry.isDirectory ||
            name.startsWith('__MACOSX/') ||
            name.contains('your_facebook_activity/') ||
            name.contains('your_activity_across_facebook/')) {
          continue;
        }
        final path = _threadPath.firstMatch(name);
        if (path == null) continue;
        instagram = true;
        final message = _messageFile.firstMatch(path[2]!);
        if (message != null && message[2] == 'html') {
          html = true;
          continue;
        }
        // A folder that only holds media is remembered too: its messages
        // must be in a part that was not picked.
        final thread =
            folders.putIfAbsent(path[1]!, () => _ThreadFolder(path[1]!));
        if (message != null) {
          thread.add(int.parse(message[1]!), _MessageFile(index, entry));
        }
      }
    }
    final threads = folders.values.toList();
    if (threads.every((t) => t.files.isEmpty)) {
      throw FlashbackException(html
          ? FlashbackErrorCode.htmlExport
          : instagram
              ? FlashbackErrorCode.missingPart
              : FlashbackErrorCode.noChatInZip);
    }
    return IgExport._(threads);
  }

  /// The conversations, largest first. Per conversation only the beginning of
  /// one message file is read, for its participants; a whole file only when
  /// the name cannot be known otherwise. No message is parsed.
  Future<List<IgConversation>> conversations({
    void Function(int done, int total)? onProgress,
  }) async {
    final heads = <IgThreadHead>[];
    for (var i = 0; i < _threads.length; i++) {
      heads.add(await _head(_threads[i]));
      onProgress?.call(i + 1, _threads.length);
    }
    final owner = _owner(heads);

    final list = <IgConversation>[];
    for (var i = 0; i < _threads.length; i++) {
      final thread = _threads[i];
      final people = heads[i].participants ?? const [];
      final others = [...people];
      if (owner != null) others.remove(owner);

      String? name;
      if (people.length == 2 && owner != null && others.length == 1) {
        name = others.single;
      } else if (thread.files.isNotEmpty) {
        name = heads[i].title ??
            scanThreadHead(await _read(thread.smallest)).title;
      }
      if (name == null || name.trim().isEmpty) {
        name = others.isEmpty
            ? thread.folder.replaceFirst(_folderNumber, '')
            : others.join('، ');
      }
      list.add(IgConversation(
        id: i,
        name: name,
        isGroup: people.length > 2,
        isDeletedAccount: people.length <= 2 && name == deletedAccountName,
        isIncomplete: !thread.isComplete,
        bytes: thread.bytes,
      ));
    }
    // Largest first; equal sizes keep the order of the export.
    return list
      ..sort((a, b) =>
          a.bytes == b.bytes ? a.id - b.id : (a.bytes > b.bytes ? -1 : 1));
  }

  /// The inflated message files of conversation [id], the newest file first.
  /// Nothing is kept: the caller reads them one at a time.
  ///
  /// Throws `missingPart` when a file of the conversation is missing.
  IgThreadFiles thread(int id) {
    final thread = _threads[id];
    if (!thread.isComplete) {
      throw const FlashbackException(FlashbackErrorCode.missingPart);
    }
    return IgThreadFiles._([
      for (final n in thread.numbers) ...thread.files[n]!,
    ], mixed: thread.files.values.any((l) => l.length > 1));
  }

  /// The newest file's list of participants says who is in a conversation.
  static Future<IgThreadHead> _head(_ThreadFolder thread) async {
    if (thread.files.isEmpty) return const IgThreadHead();
    final file = thread.newest;
    final head =
        scanThreadHead(await file.index.readHead(file.entry, _headBytes));
    return head.participants == null
        ? scanThreadHead(await _read(file))
        : head;
  }

  /// The person whose export this is: the one name that is in more
  /// conversations than any other. Null when that is not clear.
  static String? _owner(List<IgThreadHead> heads) {
    final count = <String, int>{};
    for (final head in heads) {
      for (final name in {...?head.participants}) {
        count[name] = (count[name] ?? 0) + 1;
      }
    }
    String? best;
    var most = 1, tied = false;
    count.forEach((name, n) {
      if (n > most) {
        best = name;
        most = n;
        tied = false;
      } else if (n == most) {
        tied = true;
      }
    });
    return tied ? null : best;
  }
}

Future<Uint8List> _read(_MessageFile file) async {
  final source = await file.index.open(file.entry);
  return source.read(0, source.length);
}

/// The message files of one conversation.
class IgThreadFiles {
  IgThreadFiles._(this._files, {required this.mixed});

  final List<_MessageFile> _files;

  /// Files of two different exports: the same message can be in both.
  final bool mixed;

  int get count => _files.length;

  /// The sizes of the files, for the progress.
  int bytesOf(int i) => _files[i].entry.uncompressedSize;

  Future<Uint8List> read(int i) => _read(_files[i]);
}
