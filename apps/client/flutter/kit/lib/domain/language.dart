// The languages the app speaks, and which of them a device's own
// language is.

enum AppLanguage {
  english('en', 'English'),
  romanian('ro', 'Română');

  const AppLanguage(this.code, this.ownName);

  /// Two letters, as a server is asked in it.
  final String code;

  /// What the language calls itself.
  final String ownName;

  /// The language of a device that says `tag` of its own (`ro-RO`,
  /// `en_GB`): that one where the app speaks it, English where it does
  /// not.
  static AppLanguage of(String tag) {
    final two = tag.trim().toLowerCase().split(RegExp('[-_]')).first;
    for (final language in values) {
      if (language.code == two) return language;
    }
    return english;
  }
}
