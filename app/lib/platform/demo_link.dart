/// A link that opens a sample chat directly: `?demo=instagram` or
/// `?demo=whatsapp` on the website.
abstract interface class DemoLink {
  /// The value of `demo` in the address the app was opened with, or null.
  String? get requested;

  /// Takes the query out of the address bar without loading the page again:
  /// the sample is closed, and the address is the home's again.
  void clear();
}

/// Android has no address.
class NoDemoLink implements DemoLink {
  const NoDemoLink();

  @override
  String? get requested => null;

  @override
  void clear() {}
}
