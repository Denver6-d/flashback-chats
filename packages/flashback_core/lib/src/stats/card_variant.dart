/// Which summary card a result uses (docs/plan.md, section 6.6, Q1).
enum CardVariant {
  /// WhatsApp with typed media: photos + stickers tile and voice tile.
  typed,

  /// WhatsApp where media types are missing: "media shared" tile and
  /// "most active day" tile.
  untyped,

  /// Instagram: reels tile and voice tile.
  instagram,
}

/// The adaptive-card rule for WhatsApp: typed when at least 90 % of the media
/// messages in the window carry a type, or when there is no media at all
/// (its zeros are truthful).
CardVariant whatsAppCardVariant({
  required int mediaMessages,
  required int untypedMedia,
}) {
  if (mediaMessages == 0) return CardVariant.typed;
  final typed = mediaMessages - untypedMedia;
  return typed * 10 >= mediaMessages * 9
      ? CardVariant.typed
      : CardVariant.untyped;
}
