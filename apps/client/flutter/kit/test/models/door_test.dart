// The first page's other way to a server: a door a phone comes in by.
// When it is open, what a phone is told, what the page shows of what was
// sent, and that nothing is sent to an address before it is asked for.

import 'dart:async';

import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:ecran_kit/picture/picture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  final english = Phrasebook.of(AppLanguage.english);
  final romanian = Phrasebook.of(AppLanguage.romanian);

  ({FindServerModel model, FakeDoor door, FakeJoining joining, Lines log}) made({Phrasebook? phrases, bool withADoor = true}) {
    final door = FakeDoor(), joining = FakeJoining(), log = Lines();
    final model = FindServerModel(
      finder: FakeFinding(),
      joining: joining,
      log: log,
      phrases: phrases ?? english,
      door: withADoor ? door : null,
      settle: Pauses().call,
    );
    return (model: model, door: door, joining: joining, log: log);
  }

  test('nothing listens until "Another server" is pressed; the press opens the door once, and the picture is of its address', () async {
    final it = made();
    it.model.look();
    await settled();
    expect(it.door.opened, 0);
    expect(it.model.door, isNull);

    var told = 0;
    it.model.listen(() => told++);
    expect(await it.model.another(), isTrue);
    expect(it.door.opened, 1);
    expect(it.model.door!.address, 'http://192.168.1.57:41873/k7m2q9x1');
    expect(it.model.door!.shown, '192.168.1.57:41873/k7m2q9x1');
    expect(it.model.picture!.rows, PhonePicture.of('http://192.168.1.57:41873/k7m2q9x1')!.rows);
    expect(told, 1);
    expect(await it.model.another(), isTrue);
    expect(it.door.opened, 1, reason: 'a door that is open is not opened again');
    expect(it.log.lines, ['the door: open']);
    expect(it.joining.looked, isEmpty);
  });

  test('where this device cannot listen, or was handed no door, the press says so and nothing shows', () async {
    final none = made(withADoor: false);
    expect(await none.model.another(), isFalse);
    expect(none.model.door, isNull);

    final it = made()..door.opens = false;
    var told = 0;
    it.model.listen(() => told++);
    expect(await it.model.another(), isFalse);
    expect(it.model.door, isNull);
    expect(it.model.picture, isNull);
    expect(told, 0);
    expect(it.log.lines, ['the door: this device cannot listen']);
  });

  test('a second press while the door is opened opens no second one', () async {
    final it = made();
    it.door.held = Completer<void>();
    final first = it.model.another();
    expect(await it.model.another(), isFalse);
    it.door.held!.complete();
    expect(await first, isTrue);
    expect(it.door.opened, 1);
  });

  test('what a phone sent is shown and asked about, and nothing is sent to it', () async {
    final it = made();
    await it.model.another();
    var told = 0;
    it.model.listen(() => told++);
    expect(it.door.phoneSends(' 192.168.1.20 '), isNull, reason: 'the phone is told that it was sent');
    expect(it.model.sent!.shown, '192.168.1.20');
    expect(it.model.sent!.text, 'http://192.168.1.20:32726');
    expect(told, 1);
    expect(it.joining.looked, isEmpty);
    expect(it.joining.stood, isEmpty);
    expect(it.log.lines.last, 'the door: a phone sent an address');
    expect(it.log.lines.join(), isNot(contains('192.168.1.20')), reason: 'what somebody typed is in no line');
  });

  test('what a phone sent is held by the rule a typed address is held by: what is none is said on the phone, and the page shows nothing', () async {
    final it = made();
    await it.model.another();
    var told = 0;
    it.model.listen(() => told++);
    expect(it.door.phoneSends('not an address'), english.setup.notAnAddress);
    expect(it.door.phoneSends(''), english.setup.notAnAddress);
    expect(it.door.phoneSends('server.example.com'), english.setup.needsHttps('server.example.com'));
    expect(it.door.phoneSends('http://user:word@192.168.1.20'), english.setup.notAnAddress);
    expect(it.model.sent, isNull);
    expect(it.model.problem, isNull);
    expect(told, 0);

    // What follows the host and the port is let go: an invitation's link
    // pasted whole leaves its last part nowhere on this device.
    expect(it.door.phoneSends('https://server.example.com/invite/aaaabbbbccccdddd'), isNull);
    expect(it.model.sent!.text, 'https://server.example.com');
    expect(it.model.sent!.shown, 'server.example.com');
  });

  test('while one address is asked about, a second phone changes nothing and is told so', () async {
    final it = made();
    await it.model.another();
    expect(it.door.phoneSends('192.168.1.20'), isNull);
    var told = 0;
    it.model.listen(() => told++);
    expect(it.door.phoneSends('192.168.1.99'), english.setup.phoneAskingAboutAnother);
    expect(it.model.sent!.shown, '192.168.1.20');
    expect(told, 0);
  });

  test('"Connect" asks the address as one that was typed, and it is taken; a phone that sends meanwhile is told to wait', () async {
    final it = made();
    await it.model.another();
    it.door.phoneSends('192.168.1.20');
    it.joining.held = Completer<void>();
    final asked = it.model.connect();
    await settled();
    expect(it.model.sent, isNull);
    expect(it.model.asking, 'Asking 192.168.1.20…');
    expect(it.door.phoneSends('192.168.1.99'), english.setup.phoneAskingAboutAnother);
    expect(await it.model.connect(), isNull, reason: 'a second press is nothing');
    it.joining.held!.complete();
    final chosen = await asked;
    expect(chosen!.address.text, 'http://192.168.1.20:32726');
    expect(chosen.name, isNull);
    expect(it.joining.looked, ['http://192.168.1.20:32726']);
    expect(it.door.closed, 0, reason: 'the door is shut when the page goes');
    it.model.leave();
    expect(it.door.closed, 1);
  });

  test('one that does not answer is said under the picture, the door stays open, and a phone may send another', () async {
    final it = made()..joining.fault = JoiningFault.noServer;
    await it.model.another();
    it.door.phoneSends('192.168.1.20');
    expect(await it.model.connect(), isNull);
    expect(it.model.problem, 'No Ecran server answers at 192.168.1.20.');
    expect(it.model.sent, isNull);
    expect(it.model.door, isNotNull);
    expect(it.door.closed, 0);
    it.joining.fault = null;
    expect(it.door.phoneSends('192.168.1.21'), isNull);
    expect(it.model.problem, isNull, reason: 'the new one is asked about, and the old one\'s sentence is gone');
    expect((await it.model.connect())!.address.shown, '192.168.1.21');
  });

  test('"Not this one" lets the address go, and nobody was asked', () async {
    final it = made();
    await it.model.another();
    it.door.phoneSends('192.168.1.20');
    var told = 0;
    it.model.listen(() => told++);
    it.model.notThisOne();
    expect(it.model.sent, isNull);
    expect(it.model.door, isNotNull);
    expect(told, 1);
    expect(await it.model.connect(), isNull, reason: 'there is nothing to connect to');
    expect(it.joining.looked, isEmpty);
    it.model.notThisOne();
    expect(told, 1);
    expect(it.door.phoneSends('192.168.1.21'), isNull, reason: 'another may be sent');
  });

  test('the door is shut when the remote\'s way is chosen, and what was sent goes with it', () async {
    final it = made();
    await it.model.another();
    it.door.phoneSends('192.168.1.20');
    var told = 0;
    it.model.listen(() => told++);
    it.model.shut();
    expect(it.door.closed, 1);
    expect((it.model.door, it.model.picture, it.model.sent), (null, null, null));
    expect(told, 1);
    it.model.shut();
    expect(it.door.closed, 1);
    expect(it.log.lines.last, 'the door: shut');
    expect(it.door.phoneSends('192.168.1.21'), english.setup.phoneAskingAboutAnother, reason: 'a door that is shut takes nothing');
    expect(it.model.sent, isNull);

    // Opened again, its address is another.
    expect(await it.model.another(), isTrue);
    expect(it.model.door!.shown, '192.168.1.57:41873/k7m2q9x2');
  });

  test('the page that is left shuts the door; one that was left while the door was opened leaves nothing listening', () async {
    final it = made();
    await it.model.another();
    it.model.leave();
    expect(it.door.closed, 1);
    expect(it.model.door, isNull);
    expect(await it.model.another(), isFalse);
    expect(it.door.opened, 1);

    final late = made();
    late.door.held = Completer<void>();
    final opening = late.model.another();
    late.model.leave();
    late.door.held!.complete();
    expect(await opening, isFalse);
    expect(late.door.opened, 1);
    expect(late.door.closed, 1);
    expect(late.model.door, isNull);
  });

  test('the phone\'s page is handed its words in the language the app speaks', () async {
    final it = made();
    await it.model.another();
    final page = it.door.page!;
    expect(page.language, 'en');
    expect(page.asks, 'Your server\'s address, for the TV');
    expect(page.send, 'Send to the TV');
    expect(page.hint, english.setup.phoneOnlyTheAddress);
    expect(page.sent, 'Sent. Look at the TV.');
    expect(page.then, 'The TV shows the address and asks before it connects.');
    expect(page.another, 'Send another address');

    final ro = made(phrases: romanian);
    await ro.model.another();
    expect(ro.door.page!.language, 'ro');
    expect(ro.door.page!.send, 'Trimite la televizor');
    expect(ro.door.page!.sent, 'Trimisă. Uită-te la televizor.');
    expect(ro.door.phoneSends('nicio adresă'), romanian.setup.notAnAddress);
  });
}
