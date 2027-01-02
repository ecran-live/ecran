// The root as a television with Android makes it: the one place of the
// app that names an adapter.

import 'dart:io';
import 'dart:ui';

import 'package:ecran_kit/domain/language.dart';
import 'package:ecran_kit/server/joining.dart';
import 'package:ecran_kit/server/library.dart';
import 'package:ecran_kit/server/ways.dart';
import 'package:ecran_kit/storage/pictures.dart';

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
  // The television's own language, which Android says.
  final language = AppLanguage.of(PlatformDispatcher.instance.locale.toLanguageTag());
  return Root(
    finder: const AndroidFinding(),
    joining: EcranJoining(ways, device: await AndroidDevice.name(), platform: platform, log: log),
    store: const AndroidLinkStore(),
    log: log,
    door: SocketDoor(),
    language: language,
    libraryFor: (link, {required parted, required another}) =>
        EcranLibrary(ways.on(link, parted: parted, another: another), language: language),
    // On Android, what Dart calls the system's folder for what is not
    // kept is the app's own folder of caches: the system may empty it,
    // and does when the app is put in anew.
    pictures: ServerPictures(Directory('${Directory.systemTemp.path}/pictures')),
  );
}
