import '../../domain/failure.dart';
import '../pages/failures.dart';
import 'device.dart';

class EnglishFailures extends FailurePhrases {
  const EnglishFailures(this.device);
  final EnglishDevice device;

  @override
  String sentence(Failure failure) => switch (failure.kind) {
        FailureKind.timedOut => 'The server did not answer within ${failure.number} s.',
        FailureKind.unreachable => 'The server could not be reached.',
        FailureKind.notSecure =>
          'No secure connection could be made to ${failure.host}. Its certificate may be over, or for another name: tell whoever runs the server.',
        FailureKind.status => 'The server answered HTTP ${failure.number}.',
        FailureKind.unreadable => 'The server sent an answer this app cannot read.',
        FailureKind.notPaired => '${device.thisFirst} is no longer paired with the server.',
        FailureKind.guestOver => 'Your time at this server is over. Ask whoever invited you for another day.',
        FailureKind.askedTooMuch => 'That was too much in a row for this server. Wait a moment and try again.',
        FailureKind.anotherServer => 'Another server answers where the server did.',
        FailureKind.unknownTitle => 'The server does not know this title.',
      };

  @override
  String get somethingUnexpected => 'Something unexpected went wrong.';
  @override
  String get noCatalogue => 'This server has no catalogue yet.';
  @override
  String get noCatalogueWhatToDo => 'Its owner adds a key at the server’s page, under “Catalogue”.';
}
