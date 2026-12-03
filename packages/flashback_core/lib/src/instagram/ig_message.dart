import '../model/message_kind.dart';
import 'ig_system_lines.dart';
import 'ig_text.dart';

/// One message of a thread file, classified by the keys it has: Instagram
/// writes no `type` field (docs/instagram-formats.md, sections 3 and 5).
class IgMessage {
  const IgMessage({
    required this.utcMs,
    required this.sender,
    required this.kind,
    required this.text,
    this.shareText = '',
  });

  final double utcMs;
  final String sender;

  /// [MessageKind.system] for a reaction, which is not a message.
  final MessageKind kind;

  /// What the sender typed; empty for a line Instagram wrote.
  final String text;

  /// The text of a shared post. Somebody else wrote it, so no stat uses it.
  final String shareText;

  /// Reads one element of `messages`; null when it has no sender or time.
  static IgMessage? from(Object? json) {
    if (json is! Map) return null;
    final time = json['timestamp_ms'];
    final sender = json['sender_name'];
    if (time is! num || sender is! String) return null;

    final raw = json['content'];
    final content = raw is String ? fixMojibake(raw) : '';
    final line = content.isEmpty ? null : igSystemLine(content);
    final share = json['share'];
    final shareText = share is Map ? share['share_text'] : null;

    return IgMessage(
      utcMs: time.toDouble(),
      sender: fixMojibake(sender),
      kind: _kind(json, line, content),
      text: line == null ? content : '',
      shareText: shareText is String ? fixMojibake(shareText) : '',
    );
  }

  static MessageKind _kind(
    Map<Object?, Object?> json,
    IgSystemLine? line,
    String content,
  ) {
    if (json['call_duration'] != null || line == IgSystemLine.call) {
      return MessageKind.call;
    }
    if (line == IgSystemLine.reaction) return MessageKind.system;
    if (_has(json['audio_files'])) return MessageKind.voice;
    if (_has(json['photos'])) return MessageKind.photo;
    if (_has(json['videos'])) return MessageKind.video;
    final share = json['share'];
    if (share is Map) {
      final link = share['link'];
      return link is String ? igShareKind(link) : MessageKind.otherShare;
    }
    // The attachment itself is gone, but a message was sent.
    if (line == IgSystemLine.attachment) return MessageKind.otherShare;
    return content.trim().isEmpty ? MessageKind.blank : MessageKind.text;
  }

  static bool _has(Object? list) => list is List && list.isNotEmpty;
}

/// The kind of a shared link. A reel is a link whose host is instagram.com
/// (or a part of it) and whose path begins with `reel` or `reels`.
MessageKind igShareKind(String link) {
  final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
  if (uri == null) return MessageKind.linkShare;
  final host = uri.host.toLowerCase();
  if (_isHost(host, 'giphy.com')) return MessageKind.gif;
  if (!_isHost(host, 'instagram.com')) return MessageKind.linkShare;
  final List<String> path;
  try {
    path = uri.pathSegments;
  } on FormatException {
    return MessageKind.linkShare; // a broken % escape
  }
  return switch (path.isEmpty ? '' : path.first.toLowerCase()) {
    'reel' || 'reels' => MessageKind.reel,
    'p' => MessageKind.postShare,
    'stories' => MessageKind.storyShare,
    _ => MessageKind.linkShare,
  };
}

bool _isHost(String host, String domain) =>
    host == domain || host.endsWith('.$domain');
