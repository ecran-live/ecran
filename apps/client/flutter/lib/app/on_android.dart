// The root as a television with Android makes it: the one place of the
// app that names an adapter.

import 'dart:ui';

import 'package:ecran_kit/domain/language.dart';
import 'package:ecran_kit/server/joining.dart';
import 'package:ecran_kit/server/ways.dart';

import '../system/device.dart';
import '../system/door.dart';
import '../system/finding.dart';
import '../system/keeping.dart';
import '../system/log.dart';
import 'root.dart';
import 'version.dart';

/// The platform's word of the contract's, which is also what the app
/// says it runs on.
const String platform = 'androidtv';

Future<Root> rootOnAndroid() async {
  const log = PrintedLog();
  final ways = EcranWays.overSockets(userAgent: 'Ecran-$platform/$appVersion');
  return Root(
    finder: const AndroidFinding(),
    joining: EcranJoining(ways, device: await AndroidDevice.name(), platform: platform, log: log),
    store: const AndroidLinkStore(),
    log: log,
    door: SocketDoor(),
    // The television's own language, which Android says.
    language: AppLanguage.of(PlatformDispatcher.instance.locale.toLanguageTag()),
  );
}
