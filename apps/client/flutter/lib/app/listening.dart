// A page listens to its model here, once: the kit's models name no
// Flutter, and say that they changed in their own way.

import 'package:ecran_kit/models/model.dart';
import 'package:flutter/widgets.dart';

/// Draws again each time `model` says that what it shows has changed.
class Listening extends StatefulWidget {
  const Listening({super.key, required this.model, required this.builder});

  final Model model;
  final WidgetBuilder builder;

  @override
  State<Listening> createState() => _ListeningState();
}

class _ListeningState extends State<Listening> {
  late void Function() _end;

  void _listen() => _end = widget.model.listen(() {
        if (mounted) setState(() {});
      });

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(Listening old) {
    super.didUpdateWidget(old);
    if (!identical(old.model, widget.model)) {
      _end();
      _listen();
    }
  }

  @override
  void dispose() {
    _end();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
