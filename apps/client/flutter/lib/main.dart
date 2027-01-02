// Ecran on a television with Android: the root is made of the system's
// own adapters, and the app is drawn over it.

import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'app/on_android.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(EcranApp(root: await rootOnAndroid()));
}
