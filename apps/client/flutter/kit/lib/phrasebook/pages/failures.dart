import '../../domain/failure.dart';

/// Why the server could not be asked, or what it answered in place of an
/// answer.
abstract class FailurePhrases {
  const FailurePhrases();

  String sentence(Failure failure);

  /// A failure of no kind the app knows.
  String get somethingUnexpected;

  /// The server has no catalogue to ask.
  String get noCatalogue;

  /// What its owner does about it.
  String get noCatalogueWhatToDo;

  /// The two in one: said in place of the rows of the Series, Films and
  /// Anime pages.
  String get noCatalogueYet => '$noCatalogue $noCatalogueWhatToDo';

  Map<String, String> get fixed => {
        'somethingUnexpected': somethingUnexpected,
        'noCatalogue': noCatalogue,
        'noCatalogueWhatToDo': noCatalogueWhatToDo,
      };
}
