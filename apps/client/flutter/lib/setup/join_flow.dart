// The pages that join a server, one after the other: finding it, the
// one sentence of a server with no owner, the code. Which of them shows
// is what was chosen; a page is handed its model and names no other
// page.

import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/models/model.dart';
import 'package:ecran_kit/models/no_owner.dart';
import 'package:ecran_kit/models/pair.dart';
import 'package:flutter/widgets.dart';

import '../app/root.dart';
import 'find_server_page.dart';
import 'no_owner_page.dart';
import 'pair_page.dart';

class JoinFlow extends StatefulWidget {
  /// `beginningAt`: a server to pair with again, whose code shows at
  /// once.
  const JoinFlow({super.key, required this.root, this.beginningAt});

  final Root root;
  final Chosen? beginningAt;

  @override
  State<JoinFlow> createState() => _JoinFlowState();
}

class _JoinFlowState extends State<JoinFlow> {
  late Model _model = _modelFor(widget.beginningAt);

  /// A model for each showing of a page: one that was left is not shown
  /// again.
  Model _modelFor(Chosen? chosen) {
    final root = widget.root;
    if (chosen == null) return root.finding();
    return chosen.stands == FirstStart.owned ? root.pairing(chosen) : root.noOwner(chosen);
  }

  void _show(Chosen? chosen) => setState(() => _model = _modelFor(chosen));

  @override
  Widget build(BuildContext context) {
    final root = widget.root;
    return switch (_model) {
      final NoOwnerModel model => NoOwnerPage(
          key: ObjectKey(model),
          model: model,
          phrases: root.phrases,
          onLeave: () => _show(null),
          onOwned: () => _show(Chosen(address: model.server.address, name: model.server.name)),
        ),
      final PairModel model => PairPage(
          key: ObjectKey(model),
          model: model,
          phrases: root.phrases,
          onLeave: () => _show(null),
          onJoined: root.session.connect,
        ),
      final FindServerModel model => FindServerPage(key: ObjectKey(model), model: model, phrases: root.phrases, onChosen: _show),
      _ => const SizedBox.shrink(),
    };
  }
}
