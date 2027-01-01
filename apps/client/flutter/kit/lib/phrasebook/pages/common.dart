/// What several screens say alike.
abstract class CommonPhrases {
  const CommonPhrases();

  String get tryAgain;

  /// Every sentence that holds no name and no number, by its name: what
  /// the tests read, held by them to the getters above.
  Map<String, String> get fixed => {'tryAgain': tryAgain};
}
