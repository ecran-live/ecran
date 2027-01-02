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

  testWidgets('with no server it looks, then says that none was found, and the typed address has the focus', (tester) async {
    await page(tester);
    expect(said(tester, 'find.none'), english.setup.lookingForServers);
    expect(focused(), 'find.type');
    await settles(tester);
    expect(said(tester, 'find.none'), english.setup.noServerFoundYet);
    expect(focused(), 'find.type');
  });

  testWidgets('the first server that is found takes the focus, and the arrows go down the list to the typed address', (tester) async {
    await page(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    expect(focused(), 'find.server.Ecran');
    expect(find.text('192.168.1.20'), findsOneWidget);
    await finds(tester, [found('Ecran', '192.168.1.20'), found('Ecran (2)', '192.168.1.44')]);
    expect(focused(), 'find.server.Ecran', reason: 'a second one leaves the focus on the first');
    await down(tester);
    expect(focused(), 'find.server.Ecran (2)');
    await down(tester);
    expect(focused(), 'find.type');
    await down(tester);
    expect(focused(), 'find.type', reason: 'nothing is under the last entry');
    await up(tester);
    await up(tester);
    expect(focused(), 'find.server.Ecran');
    await settles(tester);
  });

  testWidgets('a server found once the network was looked through leaves the focus where it is', (tester) async {
    await page(tester);
    await settles(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    expect(focused(), 'find.type');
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

  testWidgets('the typed address: the centre opens a field, what is typed is asked, and Back closes the field', (tester) async {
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
    expect(focused(), 'find.type');
    expect(backs.back(), isFalse, reason: 'with no field open, Back leaves the app');
  });

  testWidgets('an address that was typed and answers is handed on', (tester) async {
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
    final backs = await page(tester);
    await finds(tester, [found('Ecran', '192.168.1.20')]);
    await settles(tester);
    await down(tester);
    await centre(tester);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'the address');
    expect(find.byKey(const ValueKey('find.server.Ecran')), findsNothing);
    expect(find.byKey(const ValueKey('find.type')), findsNothing);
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
    expect(focused(), 'find.type');
  });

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
