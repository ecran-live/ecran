// What every page's model is: something a page listens to, which says
// when what it shows has changed. The kit names no Flutter, so this is
// its own; an app hands it to whatever draws.

abstract class Model {
  final List<void Function()> _heard = [];
  bool _left = false;

  /// Told each time something the page shows has changed. What it gives
  /// back ends the listening.
  void Function() listen(void Function() changed) {
    _heard.add(changed);
    return () => _heard.remove(changed);
  }

  /// The page is gone: what is still on its way changes nothing, and
  /// nobody is told of anything any more.
  void leave() {
    _left = true;
    _heard.clear();
  }

  /// Whether the page is gone.
  bool get hasLeft => _left;

  /// Says that what the page shows has changed.
  void changed() {
    if (_left) return;
    for (final one in List.of(_heard)) {
      one();
    }
  }
}
