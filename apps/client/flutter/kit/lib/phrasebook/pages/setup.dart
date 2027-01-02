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

  /// The list's last entry: a server that is not in it.
  String get anotherServer;

  /// What the field of a typed address is called.
  String get theServersAddress;

  // "Another server": the picture a phone's camera reads, which opens a
  // page this device serves, and the remote's way beside it.
  String get pointYourPhone;
  String get phoneOnTheSameNetwork;

  /// Followed by the address the picture holds, in words.
  String get orOpenOnThePhone;
  String get typeItWithTheRemote;

  // What a phone sent, shown and asked about before anything is sent to
  // it.
  String get connectToThisServer;
  String get aPhoneSentThisAddress;
  String get notThisOne;

  // The page a phone is shown. It names the device as somebody beside it
  // does: "the TV".
  String get phoneAsksTheAddress;
  String get phoneSends;
  String get phoneOnlyTheAddress;
  String get phoneSent;
  String get phoneThenTheDevice;
  String get phoneSendsAnother;

  /// To a phone that sends an address while another is asked about.
  String get phoneAskingAboutAnother;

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
        'anotherServer': anotherServer,
        'theServersAddress': theServersAddress,
        'pointYourPhone': pointYourPhone,
        'phoneOnTheSameNetwork': phoneOnTheSameNetwork,
        'orOpenOnThePhone': orOpenOnThePhone,
        'typeItWithTheRemote': typeItWithTheRemote,
        'connectToThisServer': connectToThisServer,
        'aPhoneSentThisAddress': aPhoneSentThisAddress,
        'notThisOne': notThisOne,
        'phoneAsksTheAddress': phoneAsksTheAddress,
        'phoneSends': phoneSends,
        'phoneOnlyTheAddress': phoneOnlyTheAddress,
        'phoneSent': phoneSent,
        'phoneThenTheDevice': phoneThenTheDevice,
        'phoneSendsAnother': phoneSendsAnother,
        'phoneAskingAboutAnother': phoneAskingAboutAnother,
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
