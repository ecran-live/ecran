// The app's log, as Android's own log has it. The kit's lines hold no
// credential, no code and nothing somebody typed.

import 'package:ecran_kit/domain/ports.dart';
import 'package:flutter/foundation.dart';

class PrintedLog implements EventLog {
  const PrintedLog();

  @override
  void note(String line) => debugPrint('ecran: $line');
}
