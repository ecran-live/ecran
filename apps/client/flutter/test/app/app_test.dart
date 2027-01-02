// The app whole, over fakes: which page shows by where the session
// stands, from a first launch to a television that is paired, and what
// the remote's Back does on each.

import 'dart:async';

import 'package:ecran/app/app.dart';
import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';

void main() {
  late Fakes fakes;
  late List<String> toldTheSystem;

  Future<void> launch(WidgetTester tester) async {
    onATelevision(tester);
    toldTheSystem = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      toldTheSystem.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(EcranApp(root: fakes.root));
    await tester.pump();
    await tester.pump();
  }

  Future<void> finds(WidgetTester tester, String name, String numbers) async {
    fakes.finding.found.add([FoundServer(name: name, address: ServerAddress.typed(numbers))]);
    await tester.pump();
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  /// Back, as Android hands it to the app: whether the app took it.
  Future<bool> back(WidgetTester tester) async {
    final took = await tester.binding.handlePopRoute();
    await settle(tester);
    return took as bool? ?? !toldTheSystem.contains('SystemNavigator.pop');
  }

  bool shows(String name) => find.byKey(ValueKey(name)).evaluate().isNotEmpty;

  setUp(() => fakes = Fakes());

  testWidgets('a first launch: a server is picked, its code shows, and once it is typed the television is paired and kept', (tester) async {
    await launch(tester);
    expect(toldTheSystem, contains('SystemNavigator.setFrameworkHandlesBack'));
    await finds(tester, 'Ecran', '192.168.1.20');
    expect(focused(), 'find.server.Ecran');
    await centre(tester);
    await settle(tester);
    expect(fakes.joining.looked, ['http://192.168.1.20:32726']);
    expect(shows('pair.code'), isTrue);
    expect(focused(), 'pair.another');
    expect(fakes.finding.listeners, 0, reason: 'the network is looked through while its page shows, and no longer');

    fakes.joining.pairing!.add(const CodeShown('1234 5678', afterAnother: false));
    await settle(tester);
    expect(said(tester, 'pair.code'), '1234 5678');
    final link = linkTo('192.168.1.20', name: 'Ecran');
    fakes.joining.pairing!.add(Joined(link));
    await settle(tester);
    expect(shows('library'), isTrue);
    expect(shows('pair.code'), isFalse);
    expect(fakes.store.kept, link);
    expect(fakes.joining.pairingLeft, isTrue);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a first launch by a phone: "Another server", the address a phone sent, "Connect", the code, and the door shut behind it', (tester) async {
    await launch(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(focused(), 'find.another');
    await centre(tester);
    await settle(tester);
    expect(shows('find.picture'), isTrue);
    expect(fakes.door.phoneSends('https://server.example.com'), isNull);
    await settle(tester);
    expect(focused(), 'find.connect');
    expect(fakes.joining.looked, isEmpty);
    await centre(tester);
    await settle(tester);
    expect(fakes.joining.looked, ['https://server.example.com']);
    expect(shows('pair.code'), isTrue);
    expect(fakes.door.closed, 1, reason: 'nothing listens once the first page is gone');
    expect(fakes.door.phoneSends('192.168.1.99'), isNotNull);

    // Back from the code: the list again, and no door until it is asked for.
    expect(await back(tester), isTrue);
    expect(shows('find.another'), isTrue);
    expect(fakes.door.opened, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Back from the picture is the list, and Back from the list leaves the app', (tester) async {
    await launch(tester);
    await tester.pump(const Duration(seconds: 2));
    await centre(tester);
    await settle(tester);
    expect(shows('find.picture'), isTrue);
    expect(await back(tester), isTrue);
    expect(shows('find.picture'), isFalse);
    expect(fakes.door.closed, 1);
    expect(toldTheSystem, isNot(contains('SystemNavigator.pop')));
    await back(tester);
    expect(toldTheSystem, contains('SystemNavigator.pop'));
  });

  testWidgets('Back on the code\'s page chooses another server, and Back on the first page leaves the app', (tester) async {
    await launch(tester);
    await finds(tester, 'Ecran', '192.168.1.20');
    await centre(tester);
    await settle(tester);
    expect(shows('pair.code'), isTrue);
    expect(await back(tester), isTrue);
    expect(shows('pair.code'), isFalse);
    expect(shows('find.another'), isTrue);
    expect(fakes.joining.pairingLeft, isTrue);
    expect(toldTheSystem, isNot(contains('SystemNavigator.pop')));
    await back(tester);
    expect(toldTheSystem, contains('SystemNavigator.pop'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a server with no owner says its sentence, and shows its code once it has one', (tester) async {
    fakes.joining.says = [FirstStart.open, FirstStart.open, FirstStart.owned];
    await launch(tester);
    await finds(tester, 'Ecran', '192.168.1.20');
    await centre(tester);
    await settle(tester);
    expect(shows('no-owner.title'), isTrue);
    expect(fakes.joining.pairings, 0, reason: 'no code is asked for of a server with no owner');
    await tester.pump(const Duration(seconds: 5));
    expect(shows('no-owner.title'), isTrue);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(shows('pair.code'), isTrue);
    expect(fakes.joining.pairings, 1);
  });

  testWidgets('a server that took the television back: one page, and "Pair again" shows its code at once', (tester) async {
    fakes = Fakes(store: FakeStore(linkTo('192.168.1.20', name: 'Ecran').parted));
    await launch(tester);
    expect(said(tester, 'parted.title'), english.setup.noLongerPairedWith('Ecran'));
    expect(focused(), 'parted.again');
    await centre(tester);
    await settle(tester);
    expect(shows('pair.code'), isTrue);
    expect(fakes.joining.pairings, 1);
    expect(fakes.joining.pairedAs, 'Ecran');
    expect(fakes.joining.looked, isEmpty, reason: 'it is the server the television was paired with: its code is asked for at once');
    fakes.joining.pairing!.add(Joined(linkTo('192.168.1.20', name: 'Ecran')));
    await settle(tester);
    expect(shows('library'), isTrue);
  });

  testWidgets('a television that is paired shows no page of a first launch, not for a moment', (tester) async {
    final held = Completer<ServerLink?>();
    fakes = Fakes(store: _SlowStore(held.future));
    await launch(tester);
    expect(shows('find.another'), isFalse, reason: 'what was kept is not read yet');
    held.complete(linkTo('192.168.1.20'));
    await settle(tester);
    expect(shows('library'), isTrue);
    expect(shows('find.another'), isFalse);
    expect(fakes.finding.listeners, 0);
  });

  testWidgets('another server at its address: the page says so, nothing is forgotten, and coming back to the app asks again', (tester) async {
    final link = linkTo('192.168.1.20', name: 'Ecran');
    fakes = Fakes(store: FakeStore(link));
    await launch(tester);
    expect(shows('library'), isTrue);
    fakes.root.session.anotherAnswers(link);
    await settle(tester);
    expect(said(tester, 'parted.title'), english.setup.anotherAnswersFor('Ecran'));
    expect(fakes.store.kept, link);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(shows('library'), isTrue);
  });
  testWidgets('the library is made with the server the television is paired with, and asks it at once', (tester) async {
    final link = linkTo('192.168.1.20', name: 'Ecran');
    fakes = Fakes(store: FakeStore(link));
    await launch(tester);
    expect(fakes.joinedTo, [link]);
    expect(fakes.pictures.library, same(fakes.library));
    expect(fakes.pictures.language, AppLanguage.english);
    expect(fakes.library.asked.toSet(), {'shelves home', 'rows'});
    expect(fakes.pictures.forgotten, 0, reason: 'what is kept of its pictures stays over a launch');
  });

  testWidgets('a server that took the television back is told by whichever ask met it: its page shows, and the library is ended', (tester) async {
    final link = linkTo('192.168.1.20', name: 'Ecran');
    fakes = Fakes(store: FakeStore(link));
    await launch(tester);
    expect(shows('library'), isTrue);
    fakes.parted!();
    await settle(tester);
    expect(said(tester, 'parted.title'), english.setup.noLongerPairedWith('Ecran'));
    expect(shows('library'), isFalse);
    expect(fakes.store.kept!.isParted, isTrue, reason: 'what opened the server is forgotten at once');
    expect(fakes.library.closed, isTrue);
    expect(fakes.pictures.library, isNull, reason: 'no picture is asked of a server the app has left');
  });

  testWidgets('another server at the address, met by an ask: the page says so, and the library is ended with nothing forgotten', (tester) async {
    final link = linkTo('192.168.1.20', name: 'Ecran');
    fakes = Fakes(store: FakeStore(link));
    await launch(tester);
    fakes.another!();
    await settle(tester);
    expect(said(tester, 'parted.title'), english.setup.anotherAnswersFor('Ecran'));
    expect(fakes.store.kept, link);
    expect(fakes.library.closed, isTrue);
  });

  testWidgets('a pairing throws away the pictures kept of another server before its library is made', (tester) async {
    await launch(tester);
    await finds(tester, 'Ecran', '192.168.1.20');
    await centre(tester);
    await settle(tester);
    expect(fakes.pictures.forgotten, 0);
    fakes.joining.pairing!.add(Joined(linkTo('192.168.1.20', name: 'Ecran')));
    await settle(tester);
    expect(shows('library'), isTrue);
    expect(fakes.pictures.forgotten, 1);
    expect(fakes.joinedTo, hasLength(1));
    // (The two seconds the network was looked through.)
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Back in the library opens the side bar, and Back there leaves the app', (tester) async {
    fakes = Fakes(store: FakeStore(linkTo('192.168.1.20', name: 'Ecran')));
    await launch(tester);
    expect(shows('sidebar.focus'), isFalse);
    expect(await back(tester), isTrue);
    expect(shows('sidebar.focus'), isTrue);
    expect(await back(tester), isFalse);
  });
}

class _SlowStore extends FakeStore {
  _SlowStore(this._kept);
  final Future<ServerLink?> _kept;

  @override
  Future<ServerLink?> load() => _kept;
}
