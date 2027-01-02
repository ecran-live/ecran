// The library of the server the app is joined to: the side bar at the
// left edge and, beside it, the page of the section that shows.
//
// **The remote's keys come to one place, here, and are put to the
// models**: which card or which entry of the side bar has the focus is
// what the models say, and a page draws it. Nothing on a page takes a
// key by itself, so that a row of any length is drawn a screen at a
// time, and the focus is where the model says whatever is built.

import 'dart:async';

import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/browse.dart';
import 'package:ecran_kit/models/library.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app/back.dart';
import '../app/root.dart';
import '../design/look.dart';
import 'browse_page.dart';
import 'side_bar.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.root, required this.link});

  final Root root;

  /// What is kept of the server: the library is made with it, and ended
  /// when the app is no longer joined to it.
  final ServerLink link;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> with WidgetsBindingObserver {
  late final Joined _joined = widget.root.joined(widget.link);
  final FocusNode _focus = FocusNode(debugLabel: 'the library');
  late final void Function() _endLibrary;
  void Function()? _endPage;
  BrowseModel? _heard;

  LibraryModel get _model => _joined.model;

  static final Map<LogicalKeyboardKey, Move> _arrows = {
    LogicalKeyboardKey.arrowLeft: Move.left,
    LogicalKeyboardKey.arrowRight: Move.right,
    LogicalKeyboardKey.arrowUp: Move.up,
    LogicalKeyboardKey.arrowDown: Move.down,
  };

  /// What a remote's centre is, and a keyboard's.
  static final Set<LogicalKeyboardKey> _centre = {
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.gameButtonA,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_model.page.show());
    _hearThePage();
    _endLibrary = _model.listen(_changed);
    _focus.requestFocus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _endLibrary();
    _endPage?.call();
    _joined.leave();
    _focus.dispose();
    super.dispose();
  }

  /// Somebody came back to the app: the page that shows is asked for
  /// again, as at every return to it.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_model.page.show());
  }

  /// The page that shows is the one that is listened to.
  void _hearThePage() {
    final page = _model.page;
    if (identical(page, _heard)) return;
    _endPage?.call();
    _heard = page;
    _endPage = page.listen(_changed);
  }

  /// Something a model shows has changed: what is on the screen now is
  /// asked for, and drawn.
  void _changed() {
    _hearThePage();
    _model.page.see(rows: Look.rowsInView, cards: Look.postersInView);
    if (mounted) setState(() {});
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final to = _arrows[event.logicalKey];
    if (to != null) {
      // A held arrow goes on along a row, and does not open the side
      // bar at the row's end.
      _arrow(to, held: event is KeyRepeatEvent);
      return KeyEventResult.handled;
    }
    if (_centre.contains(event.logicalKey)) {
      if (event is KeyDownEvent) _press();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _arrow(Move to, {required bool held}) {
    final model = _model;
    if (model.sideBarIsOpen) {
      switch (to) {
        case Move.up:
          model.moveEntry(down: false);
        case Move.down:
          model.moveEntry(down: true);
        case Move.right:
          model.closeSideBar();
        case Move.left:
          break;
      }
      return;
    }
    // Left of a row's first card, and of a page with no card, is the
    // side bar.
    if (!model.page.move(to) && to == Move.left && !held) model.openSideBar();
  }

  /// The remote's centre.
  void _press() {
    final model = _model;
    if (model.sideBarIsOpen) {
      if (model.press(model.entry) is Opened) unawaited(model.page.show());
      return;
    }
    // A page with nothing to show has one button. A press on a poster
    // opens nothing yet.
    if (model.page.problem != null) unawaited(model.page.retry());
  }

  /// The remote's Back; false: the app is left.
  bool _back() {
    switch (_model.back()) {
      case OpenedTheSideBar():
        return true;
      case WentHome():
        unawaited(_model.page.show());
        return true;
      case LeavesTheApp():
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final root = widget.root;
    final model = _model;
    return OnBack(
      onBack: _back,
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        child: ColoredBox(
          key: const ValueKey('library'),
          color: Look.ground,
          child: Stack(children: [
            Positioned.fill(
              left: Look.rail,
              child: BrowsePage(
                key: ValueKey('page.${model.section.name}'),
                model: model.page,
                phrases: root.phrases,
                pictures: _joined.pictures,
                hasFocus: !model.sideBarIsOpen,
              ),
            ),
            if (model.sideBarIsOpen) const Positioned.fill(left: Look.rail, child: ColoredBox(color: Look.scrim)),
            Positioned(left: 0, top: 0, bottom: 0, child: SideBar(model: model, phrases: root.phrases)),
          ]),
        ),
      ),
    );
  }
}
