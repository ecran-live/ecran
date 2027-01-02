// A server that cannot be gone on with: it took this television off its
// list of devices, or another server answers at its address. One page,
// one button.

import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/widgets.dart';

import '../design/look.dart';
import '../design/pressable.dart';

class PartedPage extends StatelessWidget {
  const PartedPage({super.key, required this.server, required this.phrases, required this.onPairAgain, this.another = false});

  /// What the pages call the server.
  final String server;

  /// Another server answers at its address, where this device sent
  /// nothing.
  final bool another;
  final Phrasebook phrases;
  final VoidCallback onPairAgain;

  @override
  Widget build(BuildContext context) {
    final setup = phrases.setup;
    return WordsPage(children: [
      Text(
        another ? setup.anotherAnswersFor(server) : setup.noLongerPairedWith(server),
        key: const ValueKey('parted.title'),
        style: Look.title,
        textAlign: TextAlign.center,
      ),
      Text(another ? setup.whyAnotherAnswers : setup.whyNoLongerPaired, style: Look.quiet, textAlign: TextAlign.center),
      PressButton(key: const ValueKey('parted.again'), says: setup.pairAgain, onPress: onPairAgain, autofocus: true),
    ]);
  }
}
