import '../domain/failure.dart';
import '../phrasebook/phrasebook.dart';

/// What a page has of something it asked for. A failure is already a
/// sentence. What was not asked for yet is no `Loadable` at all.
sealed class Loadable<T> {
  const Loadable();

  T? get value => switch (this) {
        Loaded<T>(:final value) => value,
        _ => null,
      };
}

final class Loading<T> extends Loadable<T> {
  const Loading();
}

final class Loaded<T> extends Loadable<T> {
  const Loaded(this.value);
  @override
  final T value;
}

final class Failed<T> extends Loadable<T> {
  const Failed(this.why);
  final String why;
}

/// Runs `work` and words its outcome, a failure in the language of
/// `failures`. `exactly` is given the failure in English, for the log.
Future<Loadable<T>> outcome<T>(FailurePhrases failures, Future<T> Function() work, {void Function(String)? exactly}) async {
  try {
    return Loaded(await work());
  } on Failure catch (failure) {
    exactly?.call('$failure');
    return Failed(failures.sentence(failure));
  } on NoCatalogue {
    // The server has no catalogue to ask: one sentence, which says what
    // its owner does about it.
    exactly?.call('the server has no catalogue');
    return Failed(failures.noCatalogueYet);
  } on Exception {
    exactly?.call('something unexpected');
    return Failed(failures.somethingUnexpected);
  }
}
