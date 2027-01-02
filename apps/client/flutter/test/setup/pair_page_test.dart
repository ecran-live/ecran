// The page with a code: what it says by where the server was chosen,
// and that nothing on it leads a browser to an address of the home's.

import 'package:ecran/app/back.dart';
import 'package:ecran/setup/pair_page.dart';
import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';

void main() {
  late Fakes fakes;
  late int left;
  late List<ServerLink> joined;

  Future<void> page(WidgetTester tester, String address, {String? name}) async {
    left = 0;
    joined = [];
    final backs = await show(
      tester,
      PairPage(
        model: fakes.root.pairing(Chosen(address: ServerAddress.typed(address), name: name)),
        phrases: fakes.root.phrases,
        onLeave: () => left++,
        onJoined: joined.add,
      ),
    );
    _backs = backs;
  }

  Future<void> says(WidgetTester tester, PairingStep step) async {
    fakes.joining.pairing!.add(step);
    await tester.pump();
    await tester.pump();
  }

  setUp(() => fakes = Fakes());

  testWidgets('at an address of the home\'s: the code, the two ways to the server\'s pages, and no address of the home\'s', (tester) async {
    await page(tester, '192.168.1.20', name: 'Ecran');
    await says(tester, const CodeShown('1234 5678', afterAnother: false));
    expect(said(tester, 'pair.code'), '1234 5678');
    expect(find.text(english.setup.typeThisCodeAtThePages), findsOneWidget);
    expect(find.text(english.setup.thePagesOpenInEcran), findsOneWidget);
    expect(find.byKey(const ValueKey('pair.address')), findsNothing);
    final all = tester.widgetList<Text>(find.byType(Text)).map((text) => text.data ?? text.textSpan?.toPlainText() ?? '').join('\n');
    expect(all, contains('http://localhost:32726'));
    expect(all, isNot(contains('192.168.1.20')), reason: 'a browser on another machine is shown no page there');
    expect(said(tester, 'pair.word'), english.setup.waitingForTheCode);
    expect(fakes.joining.pairedAs, 'Ecran');
  });

  testWidgets('at a name with a certificate: the address a browser opens, then the code', (tester) async {
    await page(tester, 'https://server.example.com');
    await says(tester, const CodeShown('1234 5678', afterAnother: false));
    expect(said(tester, 'pair.address'), 'https://server.example.com');
    expect(find.text(english.setup.onAPhoneOrComputerOpen), findsOneWidget);
    expect(find.text(english.setup.thenTypeThisCode), findsOneWidget);
    expect(find.byKey(const ValueKey('pair.in-ecran')), findsNothing);
    expect(find.byKey(const ValueKey('pair.on-its-machine')), findsNothing);
    expect(said(tester, 'pair.code'), '1234 5678');
  });

  testWidgets('under the code it says that the server does not answer, and that a code is a new one', (tester) async {
    await page(tester, '192.168.1.20', name: 'Ecran');
    await says(tester, const CodeShown('1234 5678', afterAnother: false));
    await says(tester, const Answering(false));
    expect(said(tester, 'pair.word'), english.setup.notAnswering('Ecran'));
    await says(tester, const Answering(true));
    await says(tester, const CodeShown('8765 4321', afterAnother: true));
    expect(said(tester, 'pair.code'), '8765 4321');
    expect(said(tester, 'pair.word'), english.setup.thatWasAnotherCode);
  });

  testWidgets('its one button has the focus, and the centre and Back both choose another server', (tester) async {
    await page(tester, '192.168.1.20');
    expect(focused(), 'pair.another');
    await centre(tester);
    expect(left, 1);
    expect(_backs.back(), isTrue);
    expect(left, 2);
  });

  testWidgets('a television that is paired hands the server on, and a page that is left ends its pairing', (tester) async {
    await page(tester, '192.168.1.20');
    final link = linkTo('192.168.1.20');
    await says(tester, Joined(link));
    expect(joined.single, link);
    await tester.pumpWidget(const SizedBox());
    expect(fakes.joining.pairingLeft, isTrue);
  });

  for (final language in AppLanguage.values) {
    for (final address in ['192.168.1.20:40000', 'https://a-long-name-of-somebodys-server.example.com:8443']) {
      testWidgets('everything it says fits a television, in ${language.ownName}, at $address', (tester) async {
        fakes = Fakes(language: language);
        await page(tester, address, name: 'A server whose name is as long as a name of the network may be');
        await says(tester, const CodeShown('1234 5678', afterAnother: false));
        await says(tester, const Answering(false));
        expect(said(tester, 'pair.code'), '1234 5678');
      });
    }
  }
}

late Backs _backs;
