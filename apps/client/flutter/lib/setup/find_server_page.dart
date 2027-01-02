// The first page of a television that has no server yet: the servers of
// the home's network, picked with the remote, and an address typed as
// the last entry. The page draws what its model says and decides nothing.

import 'dart:async';

import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../app/back.dart';
import '../design/look.dart';
import '../design/pressable.dart';

class FindServerPage extends StatefulWidget {
  const FindServerPage({super.key, required this.model, required this.phrases, required this.onChosen});

  final FindServerModel model;
  final Phrasebook phrases;
  final void Function(Chosen chosen) onChosen;

  @override
  State<FindServerPage> createState() => _FindServerPageState();
}

class _FindServerPageState extends State<FindServerPage> {
  final Map<String, FocusNode> _servers = {};
  final FocusNode _typeEntry = FocusNode(debugLabel: 'type an address');
  final FocusNode _field = FocusNode(debugLabel: 'the address');
  final TextEditingController _typed = TextEditingController();
  final GlobalKey<EditableTextState> _editing = GlobalKey();
  bool _isTyping = false;
  late final void Function() _end;

  @override
  void initState() {
    super.initState();
    _end = widget.model.listen(_changed);
    widget.model.look();
  }

  @override
  void dispose() {
    _end();
    widget.model.leave();
    for (final node in _servers.values) {
      node.dispose();
    }
    _typeEntry.dispose();
    _field.dispose();
    _typed.dispose();
    super.dispose();
  }

  FocusNode _node(String name) => _servers.putIfAbsent(name, () => FocusNode(debugLabel: 'server $name'));

  void _changed() {
    if (!mounted) return;
    final model = widget.model;
    final there = {for (final server in model.servers) server.name};
    _servers.removeWhere((name, node) {
      if (there.contains(name)) return false;
      node.dispose();
      return true;
    });
    setState(() {});
    // The first server that is found takes the focus, while the network
    // is still looked through: one found later leaves it where it is,
    // since somebody may be on their way to another entry.
    if (model.hasSettled || _isTyping || model.servers.isEmpty || _servers.values.any((node) => node.hasFocus)) return;
    final first = _node(model.servers.first.name);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_isTyping) first.requestFocus();
    });
  }

  Future<void> _take(Future<Chosen?> asked) async {
    final chosen = await asked;
    if (chosen != null && mounted) widget.onChosen(chosen);
  }

  void _type() {
    setState(() => _isTyping = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _field.requestFocus();
    });
  }

  /// Back, while an address is typed: the field gives way to its entry.
  bool _back() {
    if (!_isTyping) return false;
    setState(() => _isTyping = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _typeEntry.requestFocus();
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final setup = widget.phrases.setup;
    final says = model.asking ?? model.problem;
    // What is asked, or why the last one was not taken: in a place of
    // its own, so that nothing above it moves.
    final word = SizedBox(
      height: 52,
      child: Text(
        says ?? '',
        key: const ValueKey('find.word'),
        style: Look.quiet.copyWith(color: model.asking == null && says != null ? Look.fault : Look.soft),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final title = Text(setup.connectToYourServer, style: Look.title, textAlign: TextAlign.center);
    return OnBack(
      onBack: _back,
      child: _isTyping
          // While an address is typed the field stands alone, at the
          // screen's top: the system's keyboard comes over the lower
          // half, and what is typed has to be in sight above it.
          ? WordsPage(atTheTop: true, children: [title, _field_(), word])
          : WordsPage(children: [
              title,
              Text(setup.onYourNetwork, style: Look.quiet),
              for (final FoundServer server in model.servers)
                ListEntry(
                  key: ValueKey('find.server.${server.name}'),
                  says: server.name,
                  beside: server.address?.shown,
                  focusNode: _node(server.name),
                  onPress: () => unawaited(_take(model.choose(server))),
                ),
              if (model.servers.isEmpty)
                Text(
                  model.hasSettled ? setup.noServerFoundYet : setup.lookingForServers,
                  key: const ValueKey('find.none'),
                  style: Look.quiet,
                  textAlign: TextAlign.center,
                ),
              ListEntry(
                key: const ValueKey('find.type'),
                says: setup.typeAnAddress,
                isQuiet: true,
                focusNode: _typeEntry,
                autofocus: true,
                onPress: _type,
              ),
              word,
            ]),
    );
  }

  /// The field an address is typed into. The system's own keyboard comes
  /// with its focus, and again at a press of the centre where Back sent
  /// it away.
  Widget _field_() => KeyedSubtree(
        key: const ValueKey('find.field'),
        child: Actions(
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
              _editing.currentState?.requestKeyboard();
              return null;
            }),
          },
          child: Framed(
            hasFocus: false,
            child: Stack(children: [
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _typed,
                builder: (context, value, _) =>
                    Text(value.text.isEmpty ? widget.phrases.setup.theServersAddress : '', style: Look.quiet),
              ),
              EditableText(
                key: _editing,
                controller: _typed,
                focusNode: _field,
                style: Look.words,
                cursorColor: Look.violet,
                backgroundCursorColor: Look.line,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                autocorrect: false,
                enableSuggestions: false,
                maxLines: 1,
                // The field keeps its focus, and the keyboard stays, once
                // an address was sent: one that is not taken is mended
                // where it stands. Left to itself the field would give
                // its focus up, and the centre would then press nothing.
                onEditingComplete: () {},
                onSubmitted: (typed) => unawaited(_take(widget.model.chooseTyped(typed))),
              ),
            ]),
          ),
        ),
      );
}
