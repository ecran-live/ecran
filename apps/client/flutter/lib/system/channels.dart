// The names the app's Dart and its Kotlin speak to each other by. Each
// is a door to one thing of Android's own, with one interface of Dart's
// before it; no package stands between.

abstract final class Channels {
  /// The servers of the home's network, as Android's own finder says
  /// them (`Finding.kt`).
  static const String finding = 'live.ecran.app/finding';

  /// What is kept of a server, sealed by a key in Android's keystore
  /// (`Keeping.kt`).
  static const String keeping = 'live.ecran.app/keeping';

  /// What the television is called by its maker (`MainActivity.kt`).
  static const String device = 'live.ecran.app/device';
}
