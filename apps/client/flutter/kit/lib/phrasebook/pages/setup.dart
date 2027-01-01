/// The first page of a device that has no server yet, the page with a
/// code, and the pages of a server that cannot be gone on with.
abstract class SetupPhrases {
  const SetupPhrases();

  String get connectToYourServer;
  String get connect;

  // The servers of the home's network, and an address typed.
  String get onYourNetwork;
  String get lookingForServers;
  String get noServerFoundYet;
  String get typeAnAddress;

  /// What the field of a typed address is called.
  String get theServersAddress;

  /// `who`: a server's name, or the address typed.
  String asking(String who);
  String get notAnAddress;
  String needsHttps(String host);
  String noServerAt(String who);
  String speaksAnotherAt(String who);
  String notByThatName(String host);

  // The code.
  String get pairThisDevice;
  String get onAPhoneOrComputerOpen;
  String get thenTypeThisCode;

  /// At an address of the home's, where a browser on another machine is
  /// shown no page of the server's: where on the server's pages the code
  /// is typed, and the two ways those pages open. The second is followed
  /// by the address a browser on the server's own machine opens.
  String get typeThisCodeAtThePages;
  String get thePagesOpenInEcran;
  String get orOnTheServersOwnMachine;
  String get ifYouWereInvited;
  String get waitingForTheCode;
  String get thatWasAnotherCode;
  String notAnswering(String who);
  String get chooseAnotherServer;

  // A server with no owner yet, on a device that shows no page to make
  // it somebody's at.
  String get noOwnerYet;
  String get makeItYoursElsewhere;

  // A server that took this device back.
  String noLongerPairedWith(String who);
  String get whyNoLongerPaired;
  // Another server at its address.
  String anotherAnswersFor(String who);
  String get whyAnotherAnswers;
  // Either way.
  String get pairAgain;

  Map<String, String> get fixed => {
        'connectToYourServer': connectToYourServer,
        'connect': connect,
        'onYourNetwork': onYourNetwork,
        'lookingForServers': lookingForServers,
        'noServerFoundYet': noServerFoundYet,
        'typeAnAddress': typeAnAddress,
        'theServersAddress': theServersAddress,
        'notAnAddress': notAnAddress,
        'pairThisDevice': pairThisDevice,
        'onAPhoneOrComputerOpen': onAPhoneOrComputerOpen,
        'thenTypeThisCode': thenTypeThisCode,
        'typeThisCodeAtThePages': typeThisCodeAtThePages,
        'thePagesOpenInEcran': thePagesOpenInEcran,
        'orOnTheServersOwnMachine': orOnTheServersOwnMachine,
        'ifYouWereInvited': ifYouWereInvited,
        'waitingForTheCode': waitingForTheCode,
        'thatWasAnotherCode': thatWasAnotherCode,
        'chooseAnotherServer': chooseAnotherServer,
        'noOwnerYet': noOwnerYet,
        'makeItYoursElsewhere': makeItYoursElsewhere,
        'whyNoLongerPaired': whyNoLongerPaired,
        'whyAnotherAnswers': whyAnotherAnswers,
        'pairAgain': pairAgain,
      };
}
