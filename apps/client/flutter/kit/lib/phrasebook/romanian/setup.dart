import '../pages/setup.dart';
import 'device.dart';

class RomanianSetup extends SetupPhrases {
  const RomanianSetup(this.device);
  final RomanianDevice device;

  @override
  String get connectToYourServer => 'Conectează-te la serverul tău';
  @override
  String get connect => 'Conectează';

  @override
  String get onYourNetwork => 'În rețeaua ta';
  @override
  String get lookingForServers => 'Se caută servere…';
  @override
  String get noServerFoundYet =>
      'Încă nu s-a găsit niciun server. Trebuie să fie pornit și în aceeași rețea cu ${device.acest}.';
  @override
  String get typeAnAddress => 'Scrie o adresă';
  @override
  String get theServersAddress => 'Adresa serverului';
  @override
  String asking(String who) => 'Se întreabă $who…';
  @override
  String get notAnAddress =>
      'Aceasta nu este o adresă. O adresă are patru numere cu puncte între ele, ca aceea cu care se deschide pagina serverului.';
  @override
  String needsHttps(String host) =>
      '$host nu este în rețeaua ta de acasă. O adresă din afara ei trebuie să înceapă cu https://';
  @override
  String noServerAt(String who) => 'Niciun server Ecran nu răspunde la $who.';
  @override
  String speaksAnotherAt(String who) =>
      'Serverul de la $who are altă versiune decât cea pe care o înțelege aplicația. Actualizează-l pe cel mai vechi dintre ele.';
  @override
  String notByThatName(String host) => 'Serverul nu răspunde la numele $host. Scrie adresa lui în numere.';

  @override
  String get pairThisDevice => 'Asociază ${device.acest}';
  @override
  String get onAPhoneOrComputerOpen => 'Pe un telefon sau calculator, deschide';
  // The server's pages are in English: their words stand as they are there.
  @override
  String get thenTypeThisCode => 'Conectează-te, alege Devices, apoi Pair a device, și scrie acest cod';
  @override
  String get typeThisCodeAtThePages => 'Scrie acest cod în paginile serverului, la Devices, apoi Pair a device';
  @override
  String get thePagesOpenInEcran =>
      'Paginile serverului se deschid în Ecran pe un Mac, un iPhone sau un iPad al casei: în setările lui, „Administrează acest server…”';
  @override
  String get orOnTheServersOwnMachine => 'Sau într-un browser pe calculatorul serverului, la';
  @override
  String get ifYouWereInvited => 'Te-a invitat cineva? Scrie-l pe pagina deschisă de linkul primit.';
  @override
  String get waitingForTheCode => 'Se așteaptă scrierea codului';
  @override
  String get thatWasAnotherCode => 'Serverul a primit alt cod. Iată unul nou.';
  @override
  String notAnswering(String who) => '$who nu răspunde. Pagina continuă să întrebe.';
  @override
  String get chooseAnotherServer => 'Alege alt server';

  @override
  String get noOwnerYet => 'Acest server nu are încă un proprietar';
  @override
  String get makeItYoursElsewhere =>
      'Fă-l al tău din Ecran pe un Mac, un iPhone sau un iPad, sau într-un browser pe calculatorul serverului. ${device.acestFirst} îi arată apoi codul.';

  @override
  String noLongerPairedWith(String who) => '${device.acestFirst} nu mai este asociat cu $who';
  @override
  String get whyNoLongerPaired =>
      'A fost scos din lista de dispozitive a serverului. Asociază-l din nou ca să vizionezi mai departe.';
  @override
  String anotherAnswersFor(String who) => 'Alt server răspunde în locul lui $who';
  @override
  String get whyAnotherAnswers =>
      '${device.acestFirst} nu a fost asociat cu el și nu i-a trimis nimic. Dacă al tău a fost instalat din nou, asociază din nou. Dacă nu, verifică la ce rețea este conectat ${device.acest}.';
  @override
  String get pairAgain => 'Asociază din nou';
}
