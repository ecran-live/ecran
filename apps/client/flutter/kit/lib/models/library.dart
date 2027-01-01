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

/// The side bar was open: it is closed, and the focus is back on the card
/// it came from.
final class ClosedTheSideBar extends Back {
  const ClosedTheSideBar(this.card);
  final BrowseCard? card;
}

/// From further down a page: to its first card.
final class WentToTheTop extends Back {
  const WentToTheTop(this.card);
  final BrowseCard card;
}

/// From the top of another page than Home: Home.
final class WentHome extends Back {
  const WentHome();
}

/// From the top of Home: out of the app, which is the system's to do.
final class LeavesTheApp extends Back {
  const LeavesTheApp();
}

/// The library under a remote: which section shows, the side bar at its
/// left edge, and what Back does.
///
/// **The sections are a side bar, always there**: left from a row's first
/// poster opens it to the sections' names, with the focus on the page's
/// own entry; right or Back closes it, and the focus is back on the card
/// it came from. **Back goes to a page's top, then Home, then out of the
/// app**, and nothing depends on another button.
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

  /// Left from a row's first poster.
  void openSideBar() {
    if (sideBarIsOpen) return;
    sideBarIsOpen = true;
    changed();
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
    if (sideBarIsOpen) return ClosedTheSideBar(closeSideBar());
    final top = page.top;
    if (top != null) {
      page.lastFocus = top;
      changed();
      return WentToTheTop(top);
    }
    if (section != AppSection.home) {
      _log.note('${_name(section)}: ${_name(AppSection.home)} opened by Back');
      page.leaveAtTheTop();
      section = AppSection.home;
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
