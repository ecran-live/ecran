// What the pages' tests share: a television's screen to draw on, a
// remote's keys, where the focus is, and a root made of the kit's own
// fakes.

import 'package:ecran/app/back.dart';
import 'package:ecran/app/root.dart';
import 'package:ecran/design/look.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit/test/models/fakes.dart';

export '../kit/test/models/fakes.dart';

final Phrasebook english = Phrasebook.of(AppLanguage.english);
final Phrasebook romanian = Phrasebook.of(AppLanguage.romanian);

/// A television's screen, as Flutter counts it: 960 by 540. What does
/// not fit on it fails the test that drew it.
void onATelevision(WidgetTester tester) {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Draws one page as the app would, and gives back who is asked at a
/// press of Back.
Future<Backs> show(WidgetTester tester, Widget page) async {
  onATelevision(tester);
  final backs = Backs();
  await tester.pumpWidget(WidgetsApp(
    color: Look.ground,
    textStyle: Look.words,
    builder: (context, _) => BackScope(backs: backs, child: page),
  ));
  await tester.pump();
  return backs;
}

/// One press of a remote's key.
Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

Future<void> down(WidgetTester tester) => press(tester, LogicalKeyboardKey.arrowDown);
Future<void> up(WidgetTester tester) => press(tester, LogicalKeyboardKey.arrowUp);

/// The remote's centre.
Future<void> centre(WidgetTester tester) => press(tester, LogicalKeyboardKey.select);

/// What has the focus, by the name its page gave it; null: nothing that
/// was named.
String? focused() {
  String? name;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((element) {
    final key = element.widget.key;
    if (key is ValueKey<String>) {
      name = key.value;
      return false;
    }
    return true;
  });
  return name;
}

/// What a named piece of a page says.
String said(WidgetTester tester, String name) => tester.widget<Text>(find.byKey(ValueKey(name))).data ?? '';

/// A root of fakes, each of which a test reads and steers.
class Fakes {
  Fakes({FakeStore? store, AppLanguage language = AppLanguage.english}) : store = store ?? FakeStore() {
    root = Root(finder: finding, joining: joining, store: this.store, log: log, language: language, door: door);
  }

  final FakeFinding finding = FakeFinding();
  final FakeJoining joining = FakeJoining();

  /// The door a phone comes in by. A test of the remote's way alone says
  /// that this television cannot listen.
  final FakeDoor door = FakeDoor();
  final FakeStore store;
  final Lines log = Lines();
  late final Root root;
}
