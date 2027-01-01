// The pages that join a server, each model against the ports' fakes:
// finding and choosing one, the page with a code, a server with no
// owner, and which server the app is joined to.

import 'dart:async';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/models/no_owner.dart';
import 'package:ecran_kit/models/pair.dart';
import 'package:ecran_kit/models/session.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  final english = Phrasebook.of(AppLanguage.english);
  final romanian = Phrasebook.of(AppLanguage.romanian);
  final home = ServerAddress.typed('192.168.1.20');

  group('finding a server', () {
    ({FindServerModel model, FakeFinding finder, FakeJoining joining, Lines log, Pauses settle}) made([Phrasebook? phrases]) {
      final finder = FakeFinding(), joining = FakeJoining(), log = Lines(), settle = Pauses();
      final model = FindServerModel(finder: finder, joining: joining, log: log, phrases: phrases ?? english, settle: settle.call);
      return (model: model, finder: finder, joining: joining, log: log, settle: settle);
    }

    test('the servers of the home\'s network stand in the list as they are found, and no server is asked', () async {
      final it = made();
      var told = 0;
      it.model.listen(() => told++);
      it.model.look();
      expect(it.model.servers, isEmpty);
      expect(it.model.hasSettled, isFalse);

      it.finder.found.add([FoundServer(name: 'Ecran', address: home)]);
      await settled();
      expect(it.model.servers.single.name, 'Ecran');
      it.finder.found.add([FoundServer(name: 'Ecran', address: home), const FoundServer(name: 'Ecran (2)')]);
      await settled();
      expect(it.model.servers.map((s) => s.name), ['Ecran', 'Ecran (2)']);
      expect(told, 2);
      expect(it.log.lines, ['finding: 1 server(s) on the network', 'finding: 2 server(s) on the network']);
      expect(it.joining.looked, isEmpty);
      expect(it.joining.stood, isEmpty);

      await it.settle.end();
      expect(it.model.hasSettled, isTrue);
    });

    test('the page that is left listens to the network no longer', () async {
      final it = made()..model.look();
      await settled();
      expect(it.finder.listeners, 1);
      it.model.leave();
      await settled();
      expect(it.finder.listeners, 0);
    });

    test('a server that is pressed is asked what it is, then whether it has an owner, and is taken', () async {
      final it = made()..joining.says = [FirstStart.owned];
      final saying = <String?>[];
      it.model.listen(() => saying.add(it.model.asking));
      final chosen = await it.model.choose(FoundServer(name: 'Ecran', address: home));
      expect(chosen!.address, home);
      expect(chosen.name, 'Ecran');
      expect(chosen.called, 'Ecran');
      expect(chosen.stands, FirstStart.owned);
      expect(it.joining.looked, [home.text]);
      expect(it.joining.stood, [home.text]);
      expect(saying, ['Asking Ecran…', null]);
      expect(it.model.problem, isNull);
    });

    test('a server that says it has no owner is taken as that; one that does not say is paired by a code', () async {
      final it = made()..joining.says = [FirstStart.open];
      expect((await it.model.chooseTyped('192.168.1.20'))!.stands, FirstStart.open);
      expect(it.log.lines, contains('joining: 192.168.1.20 says that it has no owner yet'));
      it.joining.says = [];
      expect((await it.model.chooseTyped('192.168.1.20'))!.stands, FirstStart.owned);
    });

    test('one the list has no address for is not asked, and the page says that nothing answers', () async {
      final it = made();
      expect(await it.model.choose(const FoundServer(name: 'Ecran')), isNull);
      expect(it.model.problem, 'No Ecran server answers at Ecran.');
      expect(it.joining.looked, isEmpty);
    });

    test('what was typed is no address, or is outside the home without https: said, and sent to nobody', () async {
      final it = made();
      expect(await it.model.chooseTyped('not an address'), isNull);
      expect(it.model.problem, english.setup.notAnAddress);
      expect(await it.model.chooseTyped('server.example.com'), isNull);
      expect(it.model.problem, english.setup.needsHttps('server.example.com'));
      expect(await it.model.chooseTyped('100.64.0.7'), isNull);
      expect(it.model.problem, english.setup.needsHttps('100.64.0.7'));
      expect(it.joining.looked, isEmpty);

      // A name with a certificate is asked as it is.
      final chosen = await it.model.chooseTyped('https://server.example.com');
      expect(chosen!.called, 'server.example.com');
      expect(it.joining.looked, ['https://server.example.com']);
      expect(it.model.problem, isNull);
    });

    test('why a server was not taken is one sentence, and it is not asked whether it has an owner', () async {
      for (final (fault, said) in [
        (JoiningFault.noServer, 'No Ecran server answers at 192.168.1.20.'),
        (JoiningFault.speaksAnother, english.setup.speaksAnotherAt('192.168.1.20')),
        (JoiningFault.notByThatName, english.setup.notByThatName('192.168.1.20')),
      ]) {
        final it = made()..joining.fault = fault;
        expect(await it.model.chooseTyped('192.168.1.20'), isNull);
        expect(it.model.problem, said);
        expect(it.model.asking, isNull);
        expect(it.joining.stood, isEmpty);
        expect(it.log.lines.single, 'joining: 192.168.1.20 was not taken: ${fault.name}');
      }
    });

    test('the page says it in the language the app speaks', () async {
      final it = made(romanian)..joining.fault = JoiningFault.noServer;
      await it.model.chooseTyped('192.168.1.20');
      expect(it.model.problem, 'Niciun server Ecran nu răspunde la 192.168.1.20.');
    });

    test('while one is asked, a second press is nothing', () async {
      final it = made();
      it.joining.held = Completer<void>();
      final first = it.model.chooseTyped('192.168.1.20');
      await settled();
      expect(it.model.asking, 'Asking 192.168.1.20…');
      expect(await it.model.chooseTyped('192.168.1.21'), isNull);
      expect(await it.model.choose(FoundServer(name: 'Ecran', address: home)), isNull);
      expect(it.joining.looked, [home.text]);
      it.joining.held!.complete();
      expect(await first, isNotNull);
    });
  });

  group('the page with a code', () {
    ({PairModel model, FakeJoining joining}) made(String address, {String? name, Phrasebook? phrases}) {
      final joining = FakeJoining();
      final model = PairModel(
        server: Chosen(address: ServerAddress.typed(address), name: name),
        joining: joining,
        phrases: phrases ?? english,
      );
      return (model: model, joining: joining);
    }

    test('at an address of the home\'s it names the server\'s own machine, and nothing a browser here would open', () {
      final it = made('192.168.1.20');
      expect(it.model.place.onItsMachine, 'http://localhost:32726');
      expect(it.model.place.opens, isNull);
      expect(it.model.place.opensHere, isNull);
      expect(it.model.place.picture, isNull);
    });

    test('at a name with a certificate it names that address', () {
      final it = made('https://server.example.com');
      expect(it.model.place.opens, 'https://server.example.com');
      expect(it.model.place.onItsMachine, isNull);
    });

    test('the code is shown as it comes, and the page goes on once it was typed', () async {
      final it = made('192.168.1.20', name: 'Ecran');
      expect(it.model.code, isNull);
      expect(it.model.status, 'Waiting for the code to be typed');
      final run = it.model.run();
      expect(it.joining.pairedAs, 'Ecran');

      it.joining.pairing!.add(const CodeShown('1234 5678', afterAnother: false));
      await settled();
      expect(it.model.code, '1234 5678');
      expect(it.model.status, 'Waiting for the code to be typed');

      final link = linkTo('192.168.1.20', name: 'Ecran');
      it.joining.pairing!.add(Joined(link));
      expect(await run, link);
    });

    test('what it says under the code: that the server is not answering, and that the code is a new one', () async {
      final it = made('192.168.1.20', name: 'Ecran');
      final run = it.model.run();
      final said = <String>[];
      it.model.listen(() => said.add(it.model.status));

      it.joining.pairing!
        ..add(const CodeShown('1234 5678', afterAnother: false))
        ..add(const Answering(false))
        ..add(const Answering(true))
        ..add(const CodeShown('8765 4321', afterAnother: true))
        ..add(const Answering(false));
      await settled();
      expect(said, [
        'Waiting for the code to be typed',
        'Ecran is not answering. This page keeps asking.',
        'Waiting for the code to be typed',
        'The server was given another code. Here is a new one.',
        'Ecran is not answering. This page keeps asking.',
      ]);
      expect(it.model.code, '8765 4321');
      expect(it.model.isAnswering, isFalse);
      it.model.leave();
      expect(await run, isNull);
    });

    test('a page that is left ends the pairing, and nothing is joined', () async {
      final it = made('192.168.1.20');
      final run = it.model.run();
      it.joining.pairing!.add(const CodeShown('1234 5678', afterAnother: false));
      await settled();
      it.model.leave();
      expect(await run, isNull);
      await settled();
      expect(it.joining.pairingLeft, isTrue);
    });

    test('in Romanian', () async {
      final it = made('192.168.1.20', phrases: romanian);
      expect(it.model.status, 'Se așteaptă scrierea codului');
    });
  });

  group('a server with no owner', () {
    ({NoOwnerModel model, FakeJoining joining, Pauses pause, Lines log}) made(FirstStart stands) {
      final joining = FakeJoining(), pause = Pauses(), log = Lines();
      final model =
          NoOwnerModel(server: Chosen(address: home, name: 'Ecran', stands: stands), joining: joining, log: log, pause: pause.call);
      return (model: model, joining: joining, pause: pause, log: log);
    }

    test('it is asked where it stands again after each pause, and the page gives way once it has its owner', () async {
      final it = made(FirstStart.open)..joining.says = [FirstStart.open, FirstStart.closed, FirstStart.owned];
      var told = 0;
      it.model.listen(() => told++);
      var done = false;
      final watch = it.model.watch().then((owned) => done = owned);
      await settled();
      // Nothing is asked before the first pause is over.
      expect(it.joining.stood, isEmpty);

      await it.pause.end();
      expect(it.joining.stood, hasLength(1));
      expect(it.model.state, FirstStart.open);
      expect(told, 0);

      await it.pause.end();
      expect(it.model.state, FirstStart.closed);
      expect(told, 1);
      expect(done, isFalse);

      await it.pause.end();
      await watch;
      expect(it.model.state, FirstStart.owned);
      expect(done, isTrue);
      expect(it.joining.stood, hasLength(3));
      expect(it.log.lines, ['first start: 192.168.1.20 says that it is closed', 'first start: 192.168.1.20 says that it is owned']);
      // No code is asked for from here, and no word proved.
      expect(it.joining.pairings, 0);
    });

    test('a server that cannot be asked changes nothing, and is asked again', () async {
      final it = made(FirstStart.open);
      final watch = it.model.watch();
      await it.pause.end();
      await it.pause.end();
      expect(it.model.state, FirstStart.open);
      expect(it.joining.stood, hasLength(2));
      it.joining.says = [FirstStart.owned];
      await it.pause.end();
      expect(await watch, isTrue);
    });

    test('a page that is left asks no more', () async {
      final it = made(FirstStart.open)..joining.says = [FirstStart.open];
      final watch = it.model.watch();
      await it.pause.end();
      it.model.leave();
      await it.pause.end();
      expect(await watch, isFalse);
      expect(it.joining.stood, hasLength(1));
    });
  });

  group('the server the app is joined to', () {
    test('with nothing kept the app has no server, and shows nothing before that is known', () async {
      final log = Lines();
      final session = SessionModel(store: FakeStore(), log: log);
      expect(session.hasBegun, isFalse);
      await session.begin();
      expect(session.hasBegun, isTrue);
      expect((session.link, session.parted, session.strange), (null, null, null));
      expect(log.lines, ['session: no server yet']);
    });

    test('what was kept is the server at the next launch', () async {
      final link = linkTo('192.168.1.20');
      final session = SessionModel(store: FakeStore(link), log: Lines());
      await session.begin();
      expect(session.link, link);
    });

    test('a server that was joined is kept; one that cannot be kept holds for the launch, and the log says so', () async {
      final store = FakeStore(), log = Lines();
      final session = SessionModel(store: store, log: log);
      await session.begin();
      final link = linkTo('192.168.1.20');
      await session.connect(link);
      expect(session.link, link);
      expect(store.kept, link);

      store.keeps = false;
      final other = linkTo('192.168.1.21');
      await session.connect(other);
      expect(session.link, other);
      expect(log.lines.last, 'session: the server could not be kept; it holds for this launch only');
    });

    test('a server that took the device back: what opened it is forgotten at once, and the page says which it was', () async {
      final link = linkTo('192.168.1.20', name: 'Ecran');
      final store = FakeStore(link);
      final session = SessionModel(store: store, log: Lines());
      await session.begin();
      await session.part(link);
      expect(session.link, isNull);
      expect(session.parted!.called, 'Ecran');
      expect(session.parted!.credential, isEmpty);
      expect(store.kept!.isParted, isTrue);
      expect(store.kept!.credential, isEmpty);

      // At the next launch it is still the page that says so.
      final next = SessionModel(store: store, log: Lines());
      await next.begin();
      expect(next.link, isNull);
      expect(next.parted!.address, link.address);

      // Joined again, it is the server again.
      await next.connect(link);
      expect((next.link, next.parted), (link, null));
    });

    test('an answer to a server the app has left since changes nothing', () async {
      final old = linkTo('192.168.1.20'), now = linkTo('192.168.1.21');
      final store = FakeStore(old);
      final session = SessionModel(store: store, log: Lines());
      await session.begin();
      await session.connect(now);
      await session.part(old);
      session.anotherAnswers(old);
      expect((session.link, session.parted, session.strange), (now, null, null));
      expect(store.kept, now);
    });

    test('another server at its address: the page says so, and nothing is forgotten', () async {
      final link = linkTo('192.168.1.20');
      final store = FakeStore(link);
      final session = SessionModel(store: store, log: Lines());
      await session.begin();
      session.anotherAnswers(link);
      expect(session.link, isNull);
      expect(session.strange, link);
      expect(store.saved, isEmpty, reason: 'it may be the network somebody is on, and pass');
      expect(store.kept, link);
      expect(store.kept!.credential, isNotEmpty);

      // Somebody asks again, and it is the server as it was.
      session.lookAgain();
      expect((session.link, session.strange), (link, null));
      expect(store.saved, isEmpty);
    });

    test('a server that is forgotten is kept nowhere', () async {
      final store = FakeStore(linkTo('192.168.1.20'));
      final session = SessionModel(store: store, log: Lines());
      await session.begin();
      await session.forget();
      expect(session.link, isNull);
      expect(store.kept, isNull);
    });

    test('what the app holds of a server prints as its host alone', () {
      final link = linkTo('192.168.1.20', name: 'Ecran');
      expect('$link', 'server 192.168.1.20');
      expect('${link.parted}', 'server 192.168.1.20');
    });
  });
}
