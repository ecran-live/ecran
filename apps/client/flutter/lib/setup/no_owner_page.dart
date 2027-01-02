// A server that has no owner yet. A television shows no page to make it
// somebody's at: it says one sentence in the code's place, asks the
// server again by itself, and gives way to the code once there is an
// owner. No word is typed here.

import 'dart:async';

import 'package:ecran_kit/models/no_owner.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/widgets.dart';

import '../app/back.dart';
import '../design/look.dart';
import '../design/pressable.dart';

class NoOwnerPage extends StatefulWidget {
  const NoOwnerPage({super.key, required this.model, required this.phrases, required this.onLeave, required this.onOwned});

  final NoOwnerModel model;
  final Phrasebook phrases;
  final VoidCallback onLeave;
  final VoidCallback onOwned;

  @override
  State<NoOwnerPage> createState() => _NoOwnerPageState();
}

class _NoOwnerPageState extends State<NoOwnerPage> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.model.watch().then((owned) {
      if (owned && mounted) widget.onOwned();
    }));
  }

  @override
  void dispose() {
    widget.model.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final setup = widget.phrases.setup;
    return OnBack(
      onBack: () {
        widget.onLeave();
        return true;
      },
      child: WordsPage(children: [
        Text(setup.noOwnerYet, key: const ValueKey('no-owner.title'), style: Look.title, textAlign: TextAlign.center),
        Text(setup.makeItYoursElsewhere, style: Look.quiet, textAlign: TextAlign.center),
        PressButton(key: const ValueKey('no-owner.another'), says: setup.chooseAnotherServer, onPress: widget.onLeave, autofocus: true),
      ]),
    );
  }
}
