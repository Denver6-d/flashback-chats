/// Reasons the app shows a friendly error screen instead of a result.
enum FlashbackErrorCode {
  /// The text does not look like a WhatsApp export.
  notWhatsApp,

  /// A WhatsApp export with no usable messages.
  emptyChat,

  /// More than two people: groups are not supported.
  groupChat,

  /// Only one person ever wrote.
  oneSidedChat,

  /// Dates are not in the Gregorian calendar (for example Hijri).
  nonGregorianCalendar,

  /// The zip is damaged or truncated.
  corruptZip,

  /// The zip is password-protected.
  encryptedZip,

  /// The chat entry uses a compression method we do not read.
  unsupportedZip,

  /// The zip holds no chat text file.
  noChatInZip,

  /// The zip holds several text files and none can be identified as the chat.
  ambiguousChatInZip,

  /// The file is not an Instagram export.
  notInstagram,

  /// An Instagram export in HTML instead of JSON.
  htmlExport,

  /// A part of an Instagram export was not picked: message files are missing.
  missingPart,
}

/// A typed, user-presentable failure. [detail] never contains chat content.
class FlashbackException implements Exception {
  const FlashbackException(this.code, [this.detail]);

  final FlashbackErrorCode code;
  final String? detail;

  @override
  String toString() =>
      'FlashbackException(${code.name}${detail == null ? '' : ': $detail'})';
}
