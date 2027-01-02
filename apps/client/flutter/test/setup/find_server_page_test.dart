// The first page, under a remote: what has the focus, what a press of
// the centre does, and what the page says.

import 'dart:async';

import 'package:ecran/app/back.dart';
import 'package:ecran/design/pressable.dart';
import 'package:ecran/setup/find_server_page.dart';
import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';

FoundServer found(String name, String numbers) => FoundServer(name: name, address: ServerAddress.typed(numbers));

void main() {
  late Fakes fakes;
  late List<Chosen> chosen;

  Future<Backs> page(WidgetTester tester, {Phrasebook? phrases}) {
    chosen = [];
    return show(tester, FindServerPage(model: fakes.root.finding(), phrases: phrases ?? fakes.root.phrases, onChosen: chosen.add));
  }

  /// The finder says its list, and the page draws it.
  Future<void> finds(WidgetTester tester, List<FoundServer> servers) async {
    fakes.finding.found.add(servers);
    await tester.pump();
    await tester.pump();
  }

  /// The two seconds a network is looked through.
  Future<void> settles(WidgetTester tester) => tester.pump(const Duration(seconds: 2));

  setUp(() => fakes = Fakes());

  testWidgets('with no server it looks, then says that none was found, and the last entry has the focus', (tester) async {
    await page(tester);
    expect(said(tester, 'find.none'), english.setup.lookingForServers);
    expect(focused(), 'find.another');
    await settles(tester);
    expect(said(tester, 'find.none'), english.setup.noServerFoundYet);
    expect(focused(), 'find.another');
  });

  testWidgets('the first server that is found takes the focus, and the arrows go down the list to its last entry', (tester) async {
    await page(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    expect(focused(), 'find.server.Ecran');
    expect(find.text('192.168.1.20'), findsOneWidget);
    await finds(tester, [found('Ecran', '192.168.1.20'), found('Ecran (2)', '192.168.1.44')]);
    expect(focused(), 'find.server.Ecran', reason: 'a second one leaves the focus on the first');
    await down(tester);
    expect(focused(), 'find.server.Ecran (2)');
    await down(tester);
    expect(focused(), 'find.another');
    await down(tester);
    expect(focused(), 'find.another', reason: 'nothing is under the last entry');
    await up(tester);
    await up(tester);
    expect(focused(), 'find.server.Ecran');
    await settles(tester);
  });

  testWidgets('a server found once the network was looked through leaves the focus where it is', (tester) async {
    await page(tester);
    await settles(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    expect(focused(), 'find.another');
    await up(tester);
    expect(focused(), 'find.server.Ecran');
  });

  testWidgets('the centre on a server asks it, says so meanwhile, and hands it on once it is taken', (tester) async {
    await page(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    fakes.joining.held = Completer<void>();
    await centre(tester);
    expect(said(tester, 'find.word'), english.setup.asking('Ecran'));
    await centre(tester);
    expect(fakes.joining.looked, ['http://192.168.1.20:32726'], reason: 'a second press is nothing while one is asked');
    fakes.joining.held!.complete();
    await tester.pump();
    await tester.pump();
    expect(chosen.single.address.shown, '192.168.1.20');
    expect(chosen.single.name, 'Ecran');
    expect(chosen.single.stands, FirstStart.owned);
    await settles(tester);
  });

  testWidgets('a server that is not taken is said under the list, which does not move', (tester) async {
    await page(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    final before = tester.getTopLeft(find.byKey(const ValueKey('find.server.Ecran')));
    fakes.joining.fault = JoiningFault.noServer;
    await centre(tester);
    await tester.pump();
    expect(said(tester, 'find.word'), english.setup.noServerAt('Ecran'));
    expect(tester.getTopLeft(find.byKey(const ValueKey('find.server.Ecran'))), before);
    expect(chosen, isEmpty);
    expect(focused(), 'find.server.Ecran');
    await settles(tester);
  });

  testWidgets('where the television cannot serve its page, the centre on the last entry opens a field, what is typed is asked, and Back closes the field', (tester) async {
    // A television that cannot serve its page has the remote's way alone.
    fakes.door.opens = false;
    final backs = await page(tester);
    await settles(tester);
    await centre(tester);
    await tester.pump();
    expect(find.byType(EditableText), findsOneWidget);
    expect(tester.testTextInput.hasAnyClients, isTrue, reason: 'the keyboard comes with the field');
    expect(find.text(english.setup.theServersAddress), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'not an address at all');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump();
    expect(said(tester, 'find.word'), english.setup.notAnAddress);
    expect(fakes.joining.looked, isEmpty, reason: 'what is no address is sent to nobody');
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'the address', reason: 'what was not taken is mended where it stands');
    expect(tester.testTextInput.hasAnyClients, isTrue, reason: 'and the keyboard stays for it');

    await tester.enterText(find.byType(EditableText), 'server.example.com');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump();
    expect(said(tester, 'find.word'), english.setup.needsHttps('server.example.com'));
    expect(fakes.joining.looked, isEmpty, reason: 'nothing is asked in the clear outside the home');

    expect(backs.back(), isTrue);
    await tester.pump();
    await tester.pump();
    expect(find.byType(EditableText), findsNothing);
    expect(focused(), 'find.another');
    expect(backs.back(), isFalse, reason: 'with no field open, Back leaves the app');
  });

  testWidgets('an address that was typed and answers is handed on', (tester) async {
    // A television that cannot serve its page has the remote's way alone.
    fakes.door.opens = false;
    await page(tester);
    await settles(tester);
    await centre(tester);
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'https://server.example.com');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump();
    await tester.pump();
    expect(chosen.single.address.text, 'https://server.example.com');
    expect(chosen.single.name, isNull);
  });

  testWidgets('while an address is typed the field stands alone, above where the system\'s keyboard comes', (tester) async {
    // A television that cannot serve its page has the remote's way alone.
    fakes.door.opens = false;
    final backs = await page(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    await settles(tester);
    await down(tester);
    await centre(tester);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'the address');
    expect(find.byKey(const ValueKey('find.server.Ecran')), findsNothing);
    expect(find.byKey(const ValueKey('find.another')), findsNothing);
    // A television's keyboard comes over the lower half of the screen:
    // the field, and what is said under it, end above the middle.
    final middle = tester.getSize(find.byType(WordsPage)).height / 2;
    expect(tester.getBottomLeft(find.byKey(const ValueKey('find.field'))).dy, lessThan(middle));
    expect(tester.getBottomLeft(find.byKey(const ValueKey('find.word'))).dy, lessThanOrEqualTo(middle));

    // Nothing else is there to go to: the arrows leave the focus in it.
    await up(tester);
    await down(tester);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'the address');

    // What is said of a typed address is said there, in its two lines.
    await tester.enterText(find.byType(EditableText), 'server.example.com');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump();
    expect(said(tester, 'find.word'), english.setup.needsHttps('server.example.com'));
    expect(tester.getBottomLeft(find.byKey(const ValueKey('find.word'))).dy, lessThanOrEqualTo(middle));

    expect(backs.back(), isTrue);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('find.server.Ecran')), findsOneWidget);
    expect(focused(), 'find.another');
  });


  /// The centre on the last entry, and the door opened.
  Future<Backs> another(WidgetTester tester, {Phrasebook? phrases}) async {
    final backs = await page(tester, phrases: phrases);
    await settles(tester);
    await centre(tester);
    await tester.pump();
    await tester.pump();
    return backs;
  }

  /// A phone sends what it typed; the page draws what came of it.
  Future<String?> phoneSends(WidgetTester tester, String typed) async {
    final told = fakes.door.phoneSends(typed);
    await tester.pump();
    await tester.pump();
    return told;
  }

  bool shows(String name) => find.byKey(ValueKey(name)).evaluate().isNotEmpty;

  testWidgets('nothing listens while the list shows; the centre on "Another server" shows the picture, its address in words, and one button under the focus', (tester) async {
    await page(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    await settles(tester);
    expect(fakes.door.opened, 0);
    await down(tester);
    expect(focused(), 'find.another');
    await centre(tester);
    await tester.pump();
    await tester.pump();
    expect(fakes.door.opened, 1);
    expect(shows('find.picture'), isTrue);
    expect(tester.getSize(find.byKey(const ValueKey('find.picture'))), const Size(190, 190));
    expect(said(tester, 'find.door'), '192.168.1.57:41873/k7m2q9x1');
    expect(find.text(english.setup.pointYourPhone), findsOneWidget);
    expect(shows('find.another') || shows('find.server.Ecran'), isFalse);
    expect(focused(), 'find.remote');
    // Nothing else is there to press: the arrows leave the focus on it.
    await up(tester);
    await down(tester);
    expect(focused(), 'find.remote');
    expect(fakes.joining.looked, isEmpty);
  });

  testWidgets('what a phone sent is shown whole, with "Connect" under the focus, and nothing is asked before a press', (tester) async {
    await another(tester);
    expect(await phoneSends(tester, '192.168.1.20'), isNull);
    expect(said(tester, 'find.sent'), '192.168.1.20');
    expect(find.text(english.setup.aPhoneSentThisAddress), findsOneWidget);
    expect(shows('find.picture'), isFalse);
    expect(focused(), 'find.connect');
    expect(fakes.joining.looked, isEmpty);

    // A second phone changes nothing of what is asked about.
    expect(await phoneSends(tester, '192.168.1.99'), english.setup.phoneAskingAboutAnother);
    expect(said(tester, 'find.sent'), '192.168.1.20');
    expect(focused(), 'find.connect');

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 'find.notThis');
    await centre(tester);
    await tester.pump();
    expect(shows('find.sent'), isFalse);
    expect(shows('find.picture'), isTrue);
    expect(focused(), 'find.remote');
    expect(fakes.joining.looked, isEmpty, reason: '"Not this one" asks nobody');
    expect(fakes.door.closed, 0);
  });

  testWidgets('"Connect" asks the address, says so under the picture, and hands it on once it is taken', (tester) async {
    await another(tester);
    await phoneSends(tester, '192.168.1.20');
    fakes.joining.held = Completer<void>();
    await centre(tester);
    await tester.pump();
    expect(fakes.joining.looked, ['http://192.168.1.20:32726']);
    expect(said(tester, 'find.word'), english.setup.asking('192.168.1.20'));
    expect(shows('find.picture'), isTrue);
    fakes.joining.held!.complete();
    await tester.pump();
    await tester.pump();
    expect(chosen.single.address.shown, '192.168.1.20');
    expect(chosen.single.name, isNull);
  });

  testWidgets('one that does not answer is said under the picture, which does not move, and the door stays open', (tester) async {
    await another(tester);
    final before = tester.getTopLeft(find.byKey(const ValueKey('find.picture')));
    await phoneSends(tester, '192.168.1.20');
    fakes.joining.fault = JoiningFault.noServer;
    await centre(tester);
    await tester.pump();
    await tester.pump();
    expect(said(tester, 'find.word'), english.setup.noServerAt('192.168.1.20'));
    expect(tester.getTopLeft(find.byKey(const ValueKey('find.picture'))), before);
    expect(focused(), 'find.remote');
    expect(chosen, isEmpty);
    expect(fakes.door.closed, 0);
    expect(await phoneSends(tester, '192.168.1.21'), isNull, reason: 'a phone may send another');
    expect(said(tester, 'find.sent'), '192.168.1.21');
  });

  testWidgets('Back: from what a phone sent to the picture, from the picture to the list with the door shut, and then out of the app', (tester) async {
    final backs = await another(tester);
    await phoneSends(tester, '192.168.1.20');
    expect(backs.back(), isTrue);
    await tester.pump();
    await tester.pump();
    expect(shows('find.sent'), isFalse);
    expect(focused(), 'find.remote');
    expect(fakes.door.closed, 0);
    expect(fakes.joining.looked, isEmpty);

    expect(backs.back(), isTrue);
    await tester.pump();
    await tester.pump();
    expect(fakes.door.closed, 1);
    expect(shows('find.picture'), isFalse);
    expect(focused(), 'find.another');
    expect(backs.back(), isFalse);
  });

  testWidgets('"Type it with the remote" shuts the door and opens the field; Back from the field opens the door anew', (tester) async {
    final backs = await another(tester);
    await centre(tester);
    await tester.pump();
    await tester.pump();
    expect(fakes.door.closed, 1);
    expect(find.byType(EditableText), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'the address');
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(shows('find.picture'), isFalse);

    expect(backs.back(), isTrue);
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.byType(EditableText), findsNothing);
    expect(fakes.door.opened, 2);
    expect(said(tester, 'find.door'), '192.168.1.57:41873/k7m2q9x2', reason: 'its address is a new one');
    expect(focused(), 'find.remote');
  });

  testWidgets('the app that leaves the screen shuts the door, and the list is there when it comes back', (tester) async {
    await another(tester);
    await phoneSends(tester, '192.168.1.20');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await tester.pump();
    expect(fakes.door.closed, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(shows('find.sent') || shows('find.picture'), isFalse);
    expect(focused(), 'find.another');
    expect(fakes.joining.looked, isEmpty);
  });

  testWidgets('the page that goes shuts the door', (tester) async {
    await another(tester);
    expect(fakes.door.closed, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(fakes.door.closed, 1);
  });

  testWidgets('a second press while the door is opened opens no second one, and no field', (tester) async {
    await page(tester);
    await settles(tester);
    fakes.door.held = Completer<void>();
    await centre(tester);
    await centre(tester);
    fakes.door.held!.complete();
    await tester.pump();
    await tester.pump();
    expect(fakes.door.opened, 1);
    expect(find.byType(EditableText), findsNothing);
    expect(shows('find.picture'), isTrue);
  });

  for (final language in AppLanguage.values) {
    testWidgets('the picture\'s page and what a phone sent fit a television, in ${language.ownName}', (tester) async {
      fakes = Fakes(language: language);
      final phrases = fakes.root.phrases;
      await another(tester, phrases: phrases);
      expect(find.text(phrases.setup.typeItWithTheRemote), findsOneWidget);
      // The longest an address is, and the longest sentence about one.
      final long = 'https://${'a-name-that-is-long.' * 13}example.com:8443';
      expect(await phoneSends(tester, long), isNull);
      expect(said(tester, 'find.sent'), long.substring('https://'.length), reason: 'it is shown whole');
      final whole = tester.getRect(find.byKey(const ValueKey('find.sent')));
      expect(whole.top >= 0 && whole.bottom <= 540, isTrue);
      expect(find.text(phrases.setup.notThisOne), findsOneWidget);
      fakes.joining.fault = JoiningFault.speaksAnother;
      await centre(tester);
      await tester.pump();
      await tester.pump();
      expect(said(tester, 'find.word'), startsWith(phrases.setup.speaksAnotherAt('a-name').substring(0, 12)));
      expect(shows('find.picture'), isTrue);
    });
  }

  for (final language in AppLanguage.values) {
    testWidgets('everything it says fits a television, in ${language.ownName}', (tester) async {
      fakes = Fakes(language: language);
      final phrases = fakes.root.phrases;
      await page(tester, phrases: phrases);
      await finds(tester, [
        found('Ecran', '192.168.1.20'),
        found('Ecran (2)', '192.168.1.44'),
        found('A server whose name is as long as a name of the network may be', '192.168.1.45:40000'),
        found('Ecran (4)', '192.168.1.46'),
      ]);
      fakes.joining.fault = JoiningFault.speaksAnother;
      await centre(tester);
      await tester.pump();
      expect(said(tester, 'find.word'), phrases.setup.speaksAnotherAt('Ecran'));
      await settles(tester);
    });

    testWidgets('with no server its sentence fits, in ${language.ownName}', (tester) async {
      fakes = Fakes(language: language);
      await page(tester, phrases: fakes.root.phrases);
      await settles(tester);
      expect(said(tester, 'find.none'), fakes.root.phrases.setup.noServerFoundYet);
    });
  }
}
