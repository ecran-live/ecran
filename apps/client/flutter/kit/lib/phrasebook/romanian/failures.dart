import '../../domain/failure.dart';
import '../pages/failures.dart';
import 'device.dart';

class RomanianFailures extends FailurePhrases {
  const RomanianFailures(this.device);
  final RomanianDevice device;

  @override
  String sentence(Failure failure) => switch (failure.kind) {
        FailureKind.timedOut => 'Serverul nu a răspuns în ${failure.number} s.',
        FailureKind.unreachable => 'Nu s-a putut ajunge la server.',
        FailureKind.notSecure =>
          'Nu s-a putut face o conexiune sigură cu ${failure.host}. Certificatul lui poate fi expirat sau pentru alt nume: spune-i celui care administrează serverul.',
        FailureKind.status => 'Serverul a răspuns cu HTTP ${failure.number}.',
        FailureKind.unreadable => 'Serverul a trimis un răspuns pe care aplicația nu îl poate citi.',
        FailureKind.notPaired => '${device.acestFirst} nu mai este asociat cu serverul.',
        FailureKind.guestOver => 'Timpul tău la acest server s-a încheiat. Cere-i celui care te-a invitat încă o zi.',
        FailureKind.askedTooMuch => 'A fost prea mult deodată pentru acest server. Așteaptă puțin și încearcă din nou.',
        FailureKind.anotherServer => 'La adresa unde era serverul răspunde altul.',
        FailureKind.unknownTitle => 'Serverul nu cunoaște acest titlu.',
      };

  @override
  String get somethingUnexpected => 'Ceva neașteptat nu a mers.';
  // The server's pages are in English: the page is named as it is there.
  @override
  String get noCatalogue => 'Serverul acesta nu are încă un catalog.';
  @override
  String get noCatalogueWhatToDo => 'Proprietarul lui adaugă o cheie pe pagina serverului, la „Catalogue”.';
}
