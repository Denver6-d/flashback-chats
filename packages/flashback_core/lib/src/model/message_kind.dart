/// Where a chat came from.
enum ChatSource { whatsapp, instagram }

/// Normalized kind of one message row (docs/plan.md, section 3.3).
enum MessageKind {
  text,
  photo,
  sticker,
  video,
  gif,
  voice,
  audioFile,
  document,
  reel,
  postShare,

  /// A shared Instagram story.
  storyShare,

  /// Any other shared link.
  linkShare,

  /// A share without a link.
  otherShare,
  location,
  contact,

  /// WhatsApp "<Media omitted>": a media message with no type information.
  mediaUnknown,
  call,
  deleted,
  system,

  /// WhatsApp Android empty body: a view-once photo or a call
  /// (indistinguishable). Also the empty line that starts an iPhone album.
  blank;

  /// Photo, sticker, video, gif, voice, audio file, document or untyped media.
  /// Location and contact are not media.
  bool get isMedia => switch (this) {
        photo ||
        sticker ||
        video ||
        gif ||
        voice ||
        audioFile ||
        document ||
        mediaUnknown =>
          true,
        _ => false,
      };

  /// Counted in totals and every other stat. System lines, calls, deleted
  /// messages and blank rows are excluded.
  bool get isCountable => switch (this) {
        system || call || deleted || blank => false,
        _ => true,
      };
}

/// How much media type information an export carried.
enum MediaTyping { full, partial, none }
