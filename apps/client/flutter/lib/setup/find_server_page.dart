// The first page of a television that has no server yet: the servers of
// the home's network, picked with the remote, and as the last entry a
// server that is not among them. That one's address comes from a phone,
// by a picture and a page the television serves, or is typed with the
// remote. The page draws what its model says and decides nothing.

import 'dart:async';

import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../app/back.dart';
import '../design/look.dart';
import '../design/picture.dart';
import '../design/pressable.dart';

class FindServerPage extends StatefulWidget {
  const FindServerPage({super.key, required this.model, required this.phrases, required this.onChosen});

  final FindServerModel model;
  final Phrasebook phrases;
  final void Function(Chosen chosen) onChosen;

  @override
  State<FindServerPage> createState() => _FindServerPageState();
}

class _FindServerPageState extends State<FindServerPage> with WidgetsBindingObserver {
  final Map<String, FocusNode> _servers = {};
  final FocusNode _anotherEntry = FocusNode(debugLabel: 'another server');
  final FocusNode _remote = FocusNode(debugLabel: 'type it with the remote');
  final FocusNode _connect = FocusNode(debugLabel: 'connect');
  final FocusNode _notThis = FocusNode(debugLabel: 'not this one');
  final FocusNode _field = FocusNode(debugLabel: 'the address');
  final TextEditingController _typed = TextEditingController();
  final GlobalKey<EditableTextState> _editing = GlobalKey();
  bool _isTyping = false;
  bool _isOpening = false;

  // What the model showed when it last changed: the focus goes where
  // what shows now begins.
  bool _hadDoor = false;
  bool _hadSent = false;
  late final void Function() _end;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _end = widget.model.listen(_changed);
    widget.model.look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _end();
    widget.model.leave();
    for (final node in _servers.values) {
      node.dispose();
    }
    _anotherEntry.dispose();
    _remote.dispose();
    _connect.dispose();
    _notThis.dispose();
    _field.dispose();
    _typed.dispose();
    super.dispose();
  }

  /// The app left the screen: nothing of it listens while it is not
  /// looked at.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) widget.model.shut();
  }

  FocusNode _node(String name) => _servers.putIfAbsent(name, () => FocusNode(debugLabel: 'server $name'));

  void _focus(FocusNode node) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) node.requestFocus();
      });

  void _changed() {
    if (!mounted) return;
    final model = widget.model;
    final there = {for (final server in model.servers) server.name};
    _servers.removeWhere((name, node) {
      if (there.contains(name)) return false;
      node.dispose();
      return true;
    });
    final hasDoor = model.door != null, hasSent = model.sent != null;
    // What a phone sent has "Connect" under the focus; the picture, its
    // one button; and the list that comes back, the entry it was left by.
    final FocusNode? to = _isTyping
        ? null
        : (hasSent && !_hadSent)
            ? _connect
            : (hasDoor && (!_hadDoor || (_hadSent && !hasSent)))
                ? _remote
                : (!hasDoor && _hadDoor)
                    ? _anotherEntry
                    : null;
    _hadDoor = hasDoor;
    _hadSent = hasSent;
    setState(() {});
    if (to != null) return _focus(to);
    // The first server that is found takes the focus, while the network
    // is still looked through: one found later leaves it where it is,
    // since somebody may be on their way to another entry.
    if (model.hasSettled || _isTyping || hasDoor || model.servers.isEmpty || _servers.values.any((node) => node.hasFocus)) return;
    final first = _node(model.servers.first.name);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_isTyping && widget.model.door == null) first.requestFocus();
    });
  }

  Future<void> _take(Future<Chosen?> asked) async {
    final chosen = await asked;
    if (chosen != null && mounted) widget.onChosen(chosen);
  }

  /// "Another server": the picture where the television can serve its
  /// page, the remote's way at once where it cannot.
  Future<void> _another() async {
    if (_isOpening) return;
    _isOpening = true;
    final opened = await widget.model.another();
    _isOpening = false;
    if (!opened && mounted) _type();
  }

  void _type() {
    setState(() => _isTyping = true);
    // The door is shut while an address is typed with the remote.
    widget.model.shut();
    _focus(_field);
  }

  /// Back from the field: the picture again where it can be, and the
  /// list where it cannot.
  Future<void> _leaveTheField() async {
    if (_isOpening) return;
    _isOpening = true;
    final opened = await widget.model.another();
    _isOpening = false;
    if (!mounted) return;
    setState(() => _isTyping = false);
    _focus(opened ? _remote : _anotherEntry);
  }

  /// Back: out of the field, away from what a phone sent, away from the
  /// picture; from the list, out of the app.
  bool _back() {
    final model = widget.model;
    if (_isTyping) {
      unawaited(_leaveTheField());
      return true;
    }
    if (model.sent != null) {
      model.notThisOne();
      return true;
    }
    if (model.door != null) {
      model.shut();
      return true;
    }
    return false;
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
    final sent = model.sent;
    final door = model.door;
    final Widget showing;
    if (_isTyping) {
      // While an address is typed the field stands alone, at the
      // screen's top: the system's keyboard comes over the lower
      // half, and what is typed has to be in sight above it.
      showing = WordsPage(atTheTop: true, children: [title, _field_(), word]);
    } else if (sent != null) {
      showing = _asked(sent.shown);
    } else if (door != null) {
      showing = _pictured(door, word);
    } else {
      showing = WordsPage(children: [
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
          key: const ValueKey('find.another'),
          says: setup.anotherServer,
          isQuiet: true,
          focusNode: _anotherEntry,
          autofocus: true,
          onPress: () => unawaited(_another()),
        ),
        word,
      ]);
    }
    return OnBack(onBack: _back, child: showing);
  }

  /// "Another server", where the television serves its page: the picture
  /// a phone's camera reads, the same address in words, and the remote's
  /// way, which has the focus.
  Widget _pictured(OpenDoor door, Widget word) {
    final setup = widget.phrases.setup;
    final picture = widget.model.picture;
    return WordsPage(width: 0.8, children: [
      Text(setup.anotherServer, style: Look.title, textAlign: TextAlign.center),
      Row(children: [
        if (picture != null) ...[
          PhonePictureView(key: const ValueKey('find.picture'), picture: picture, side: 190),
          const SizedBox(width: 28),
        ],
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(setup.pointYourPhone, style: Look.words),
            const SizedBox(height: 8),
            Text(setup.phoneOnTheSameNetwork, style: Look.quiet),
            const SizedBox(height: 8),
            Text(setup.orOpenOnThePhone, style: Look.quiet),
            Text(door.shown, key: const ValueKey('find.door'), style: Look.address),
          ]),
        ),
      ]),
      PressButton(
        key: const ValueKey('find.remote'),
        says: setup.typeItWithTheRemote,
        focusNode: _remote,
        onPress: _type,
      ),
      word,
    ]);
  }

  /// What a phone sent, whole, and the one question about it.
  Widget _asked(String address) {
    final setup = widget.phrases.setup;
    // The address is shown whole, however long: what is asked is what
    // was read. A long one is set smaller, on a wider page.
    final isLong = address.length > 40;
    return WordsPage(width: isLong ? 0.8 : Look.pageWidth, children: [
      Text(setup.connectToThisServer, style: Look.title, textAlign: TextAlign.center),
      Text(setup.aPhoneSentThisAddress, style: Look.quiet, textAlign: TextAlign.center),
      Text(
        address,
        key: const ValueKey('find.sent'),
        style: isLong ? Look.words.copyWith(fontWeight: FontWeight.w600) : Look.address,
        textAlign: TextAlign.center,
      ),
      Row(mainAxisSize: MainAxisSize.min, children: [
        PressButton(
          key: const ValueKey('find.connect'),
          says: setup.connect,
          focusNode: _connect,
          onPress: () => unawaited(_take(widget.model.connect())),
        ),
        const SizedBox(width: Look.gap),
        PressButton(
          key: const ValueKey('find.notThis'),
          says: setup.notThisOne,
          focusNode: _notThis,
          onPress: widget.model.notThisOne,
        ),
      ]),
    ]);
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
