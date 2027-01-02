// The page with a code, until somebody typed it at the server's own
// pages. Where the code is typed is the model's to say (`CodePlace`);
// nothing is typed here, and nothing here leads a browser to an address
// of the home's.

import 'dart:async';

import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/pair.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/widgets.dart';

import '../app/back.dart';
import '../design/look.dart';
import '../design/pressable.dart';

class PairPage extends StatefulWidget {
  const PairPage({super.key, required this.model, required this.phrases, required this.onLeave, required this.onJoined});

  final PairModel model;
  final Phrasebook phrases;

  /// "Choose another server", and the remote's Back.
  final VoidCallback onLeave;
  final void Function(ServerLink link) onJoined;

  @override
  State<PairPage> createState() => _PairPageState();
}

class _PairPageState extends State<PairPage> {
  late final void Function() _end;

  @override
  void initState() {
    super.initState();
    _end = widget.model.listen(() {
      if (mounted) setState(() {});
    });
    unawaited(widget.model.run().then((link) {
      if (link != null && mounted) widget.onJoined(link);
    }));
  }

  @override
  void dispose() {
    _end();
    widget.model.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final setup = widget.phrases.setup;
    final opens = model.place.opens;
    final onItsMachine = model.place.onItsMachine;
    final code = Text(model.code ?? ' ', key: const ValueKey('pair.code'), style: Look.code);
    return OnBack(
      onBack: () {
        widget.onLeave();
        return true;
      },
      child: WordsPage(width: 0.8, gap: 10, children: [
        Text(setup.pairThisDevice, style: Look.title, textAlign: TextAlign.center),
        if (opens != null) ...[
          Text(setup.onAPhoneOrComputerOpen, style: Look.quiet, textAlign: TextAlign.center),
          Text(opens, key: const ValueKey('pair.address'), style: Look.address, textAlign: TextAlign.center),
          Text(setup.thenTypeThisCode, style: Look.quiet, textAlign: TextAlign.center),
          code,
        ] else ...[
          Text(setup.typeThisCodeAtThePages, style: Look.quiet, textAlign: TextAlign.center),
          code,
          Text(setup.thePagesOpenInEcran, key: const ValueKey('pair.in-ecran'), style: Look.quiet, textAlign: TextAlign.center),
          if (onItsMachine != null)
            Text.rich(
              TextSpan(text: '${setup.orOnTheServersOwnMachine} ', children: [
                TextSpan(text: onItsMachine, style: const TextStyle(color: Look.ink, fontWeight: FontWeight.w600)),
              ]),
              key: const ValueKey('pair.on-its-machine'),
              style: Look.quiet,
              textAlign: TextAlign.center,
            ),
        ],
        Text(setup.ifYouWereInvited, style: Look.quiet.copyWith(fontSize: 16), textAlign: TextAlign.center),
        Text(
          model.status,
          key: const ValueKey('pair.word'),
          style: Look.quiet.copyWith(color: model.isAnswering ? Look.soft : Look.fault),
          textAlign: TextAlign.center,
        ),
        PressButton(key: const ValueKey('pair.another'), says: setup.chooseAnotherServer, onPress: widget.onLeave, autofocus: true),
      ]),
    );
  }
}
