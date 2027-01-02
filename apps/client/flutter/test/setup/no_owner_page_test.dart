// A server with no owner, on a television: one sentence, the server
// asked again by itself, and the code's page once it has its owner.

import 'package:ecran/app/back.dart';
import 'package:ecran/setup/no_owner_page.dart';
import 'package:ecran/setup/parted_page.dart';
import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';

void main() {
  late Fakes fakes;
  late int left;
  late int owned;

  Future<Backs> page(WidgetTester tester) {
    left = 0;
    owned = 0;
    final server = Chosen(address: ServerAddress.typed('192.168.1.20'), name: 'Ecran', stands: FirstStart.open);
    return show(
      tester,
      NoOwnerPage(model: fakes.root.noOwner(server), phrases: fakes.root.phrases, onLeave: () => left++, onOwned: () => owned++),
    );
  }

  setUp(() => fakes = Fakes());

  testWidgets('it says its one sentence, and asks the server again every five seconds until it has its owner', (tester) async {
    fakes.joining.says = [FirstStart.open, FirstStart.owned];
    await page(tester);
    expect(said(tester, 'no-owner.title'), english.setup.noOwnerYet);
    expect(find.text(english.setup.makeItYoursElsewhere), findsOneWidget);
    expect(fakes.joining.stood, isEmpty, reason: 'it was asked as it was chosen, a moment ago');
    await tester.pump(const Duration(seconds: 5));
    expect(fakes.joining.stood, hasLength(1));
    expect(owned, 0);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(owned, 1);
  });

  testWidgets('its one button has the focus, and the centre and Back both choose another server', (tester) async {
    final backs = await page(tester);
    expect(focused(), 'no-owner.another');
    await centre(tester);
    expect(left, 1);
    expect(backs.back(), isTrue);
    expect(left, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(fakes.joining.stood, isEmpty, reason: 'a page that is left asks nobody');
  });

  for (final language in AppLanguage.values) {
    testWidgets('its sentences fit a television, in ${language.ownName}', (tester) async {
      fakes = Fakes(language: language);
      await page(tester);
      expect(said(tester, 'no-owner.title'), fakes.root.phrases.setup.noOwnerYet);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a server that cannot be gone on with says which and why, in ${language.ownName}', (tester) async {
      final setup = Phrasebook.of(language).setup;
      const name = 'A server whose name is as long as a name of the network may be';
      var again = 0;
      await show(tester, PartedPage(server: name, phrases: Phrasebook.of(language), onPairAgain: () => again++));
      expect(said(tester, 'parted.title'), setup.noLongerPairedWith(name));
      expect(find.text(setup.whyNoLongerPaired), findsOneWidget);
      expect(focused(), 'parted.again');
      await centre(tester);
      expect(again, 1);

      await show(tester, PartedPage(server: name, another: true, phrases: Phrasebook.of(language), onPairAgain: () => again++));
      expect(said(tester, 'parted.title'), setup.anotherAnswersFor(name));
      expect(find.text(setup.whyAnotherAnswers), findsOneWidget);
    });
  }
}
