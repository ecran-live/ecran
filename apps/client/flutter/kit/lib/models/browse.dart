import 'dart:async';

import '../domain/failure.dart';
import '../domain/ports.dart';
import '../domain/titles.dart';
import '../phrasebook/phrasebook.dart';
import 'loadable.dart';
import 'model.dart';

/// A row of a page, under its heading: one of the server's own (its
/// collection's, or one a plugin brings) or a shelf of its catalogue.
class BrowseRow {
  const BrowseRow({required this.key, required this.name, required this.isTheServers});

  /// The server's word for it, which nothing is read from: a row's id
  /// (`collection/new`) or a shelf's (`series-popular`).
  final String key;

  /// Its heading, in the language the app speaks; a plugin's row by the
  /// name its plugin gives it.
  final String name;
  final bool isTheServers;

  @override
  bool operator ==(Object other) => other is BrowseRow && other.key == key && other.name == name;

  @override
  int get hashCode => Object.hash(key, name);
}

/// A card of a page: a title in a row.
class BrowseCard {
  const BrowseCard(this.row, this.title);
  final String row;
  final String title;

  @override
  bool operator ==(Object other) => other is BrowseCard && other.row == row && other.title == title;

  @override
  int get hashCode => Object.hash(row, title);

  @override
  String toString() => '$title in $row';
}

/// A remote's four arrows.
enum Move { left, right, up, down }

/// What the top of a page shows: the title under the focus.
class Preview {
  const Preview(this.title, {this.notHere = false});
  final ListedTitle title;

  /// The server says it has nothing of it to play yet.
  final bool notHere;
}

/// How a shelf the server named is worded.
abstract final class BrowseLayout {
  /// A page of one kind does not say the kind again ("Popular",
  /// "Comedy"); the anime page says "anime"; any other row says what it
  /// holds ("Popular series", "Comedy films"). **By what the server says
  /// the shelf is, never by its word for it.** Null: the app has no words
  /// for such a shelf, and it is left out.
  static ShelfHeading? heading(NamedShelf shelf, ShelfPage page) {
    final kind = shelf.kind == TitleKind.series ? HeadingKind.series : HeadingKind.films;
    final Genre? genre;
    if (shelf.genre == null) {
      genre = null;
    } else {
      genre = Genre.of(shelf.genre!);
      if (genre == null) return null;
    }
    // A shelf of what is new says of which year.
    if (shelf.order == 'new' && shelf.year == null) return null;
    if (shelf.anime) {
      return switch ((shelf.order, genre)) {
        ('popular', final Genre of) => AnimeGenre(of),
        ('popular', null) => PopularAnime(kind),
        ('top-rated', null) => TopRatedAnime(kind),
        _ => null,
      };
    }
    final here = (page == ShelfPage.series && shelf.kind == TitleKind.series) || (page == ShelfPage.films && shelf.kind == TitleKind.film);
    return switch ((shelf.order, genre)) {
      ('popular', final Genre of) => here ? GenreHere(of) : GenreOf(of, kind),
      ('popular', null) => here ? const PopularHere() : PopularOf(kind),
      ('new', null) => here ? const NewThisYear() : NewOf(kind),
      ('top-rated', null) => here ? const TopRatedHere() : TopRatedOf(kind),
      ('trending', null) => TrendingThisWeek(kind),
      _ => null,
    };
  }
}

/// The rows the server brought to the home page, as the page shows them,
/// and what a newer answer makes of them.
class RowsFromServer {
  List<ServerRow> rows = const [];

  /// Takes the server's newest answer; true where it changed anything. A
  /// row with nothing in it is none. The row that has the focus stays as
  /// it is, whatever the answer says of it: the next return finds the
  /// focus elsewhere. And where a plugin did not answer, a row that is
  /// missing stays too.
  bool take(ServerRows answer, {String? focus}) {
    final next = answer.rows.where((row) => row.titles.isNotEmpty).toList();
    for (final (place, old) in rows.indexed) {
      final hasFocus = focus == old.id;
      final now = next.indexWhere((row) => row.id == old.id);
      if (now >= 0) {
        if (hasFocus) next[now] = old;
      } else if (hasFocus || answer.partial) {
        next.insert(place < next.length ? place : next.length, old);
      }
    }
    final changed = !_same(rows, next);
    rows = next;
    return changed;
  }

  static bool _same(List<ServerRow> a, List<ServerRow> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (identical(a[i], b[i])) continue;
      if (a[i].id != b[i].id || a[i].name != b[i].name || a[i].titles.length != b[i].titles.length) return false;
      for (var t = 0; t < a[i].titles.length; t++) {
        final one = a[i].titles[t], other = b[i].titles[t];
        if (one.id != other.id || one.kind != other.kind || one.name != other.name || one.year != other.year || one.here != other.here) {
          return false;
        }
      }
    }
    return true;
  }
}

/// A page to browse: rows of titles under a large preview of whichever
/// one the focus is on.
///
/// **Which rows the catalogue has is the server's to say**: the page asks
/// once (`lookForShelves`), lists none of the catalogue's until it was
/// answered, and words each by what the server says it is; one the app
/// has no words for is left out. A shelf's titles are asked for when it
/// first comes into view, and once. A shelf that fails or comes back
/// empty is left out; the page only says that something is wrong when it
/// has nothing at all to show. **The app lists no row of its own**: where
/// the server has no catalogue the page says so in one sentence.
///
/// **The home page has the server's own rows**, asked for at every
/// return to it: its collection first, under the app's own words for it,
/// then those its plugins bring, by the names they give them. They name
/// titles and little more, so a title is asked of the server when its
/// card comes onto the screen (`describe`), and for no card that does
/// not.
class BrowseModel extends Model {
  BrowseModel({required this.page, required Library library, required EventLog log, required Phrasebook phrases})
      : _library = library,
        _log = log,
        _phrases = phrases;

  final ShelfPage page;
  final Library _library;
  final EventLog _log;
  final Phrasebook _phrases;

  /// The page's rows of posters, top to bottom, under the collection's:
  /// the rows a plugin brings, then the catalogue's shelves.
  List<BrowseRow> shelves = const [];

  /// The server's own collection, the home page's first row; null while
  /// the server has none, or has not said.
  BrowseRow? collection;

  final Map<String, Loadable<List<ListedTitle>>> _rows = {};
  final Map<String, NamedShelf> _named = {};

  /// Per row of the server's, which of its titles it says it has nothing
  /// to play of yet.
  final Map<String, Set<String>> _dimmed = {};
  Preview? preview;

  /// The card that had the focus last; null before any had it.
  BrowseCard? lastFocus;

  /// Per row, the title that had the focus there last: the row is drawn
  /// from it, and the focus comes back to it.
  final Map<String, String> _lastInRow = {};

  /// The catalogue is still to say which shelves the page has.
  bool _awaitsShelves = true;
  bool _asksShelves = false;
  String? _shelvesFailure;
  bool _hasNoCatalogue = false;

  final RowsFromServer _fromServer = RowsFromServer();
  bool _asksRows = false;
  bool _rowsWereRead = false;

  /// What the server said of the titles of its rows, and which of them it
  /// is being asked of, or does not know.
  final Map<String, ListedTitle> _described = {};
  final Set<String> _describing = {};
  final Set<String> _unknown = {};

  /// Somebody moved the focus: the preview is theirs from then on.
  bool _previewIsChosen = false;

  bool get _hasTheServersRows => page == ShelfPage.home;

  // What the page shows.

  /// The rows worth drawing, top to bottom: the collection's, then those
  /// still to come and those that came with something in them.
  List<BrowseRow> get visibleRows => [
        if (collection != null) collection!,
        for (final row in shelves)
          if (switch (_rows[row.key]) {
            null || Loading() => true,
            Loaded(:final value) => value.isNotEmpty,
            Failed() => false,
          })
            row,
      ];

  /// What a row has of its titles; null before it was asked for.
  Loadable<List<ListedTitle>>? state(BrowseRow row) => _rows[row.key];

  List<ListedTitle>? titles(BrowseRow row) => _rows[row.key]?.value;

  /// Whether a card is drawn dimmed: the server says it has nothing of
  /// the title to play yet. Only a row of the server's own knows.
  bool isNotHere(ListedTitle title, BrowseRow row) => _dimmed[row.key]?.contains(title.id) ?? false;

  /// The page has nothing at all to show, and why: the server has no
  /// catalogue (what its owner does about it), the catalogue could not
  /// say which shelves there are, or every shelf that was asked for
  /// failed. Null while anything is there or still to come.
  String? get problem {
    if (visibleRows.isNotEmpty) return null;
    // The home page's rows are the server's own: it says that there is no
    // catalogue only once it knows that it has none of those.
    if (_hasNoCatalogue) return _hasTheServersRows && !_rowsWereRead ? null : _phrases.failures.noCatalogueWhatToDo;
    if (_shelvesFailure != null) return _shelvesFailure;
    if (_awaitsShelves) return null;
    if (_hasTheServersRows && !_rowsWereRead) return null;
    for (final row in shelves) {
      if (_rows[row.key] case Failed(:final why)) return why;
    }
    return _phrases.browse.catalogueHasNothing;
  }

  /// What `problem` is a problem of, over it.
  String get problemHeadline => _hasNoCatalogue ? _phrases.failures.noCatalogue : _phrases.browse.catalogueNotReached;

  /// Under what the page has, where it has something and the catalogue
  /// could still not say which shelves there are: on the pages that are
  /// the catalogue's to fill, the reason. Null on the home page, whose
  /// rows are the server's own, and where `problem` says it already.
  String? get notice {
    if (page == ShelfPage.home || problem != null) return null;
    return _hasNoCatalogue ? _phrases.failures.noCatalogueYet : _shelvesFailure;
  }

  // Asking.

  /// Each time the page shows: which shelves it has, where that is not
  /// known yet, and on the home page the server's own rows again.
  Future<void> show() async {
    await Future.wait([lookForShelves(), refreshRows()]);
  }

  /// Which shelves the catalogue has for this page, asked once: a
  /// catalogue that could not be asked, or a server that has none, is
  /// asked again at `retry()`, and at the page's next showing.
  Future<void> lookForShelves() async {
    if (!_awaitsShelves || _asksShelves) return;
    _asksShelves = true;
    String? exact;
    // Null: the server has no catalogue to name any.
    final asked = await outcome<List<NamedShelf>?>(_phrases.failures, () async {
      try {
        return await _library.shelves(page);
      } on NoCatalogue {
        return null;
      }
    }, exactly: (said) => exact = said);
    _asksShelves = false;
    if (hasLeft) return;
    switch (asked) {
      case Loaded(value: null):
        // Asked again when the page next shows: its owner may have given
        // the server a key since.
        _shelvesFailure = null;
        if (!_hasNoCatalogue) {
          _hasNoCatalogue = true;
          _log.note('${page.name}: the server has no catalogue to name any rows');
        }
      case Loaded(value: final named?):
        _hasNoCatalogue = false;
        final known = {for (final row in shelves) row.key};
        final its = <BrowseRow>[];
        for (final shelf in named) {
          final heading = BrowseLayout.heading(shelf, page);
          if (heading == null || known.contains(shelf.id) || its.any((row) => row.key == shelf.id)) continue;
          _named[shelf.id] = shelf;
          its.add(BrowseRow(key: shelf.id, name: _phrases.browse.heading(heading), isTheServers: false));
        }
        shelves = [...shelves, ...its];
        _awaitsShelves = false;
        _shelvesFailure = null;
        _log.note('${page.name}: the catalogue names ${named.length} row(s), ${its.length} with words here');
      case Failed(:final why):
        _shelvesFailure = why;
        _log.note('${page.name}: the catalogue could not be asked which rows there are: ${exact ?? why}');
      case Loading():
        break;
    }
    changed();
  }

  /// When a row first comes into view.
  Future<void> load(BrowseRow row) async {
    // A row of the server's own comes with its titles.
    if (row.isTheServers || _rows.containsKey(row.key) || !_named.containsKey(row.key)) return;
    _rows[row.key] = const Loading();
    changed();
    String? exact;
    final asked = await outcome<List<ListedTitle>>(_phrases.failures, () async {
      final seen = <String>{};
      return [
        for (final title in (await _library.shelf(row.key)).titles)
          if (seen.add(title.id)) title,
      ];
    }, exactly: (said) => exact = said);
    if (hasLeft) return;
    _rows[row.key] = asked;
    switch (asked) {
      case Loaded(:final value):
        _log.note('${page.name} row "${row.key}": ${value.length} titles');
        if (preview == null && value.isNotEmpty) preview = Preview(value.first);
      case Failed(:final why):
        _log.note('${page.name} row "${row.key}" failed: ${exact ?? why}');
      case Loading():
        break;
    }
    changed();
  }

  /// The rows the server brings, asked for at every return to the home
  /// page: something may have come, or a plugin been turned on. The row
  /// that had the focus last is not changed, and an asking that fails
  /// changes nothing.
  Future<void> refreshRows() async {
    if (!_hasTheServersRows || _asksRows) return;
    _asksRows = true;
    final ServerRows answer;
    try {
      answer = await _library.rows();
    } on Exception catch (failure) {
      _asksRows = false;
      if (hasLeft) return;
      _rowsWereRead = true;
      _log.note('home: the server\'s rows could not be asked for: ${failure is Failure ? failure : 'something unexpected'}');
      changed();
      return;
    }
    _asksRows = false;
    if (hasLeft) return;
    _rowsWereRead = true;
    if (_fromServer.take(answer, focus: lastFocus?.row)) {
      _showRows();
      _log.note('home: the server\'s rows${answer.partial ? ' (not everybody it asked answered)' : ''}: '
          '${_fromServer.rows.isEmpty ? 'none' : _fromServer.rows.map((row) => '"${row.name}" ${row.titles.length}').join(', ')}');
    }
    changed();
  }

  void _showRows() {
    BrowseRow row(ServerRow of) =>
        BrowseRow(key: of.id, name: of.isTheCollections ? _phrases.browse.myCollection : of.name, isTheServers: true);
    final kept = {for (final of in _fromServer.rows) of.id};
    final gone = [
      for (final old in [if (collection != null) collection!, ...shelves])
        if (old.isTheServers && !kept.contains(old.key)) old.key,
    ];
    for (final key in gone) {
      _rows.remove(key);
      _dimmed.remove(key);
    }
    for (final of in _fromServer.rows) {
      final seen = <String>{};
      _rows[of.id] = Loaded([
        for (final title in of.titles)
          if (seen.add(title.id)) _described[title.id] ?? title,
      ]);
      final notHere = {
        for (final title in of.titles)
          if (title.here == false) title.id,
      };
      if (notHere.isEmpty) {
        _dimmed.remove(of.id);
      } else {
        _dimmed[of.id] = notHere;
      }
    }
    final own = _fromServer.rows.where((of) => of.isTheCollections).firstOrNull;
    collection = own == null ? null : row(own);
    shelves = [
      for (final of in _fromServer.rows)
        if (!identical(of, own)) row(of),
      for (final old in shelves)
        if (!old.isTheServers) old,
    ];
    // The page opens on the server's own, also when a shelf came first.
    final first = visibleRows.where((one) => one.isTheServers).firstOrNull;
    final leads = first == null ? null : titles(first)?.firstOrNull;
    if (!_previewIsChosen && first != null && leads != null) preview = Preview(leads, notHere: isNotHere(leads, first));
  }

  /// A card of one of the server's rows came onto the screen: the server
  /// is asked what its catalogue says of the title. One it does not know
  /// keeps what its row said of it; one it could not be asked for is
  /// asked for when its card is next there.
  Future<void> describe(ListedTitle title, BrowseRow row) async {
    if (!row.isTheServers || _described.containsKey(title.id) || _unknown.contains(title.id) || !_describing.add(title.id)) return;
    final ListedTitle found;
    try {
      found = (await _library.title(title.id, title.kind)).title;
    } on Exception catch (failure) {
      if (failure is Failure && failure.kind == FailureKind.unknownTitle) _unknown.add(title.id);
      return;
    } finally {
      _describing.remove(title.id);
    }
    if (hasLeft || found.id != title.id) return;
    _described[title.id] = found;
    for (final key in _rows.keys.toList()) {
      final its = _rows[key];
      if (its is! Loaded<List<ListedTitle>> || !key.contains('/')) continue;
      final place = its.value.indexWhere((one) => one.id == found.id);
      if (place < 0) continue;
      _rows[key] = Loaded([...its.value]..[place] = found);
    }
    final shown = preview;
    if (shown != null && shown.title.id == found.id) preview = Preview(found, notHere: shown.notHere);
    changed();
  }

  /// Every failed shelf again, after the page said it had nothing.
  Future<void> retry() async {
    if (_shelvesFailure != null || _hasNoCatalogue) {
      _shelvesFailure = null;
      _awaitsShelves = true;
      await lookForShelves();
    }
    final failed = [
      for (final row in shelves)
        if (_rows[row.key] is Failed) row,
    ];
    for (final row in failed) {
      _rows.remove(row.key);
    }
    await Future.wait([for (final row in failed.take(3)) load(row)]);
    if (_hasTheServersRows) await refreshRows();
  }

  // The focus.

  /// The focus is on a card: the top of the page shows its title.
  void focus(ListedTitle title, BrowseRow row) {
    _previewIsChosen = true;
    lastFocus = BrowseCard(row.key, title.id);
    _lastInRow[row.key] = title.id;
    preview = Preview(_described[title.id] ?? title, notHere: isNotHere(title, row));
    changed();
  }

  /// The first card of the page's first row; null while it has none.
  BrowseCard? get firstCard {
    final row = visibleRows.firstOrNull;
    final first = row == null ? null : titles(row)?.firstOrNull;
    return row == null || first == null ? null : BrowseCard(row.key, first.id);
  }

  /// The card under the focus: the one that had it last, where the page
  /// still has it; the first of its row where the row lost it; and else
  /// the page's first. Null while the page has no card.
  BrowseCard? get focused {
    final last = lastFocus;
    if (last != null) {
      final row = visibleRows.where((one) => one.key == last.row).firstOrNull;
      final its = row == null ? null : titles(row);
      if (row != null && its != null && its.isNotEmpty) {
        return its.any((title) => title.id == last.title) ? last : BrowseCard(row.key, its.first.id);
      }
    }
    return firstCard;
  }

  /// Where a row is drawn from: the place of the title that had the
  /// focus there last, and its first where none had.
  int leads(BrowseRow row) {
    final last = _lastInRow[row.key];
    if (last == null) return 0;
    final at = titles(row)?.indexWhere((title) => title.id == last) ?? -1;
    return at < 0 ? 0 : at;
  }

  /// One of the remote's arrows, from the card under the focus. Along a
  /// row to the card beside it; up or down to the row beside it, at the
  /// card that had the focus there last. False: nothing is that way, or
  /// the row that way has not come yet. **Left of a row's first card is
  /// no card**: what is there is the library's to say.
  bool move(Move to) {
    final from = focused;
    if (from == null) return false;
    final rows = visibleRows;
    final at = rows.indexWhere((row) => row.key == from.row);
    final its = at < 0 ? null : titles(rows[at]);
    if (its == null) return false;
    final place = its.indexWhere((title) => title.id == from.title);
    switch (to) {
      case Move.left || Move.right:
        final next = place + (to == Move.left ? -1 : 1);
        if (place < 0 || next < 0 || next >= its.length) return false;
        focus(its[next], rows[at]);
      case Move.up || Move.down:
        final next = at + (to == Move.up ? -1 : 1);
        if (next < 0 || next >= rows.length) return false;
        final theirs = titles(rows[next]);
        if (theirs == null || theirs.isEmpty) return false;
        focus(theirs[leads(rows[next])], rows[next]);
    }
    return true;
  }

  /// What is on the screen of a page that draws so many rows from the
  /// one under the focus, and so many cards of each from the one it is
  /// drawn from: those rows are asked for, and of the server's own rows
  /// those cards are asked about. Nothing that is not on the screen is.
  void see({required int rows, required int cards}) {
    final all = visibleRows;
    final from = focused;
    final first = from == null ? 0 : all.indexWhere((row) => row.key == from.row);
    for (final row in all.skip(first < 0 ? 0 : first).take(rows).toList()) {
      unawaited(load(row));
      for (final title in (titles(row) ?? const <ListedTitle>[]).skip(leads(row)).take(cards).toList()) {
        unawaited(describe(title, row));
      }
    }
  }

  /// The page is left by the side bar, or sent back to its top: its
  /// first card has the focus, every row is drawn from its first, and
  /// whoever comes back to it finds its first row.
  void leaveAtTheTop() {
    _lastInRow.clear();
    final first = firstCard;
    lastFocus = first;
    if (first == null) return;
    final row = visibleRows.first;
    final title = titles(row)!.first;
    preview = Preview(_described[title.id] ?? title, notHere: isNotHere(title, row));
  }
}
