import '../domain/ports.dart';
import '../domain/titles.dart';
import '../phrasebook/phrasebook.dart';
import 'browse.dart';
import 'model.dart';

/// The app's sections, in the order the side bar lists them.
enum AppSection {
  search,
  home,
  series,
  films,
  anime,
  settings,
  whoIsWatching;

  /// What the side bar calls it.
  String called(SectionPhrases sections) => switch (this) {
        AppSection.search => sections.search,
        AppSection.home => sections.home,
        AppSection.series => sections.series,
        AppSection.films => sections.films,
        AppSection.anime => sections.anime,
        AppSection.settings => sections.settings,
        AppSection.whoIsWatching => sections.whoIsWatching,
      };

  /// The page to browse it is; null for a section that is none.
  ShelfPage? get page => switch (this) {
        AppSection.home => ShelfPage.home,
        AppSection.series => ShelfPage.series,
        AppSection.films => ShelfPage.films,
        AppSection.anime => ShelfPage.anime,
        _ => null,
      };

  /// Whether its page is made. **One that is not stands in its place,
  /// dimmed, and takes no focus**: nothing in the side bar moves when it
  /// comes.
  bool get isBuilt => page != null;
}

/// What a press on one of the side bar's entries did.
sealed class SideBarPress {
  const SideBarPress();
}

/// The entry of the page that shows: back to its top, where the focus
/// goes; null where the page has no card.
final class BackToTheTop extends SideBarPress {
  const BackToTheTop(this.card);
  final BrowseCard? card;
}

final class Opened extends SideBarPress {
  const Opened(this.section);
  final AppSection section;
}

/// An entry whose page is not made: nothing.
final class NothingYet extends SideBarPress {
  const NothingYet();
}

/// What the remote's Back did.
sealed class Back {
  const Back();
}

/// From a page: the side bar is open, with the focus on the page's own
/// entry.
final class OpenedTheSideBar extends Back {
  const OpenedTheSideBar();
}

/// From the side bar of another page than Home: Home, and the side bar
/// stays open, on Home's entry.
final class WentHome extends Back {
  const WentHome();
}

/// From the side bar of Home: out of the app, which is the system's to
/// do.
final class LeavesTheApp extends Back {
  const LeavesTheApp();
}

/// The library under a remote: which section shows, the side bar at its
/// left edge, and what Back does.
///
/// **The sections are a side bar, always there**: left from a row's first
/// poster, or Back, opens it to the sections' names, with the focus on
/// the page's own entry; right closes it, and the focus is back on the
/// card it came from. **Back opens the side bar, then goes Home, then out
/// of the app**, as a television with a menu at its left has it: Back
/// never closes the side bar, so nothing opens and closes in turn, and
/// nothing depends on another button.
class LibraryModel extends Model {
  LibraryModel({required Library library, required EventLog log, required Phrasebook phrases})
      : _library = library,
        _log = log,
        _phrases = phrases;

  final Library _library;
  final EventLog _log;
  final Phrasebook _phrases;
  final Map<AppSection, BrowseModel> _pages = {};

  /// The section that shows.
  AppSection section = AppSection.home;
  bool sideBarIsOpen = false;

  /// The side bar's entry under the focus, while it is open.
  AppSection entry = AppSection.home;

  /// The side bar's entries, top to bottom.
  List<AppSection> get entries => AppSection.values;

  /// The page that shows.
  BrowseModel get page => pageOf(section);

  /// A section's page, made when it is first asked for and kept: a page
  /// somebody comes back to is as they left it.
  BrowseModel pageOf(AppSection section) => _pages.putIfAbsent(
        section,
        () => BrowseModel(page: section.page ?? ShelfPage.home, library: _library, log: _log, phrases: _phrases),
      );

  /// Left from a row's first poster: the focus is on the entry of the
  /// page that shows.
  void openSideBar() {
    if (sideBarIsOpen) return;
    sideBarIsOpen = true;
    entry = section;
    changed();
  }

  /// Up or down the side bar, over what is not made yet. False: nothing
  /// is that way.
  bool moveEntry({required bool down}) {
    if (!sideBarIsOpen) return false;
    final built = entries.where((one) => one.isBuilt).toList();
    final next = built.indexOf(entry) + (down ? 1 : -1);
    if (next < 0 || next >= built.length) return false;
    entry = built[next];
    changed();
    return true;
  }

  /// Right from the side bar: the focus is back on the card it came from.
  BrowseCard? closeSideBar() {
    if (!sideBarIsOpen) return null;
    sideBarIsOpen = false;
    changed();
    return page.lastFocus ?? page.firstCard;
  }

  /// A press on one of the side bar's entries: the page's own goes back
  /// to the page's top, any other opens that section.
  SideBarPress press(AppSection entry) {
    if (!entry.isBuilt) return const NothingYet();
    sideBarIsOpen = false;
    if (entry == section) {
      _log.note('${_name(section)}: side bar: ${_name(entry)}, back to the page\'s top');
      page.leaveAtTheTop();
      changed();
      return BackToTheTop(page.firstCard);
    }
    _log.note('${_name(section)}: side bar: ${_name(entry)} opened');
    // A page left this way is left at its top.
    page.leaveAtTheTop();
    section = entry;
    changed();
    return Opened(entry);
  }

  /// The remote's Back.
  Back back() {
    if (!sideBarIsOpen) {
      openSideBar();
      return const OpenedTheSideBar();
    }
    if (section != AppSection.home) {
      _log.note('${_name(section)}: ${_name(AppSection.home)} opened by Back');
      page.leaveAtTheTop();
      section = AppSection.home;
      entry = AppSection.home;
      changed();
      return const WentHome();
    }
    return const LeavesTheApp();
  }

  @override
  void leave() {
    for (final page in _pages.values) {
      page.leave();
    }
    super.leave();
  }

  /// For the log, which is English whatever the app speaks.
  static String _name(AppSection section) => switch (section) {
        AppSection.search => 'search',
        AppSection.home => 'home',
        AppSection.series => 'series',
        AppSection.films => 'films',
        AppSection.anime => 'anime',
        AppSection.settings => 'settings',
        AppSection.whoIsWatching => 'who is watching',
      };
}
