import '../pages/setup.dart';
import 'device.dart';

class EnglishSetup extends SetupPhrases {
  const EnglishSetup(this.device);
  final EnglishDevice device;

  @override
  String get connectToYourServer => 'Connect to your server';
  @override
  String get connect => 'Connect';

  @override
  String get onYourNetwork => 'On your network';
  @override
  String get lookingForServers => 'Looking for servers…';
  @override
  String get noServerFoundYet => 'No server found yet. It has to be running, and on the same network as ${device.thisOne}.';
  @override
  String get anotherServer => 'Another server';
  @override
  String get theServersAddress => 'The server\'s address';

  @override
  String get pointYourPhone => 'Point your phone\'s camera at the picture, and type your server\'s address on the phone.';
  @override
  String get phoneOnTheSameNetwork => 'Your phone has to be on the same network as ${device.thisOne}.';
  @override
  String get orOpenOnThePhone => 'Or open on the phone:';
  @override
  String get typeItWithTheRemote => 'Type it with the remote';

  @override
  String get connectToThisServer => 'Connect to this server?';
  @override
  String get aPhoneSentThisAddress => 'A phone on your network sent this address.';
  @override
  String get notThisOne => 'Not this one';

  @override
  String get phoneAsksTheAddress => 'Your server\'s address, for ${device.theOne}';
  @override
  String get phoneSends => 'Send to ${device.theOne}';
  @override
  String get phoneOnlyTheAddress =>
      'Only the address, as the server\'s own page is opened with: four numbers with dots between them, or a name that begins with https://';
  @override
  String get phoneSent => 'Sent. Look at ${device.theOne}.';
  @override
  String get phoneThenTheDevice => '${device.theFirst} shows the address and asks before it connects.';
  @override
  String get phoneSendsAnother => 'Send another address';
  @override
  String get phoneAskingAboutAnother =>
      '${device.theFirst} is asking about another address. Answer it there first, then send this one again.';
  @override
  String asking(String who) => 'Asking $who…';
  @override
  String get notAnAddress =>
      'That is not an address. One is four numbers with dots between them, as the server\'s own page is opened with.';
  @override
  String needsHttps(String host) => '$host is not on your home network. An address outside it has to begin with https://';
  @override
  String noServerAt(String who) => 'No Ecran server answers at $who.';
  @override
  String speaksAnotherAt(String who) =>
      'The server at $who is of another version than this app understands. Update the one that is older.';
  @override
  String notByThatName(String host) => 'The server does not answer to the name $host. Type its address in numbers.';

  @override
  String get pairThisDevice => 'Pair ${device.thisOne}';
  @override
  String get onAPhoneOrComputerOpen => 'On a phone or computer, open';
  @override
  String get thenTypeThisCode => 'Sign in, choose Devices, then Pair a device, and type this code';
  @override
  String get typeThisCodeAtThePages => 'Type this code at the server\'s pages, under Devices, then Pair a device';
  @override
  String get thePagesOpenInEcran =>
      'The server\'s pages open in Ecran on a Mac, an iPhone or an iPad of the home: in its settings, “Manage this server…”';
  @override
  String get orOnTheServersOwnMachine => 'Or in a browser on the server\'s own machine, at';
  @override
  String get ifYouWereInvited => 'Invited by somebody? Type it on the page your link opened.';
  @override
  String get waitingForTheCode => 'Waiting for the code to be typed';
  @override
  String get thatWasAnotherCode => 'The server was given another code. Here is a new one.';
  @override
  String notAnswering(String who) => '$who is not answering. This page keeps asking.';
  @override
  String get chooseAnotherServer => 'Choose another server';

  @override
  String get noOwnerYet => 'This server has no owner yet';
  @override
  String get makeItYoursElsewhere =>
      'Make it yours from Ecran on a Mac, an iPhone or an iPad, or in a browser on the server\'s own machine. ${device.thisFirst} then shows its code.';

  @override
  String noLongerPairedWith(String who) => '${device.thisFirst} is no longer paired with $who';
  @override
  String get whyNoLongerPaired => 'It was taken off the server\'s list of devices. Pair it again to go on watching.';
  @override
  String anotherAnswersFor(String who) => 'Another server answers in place of $who';
  @override
  String get whyAnotherAnswers =>
      '${device.thisFirst} was not paired with it, and sent it nothing. If yours was set up anew, pair again. If not, check which network ${device.thisOne} is on.';
  @override
  String get pairAgain => 'Pair again';
}
