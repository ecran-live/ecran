// What a remote presses: something that takes the focus, shows that it
// has it, and does one thing when the centre is pressed. Every action of
// the app is one of these: nothing is reached by a key alone.

import 'package:flutter/widgets.dart';

import 'look.dart';

/// Takes the focus and a press. `builder` draws it, told whether it has
/// the focus: a television shows that by what is drawn, whichever way
/// the focus came.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onPress, required this.builder, this.focusNode, this.autofocus = false});

  final VoidCallback onPress;
  final Widget Function(BuildContext context, bool hasFocus) builder;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hasFocus = false;

  late final Map<Type, Action<Intent>> _actions = {
    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
      widget.onPress();
      return null;
    }),
  };

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        actions: _actions,
        onFocusChange: (now) => setState(() => _hasFocus = now),
        child: GestureDetector(onTap: widget.onPress, child: widget.builder(context, _hasFocus)),
      );
}

/// The frame of what is pressed: a line around it, and the ink as its
/// ground while it has the focus.
class Framed extends StatelessWidget {
  const Framed({super.key, required this.hasFocus, required this.child});

  final bool hasFocus;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: hasFocus ? Look.ink : null,
          border: Border.all(color: hasFocus ? Look.ink : Look.line, width: 1.5),
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9), child: child),
      );
}

/// A button: a word in a frame.
class PressButton extends StatelessWidget {
  const PressButton({super.key, required this.says, required this.onPress, this.focusNode, this.autofocus = false});

  final String says;
  final VoidCallback onPress;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Pressable(
        onPress: onPress,
        focusNode: focusNode,
        autofocus: autofocus,
        builder: (context, hasFocus) => Framed(
          hasFocus: hasFocus,
          child: Text(says, style: Look.words.copyWith(color: hasFocus ? Look.onFocus : Look.ink, fontWeight: FontWeight.w600)),
        ),
      );
}

/// A line of a list: what it is at the left, and a word about it at the
/// right.
class ListEntry extends StatelessWidget {
  const ListEntry({
    super.key,
    required this.says,
    required this.onPress,
    this.beside,
    this.isQuiet = false,
    this.focusNode,
    this.autofocus = false,
  });

  final String says;
  final String? beside;

  /// Said in the soft colour: an entry that is a way on, and no thing.
  final bool isQuiet;
  final VoidCallback onPress;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Pressable(
        onPress: onPress,
        focusNode: focusNode,
        autofocus: autofocus,
        builder: (context, hasFocus) => Framed(
          hasFocus: hasFocus,
          child: Row(children: [
            Expanded(
              child: Text(
                says,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Look.words.copyWith(
                  color: hasFocus ? Look.onFocus : (isQuiet ? Look.soft : Look.ink),
                  fontWeight: hasFocus ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            if (beside != null)
              Text(beside!, style: Look.quiet.copyWith(color: hasFocus ? Look.softOnFocus : Look.soft)),
          ]),
        ),
      );
}

/// A page of words in the screen's middle: what the first launch's pages
/// are laid out in.
class WordsPage extends StatelessWidget {
  const WordsPage({super.key, required this.children, this.width = Look.pageWidth, this.gap = Look.gap, this.atTheTop = false});

  final List<Widget> children;

  /// Whether it stands at the screen's top, and not in its middle: a
  /// television's keyboard comes over the lower half of the screen, and
  /// the system says nothing of where it is.
  final bool atTheTop;

  /// How much of the screen's width it takes, and the room between two
  /// of its pieces: a page that says much is wider and closer.
  final double width;
  final double gap;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Look.ground,
        child: Align(
          alignment: atTheTop ? Alignment.topCenter : Alignment.center,
          child: Padding(
            padding: EdgeInsets.only(top: atTheTop ? Look.top : 0),
            child: FractionallySizedBox(
              widthFactor: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (at, child) in children.indexed) ...[if (at > 0) SizedBox(height: gap), child],
                ],
              ),
            ),
          ),
        ),
      );
}
