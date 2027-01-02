// What the remote's Back does. The page that shows says it; where no
// page has a use for it, Back leaves the app, as a television's rules
// ask.

import 'package:flutter/widgets.dart';

/// Who is asked when Back is pressed: the one that came last first.
class Backs {
  final List<bool Function()> _asked = [];

  /// `handler` says whether it took the press. What is given back ends
  /// its being asked.
  void Function() add(bool Function() handler) {
    _asked.add(handler);
    return () => _asked.remove(handler);
  }

  /// False: nobody took it, and the app is left.
  bool back() {
    for (final one in _asked.reversed.toList()) {
      if (one()) return true;
    }
    return false;
  }
}

class BackScope extends InheritedWidget {
  const BackScope({super.key, required this.backs, required super.child});

  final Backs backs;

  static Backs of(BuildContext context) => context.getInheritedWidgetOfExactType<BackScope>()!.backs;

  @override
  bool updateShouldNotify(BackScope old) => !identical(old.backs, backs);
}

/// While it shows, Back is put to `onBack` first, which says whether it
/// took the press.
class OnBack extends StatefulWidget {
  const OnBack({super.key, required this.onBack, required this.child});

  final bool Function() onBack;
  final Widget child;

  @override
  State<OnBack> createState() => _OnBackState();
}

class _OnBackState extends State<OnBack> {
  void Function()? _end;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _end ??= BackScope.of(context).add(() => widget.onBack());
  }

  @override
  void dispose() {
    _end?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
