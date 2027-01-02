// The app: which page shows, by where the session stands. With no
// server, the pages that join one; with one that took this television
// back, or at whose address another answers, the page that says so;
// with one it is paired with, the library.

import 'dart:async';

import 'package:ecran_kit/models/find_server.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../design/look.dart';
import '../library/library_page.dart';
import '../setup/join_flow.dart';
import '../setup/parted_page.dart';
import 'back.dart';
import 'listening.dart';
import 'root.dart';

class EcranApp extends StatefulWidget {
  const EcranApp({super.key, required this.root});

  final Root root;

  @override
  State<EcranApp> createState() => _EcranAppState();
}

class _EcranAppState extends State<EcranApp> with WidgetsBindingObserver {
  final Backs _backs = Backs();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The app answers Back itself: a page that has a use for it takes
    // it, and where none has, the app is left.
    unawaited(SystemNavigator.setFrameworkHandlesBack(true));
    unawaited(widget.root.session.begin());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async => _backs.back();

  /// Somebody came back to the app: a server at whose address another
  /// had answered is asked again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.root.session.lookAgain();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: Look.ground,
        debugShowCheckedModeBanner: false,
        textStyle: Look.words,
        builder: (context, _) => BackScope(
          backs: _backs,
          child: ColoredBox(
            color: Look.ground,
            child: Listening(model: widget.root.session, builder: (context) => _Showing(root: widget.root)),
          ),
        ),
      );
}

class _Showing extends StatefulWidget {
  const _Showing({required this.root});

  final Root root;

  @override
  State<_Showing> createState() => _ShowingState();
}

class _ShowingState extends State<_Showing> {
  /// The server somebody pressed "Pair again" for.
  Chosen? _again;

  @override
  Widget build(BuildContext context) {
    final root = widget.root;
    final session = root.session;
    // Until what was kept is read, nothing: no page of a first launch
    // flashes before the library.
    if (!session.hasBegun) return const SizedBox.expand();
    final link = session.link;
    if (link != null) {
      _again = null;
      // A library for each server the app is joined to, made with what
      // is kept of it and ended with it.
      return LibraryPage(key: ObjectKey(link), root: root, link: link);
    }
    final again = _again;
    if (again != null) return JoinFlow(key: ObjectKey(again), root: root, beginningAt: again);
    final gone = session.parted ?? session.strange;
    if (gone != null) {
      return PartedPage(
        server: gone.called,
        another: session.parted == null,
        phrases: root.phrases,
        onPairAgain: () => setState(() => _again = Chosen(address: gone.address, name: gone.name)),
      );
    }
    return JoinFlow(root: root);
  }
}
