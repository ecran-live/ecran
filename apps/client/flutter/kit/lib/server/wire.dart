// The contract's shapes, read: the one file that knows how a server
// writes an answer (`packages/contract/schemas`). Each kind is copied
// member by member into the app's own words, each member held to the
// bounds its schema gives; an answer that is off anywhere is refused
// whole. Held by the tests to the contract's own example files: every
// good one is read, every bad one refused.
//
// A member the contract does not name is passed over: a newer server may
// say more. A member the contract says must not be there is refused.

import 'dart:convert';
import 'dart:typed_data';

import '../domain/server.dart';
import '../domain/titles.dart';
import 'bytes.dart';

/// An answer that is not what the contract says it is. Its words name the
/// member and never hold a byte of the answer.
class NotTheContract implements Exception {
  const NotTheContract(this.what);
  final String what;

  @override
  String toString() => 'not the contract: $what';
}

/// Text with nothing in it that is not drawn.
final RegExp _drawn = RegExp(r'^[^\u0000-\u001f\u007f-\u009f\u2028\u2029]+$');
final RegExp _imdb = RegExp(r'^tt[0-9]{7,10}$');
final RegExp _day = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');
final RegExp _word = RegExp(r'^[a-z][a-z-]{1,31}$');
final RegExp _shelfId = RegExp(r'^[a-z][a-z0-9-]{1,63}$');
final RegExp _bytes = RegExp(r'^[A-Za-z0-9_-]+$');

/// One object of an answer, and where in the answer it is.
final class _Object {
  _Object(Object? value, this._at) : _members = value is Map<String, dynamic> ? value : throw NotTheContract('$_at is no object');

  factory _Object.of(String json, String kind) {
    final Object? value;
    try {
      value = jsonDecode(json);
    } on FormatException {
      throw NotTheContract('$kind is no JSON');
    }
    return _Object(value, kind);
  }

  final Map<String, dynamic> _members;
  final String _at;

  Never _off(String name, String why) => throw NotTheContract('$_at.$name $why');

  bool has(String name) => _members.containsKey(name);

  /// A member the contract says is never there.
  void never(String name) {
    if (has(name)) _off(name, 'is not said here');
  }

  _Object object(String name) => has(name) ? _Object(_members[name], '$_at.$name') : _off(name, 'is not there');

  String text(String name, {RegExp? pattern, int min = 0, int? max}) {
    final value = _members[name];
    if (value is! String) _off(name, has(name) ? 'is no text' : 'is not there');
    final length = value.runes.length;
    if (length < min || (max != null && length > max)) _off(name, 'is of no length it may have');
    if (pattern != null && !pattern.hasMatch(value)) _off(name, 'is not written as it must be');
    return value;
  }

  String? textOr(String name, {RegExp? pattern, int min = 0, int? max}) =>
      has(name) ? text(name, pattern: pattern, min: min, max: max) : null;

  /// A line of somebody else's text: drawn characters, and not too many.
  String? lineOr(String name, int max) => textOr(name, pattern: _drawn, min: 1, max: max);

  int whole(String name, int min, int max) {
    final value = _members[name];
    if (value is! num || value != value.truncate()) _off(name, has(name) ? 'is no whole number' : 'is not there');
    if (value < min || value > max) _off(name, 'is out of its bounds');
    return value.toInt();
  }

  int? wholeOr(String name, int min, int max) => has(name) ? whole(name, min, max) : null;

  double? numberOr(String name, {required double max}) {
    if (!has(name)) return null;
    final value = _members[name];
    if (value is! num || value > max || value.isNaN) _off(name, 'is no number it may be');
    return value.toDouble();
  }

  bool flag(String name) {
    final value = _members[name];
    if (value is! bool) _off(name, has(name) ? 'is neither true nor false' : 'is not there');
    return value;
  }

  bool? flagOr(String name) => has(name) ? flag(name) : null;

  List<Object?> list(String name, {int min = 0, int? max, bool distinct = false}) {
    final value = _members[name];
    if (value is! List<dynamic>) _off(name, has(name) ? 'is no list' : 'is not there');
    if (value.length < min || (max != null && value.length > max)) _off(name, 'is of no length it may have');
    if (distinct && value.toSet().length != value.length) _off(name, 'says a thing twice');
    return value;
  }

  List<Object?> listOr(String name, {int? max, bool distinct = false}) =>
      has(name) ? list(name, max: max, distinct: distinct) : const [];

  /// A list of lines of somebody else's text, none said twice.
  List<String> lines(String name, {required int most, required int each}) => [
        for (final line in listOr(name, max: most, distinct: true))
          line is String && line.runes.length <= each && _drawn.hasMatch(line) ? line : _off(name, 'holds what is no line'),
      ];

  T oneOf<T>(String name, Map<String, T> words) {
    final value = _members[name];
    final found = value is String ? words[value] : null;
    return found ?? _off(name, has(name) ? 'is no word it may be' : 'is not there');
  }

  /// Bytes as the contract writes them.
  Uint8List bytes(String name, {RegExp? pattern, int min = 0, int? max}) =>
      unwire(text(name, pattern: pattern ?? _bytes, min: min, max: max)) ?? _off(name, 'is no bytes');
}

const Map<String, TitleKind> _kinds = {'movie': TitleKind.film, 'series': TitleKind.series};
const Map<String, Picture> _pictures = {'poster': Picture.poster, 'wide': Picture.wide, 'logo': Picture.logo};

String _imdbId(_Object title) => title.object('ids').text('imdb', pattern: _imdb);

Set<Picture> _picturesOf(_Object title, {required bool logo}) => {
      for (final word in title.list('pictures', max: logo ? 3 : 2, distinct: true))
        (word is String && (logo || word != 'logo') ? _pictures[word] : null) ??
            (throw const NotTheContract('a picture is no word it may be')),
    };

/// `GET /v1/server`: whether an Ecran server that speaks this contract
/// answers there. It throws where what answers is no server of Ecran's.
bool readServerSpeaks(String json, String version) {
  final server = _Object.of(json, 'server');
  if (server._members['product'] != 'ecran') throw const NotTheContract('server.product is not Ecran');
  final pattern = RegExp(r'^v[1-9][0-9]{0,3}$');
  final spoken = [
    for (final one in server.list('contract', min: 1, max: 16, distinct: true))
      one is String && pattern.hasMatch(one) ? one : throw const NotTheContract('server.contract holds what is no version'),
  ];
  return spoken.contains(version);
}

/// `GET /v1/first-start`.
FirstStart readFirstStart(String json) => _Object.of(json, 'first-start')
    .oneOf('state', const {'open': FirstStart.open, 'closed': FirstStart.closed, 'owned': FirstStart.owned});

/// The answer to `POST /v1/pairing`.
PairingAnswer readPairingAnswer(String json) {
  final answer = _Object.of(json, 'pairing-answer');
  if (answer.oneOf('state', const {'waiting': false, 'answered': true})) {
    return PairingAnswered(
      (answer.bytes('message', pattern: RegExp(r'^[A-Za-z0-9_-]{43}$'))),
      (answer.bytes('proof', pattern: RegExp(r'^[A-Za-z0-9_-]{86}$'))),
    );
  }
  answer
    ..never('message')
    ..never('proof');
  return const PairingWaits();
}

/// The answer to `POST /v1/pairing/proof`: what the server sealed.
Uint8List readPairingDone(String json) => _Object.of(json, 'pairing-done').bytes('sealed', min: 22, max: 4096);

/// What a pairing's last word holds, once opened.
Handover readHandover(String json) {
  final handover = _Object.of(json, 'handover');
  return Handover(
    key: (handover.object('server').bytes('key', min: 32, max: 1024)),
    credential: handover.text('credential', pattern: RegExp(r'^[A-Za-z0-9_-]{22}\.[A-Za-z0-9_-]{43}$')),
  );
}

/// `GET /v1/device`.
KnownDevice readDevice(String json) {
  final device = _Object.of(json, 'device');
  final since = device.text('since', pattern: RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?Z$'));
  return KnownDevice(
    name: device.text('name', min: 1, max: 64),
    platform: device.textOr('platform', pattern: RegExp(r'^[a-z]{2,16}$')),
    since: DateTime.tryParse(since) ?? (throw const NotTheContract('device.since is no moment')),
    isAGuests: device.flagOr('guest') ?? false,
  );
}

/// The word of an answer that is not the one asked for; null where the
/// answer is no failure of the contract's.
String? readFailureWord(String json) {
  try {
    return _Object.of(json, 'failure').object('error').text('word', pattern: RegExp(r'^[a-z]+(-[a-z]+)*$'), max: 64);
  } on NotTheContract {
    return null;
  }
}

/// `GET /v1/rows`.
ServerRows readRows(String json) {
  final answer = _Object.of(json, 'rows');
  final rowId = RegExp(r'^[a-z][a-z0-9-]{1,31}/[a-z0-9][a-z0-9-]{0,31}$');
  final rows = <ServerRow>[];
  for (final (at, one) in answer.list('rows').indexed) {
    final row = _Object(one, 'rows[$at]');
    rows.add(ServerRow(
      id: row.text('id', pattern: rowId),
      name: row.text('name', pattern: _drawn, min: 1, max: 60),
      titles: [
        for (final each in row.list('titles', max: 100)) _rowTitle(_Object(each, 'rows[$at].title')),
      ],
    ));
  }
  return ServerRows(rows: rows, partial: answer.flag('partial'));
}

ListedTitle _rowTitle(_Object title) {
  title
    ..never('season')
    ..never('episode');
  return ListedTitle(
    id: _imdbId(title),
    kind: title.oneOf('kind', _kinds),
    name: title.lineOr('name', 200),
    year: title.wholeOr('year', 1870, 2999),
    here: title.flagOr('here'),
  );
}

/// `GET /v1/shelves?page=…`: which shelves a page has.
List<NamedShelf> readShelves(String json) => [
      for (final (at, one) in _Object.of(json, 'shelves').list('shelves', max: 40).indexed) _namedShelf(_Object(one, 'shelves[$at]')),
    ];

NamedShelf _namedShelf(_Object shelf) => NamedShelf(
      id: shelf.text('id', pattern: _shelfId),
      kind: shelf.oneOf('kind', _kinds),
      order: shelf.text('order', pattern: _word),
      genre: shelf.textOr('genre', pattern: _word),
      anime: shelf.flagOr('anime') ?? false,
      year: shelf.wholeOr('year', 1870, 2999),
    );

/// `GET /v1/shelves/<id>`: a shelf's titles.
Shelf readShelf(String json) {
  final shelf = _Object.of(json, 'shelf');
  return Shelf(
    id: shelf.text('id', pattern: _shelfId),
    titles: [
      for (final (at, one) in shelf.list('titles', max: 40).indexed) _shelfTitle(_Object(one, 'shelf.titles[$at]')),
    ],
  );
}

ListedTitle _shelfTitle(_Object title) {
  title
    ..never('season')
    ..never('episode');
  return ListedTitle(
    id: _imdbId(title),
    kind: title.oneOf('kind', _kinds),
    name: title.text('name', pattern: _drawn, min: 1, max: 200),
    year: title.wholeOr('year', 1870, 2999),
    words: title.lineOr('words', 2000),
    rating: title.numberOr('rating', max: 10),
    pictures: _picturesOf(title, logo: false),
  );
}

/// `GET /v1/titles/<imdb id>`: what the server says of one title.
TitleDetail readTitle(String json) {
  final title = _Object.of(json, 'title');
  return TitleDetail(
    title: ListedTitle(
      id: _imdbId(title),
      kind: title.oneOf('kind', _kinds),
      name: title.text('name', pattern: _drawn, min: 1, max: 200),
      year: title.wholeOr('year', 1870, 2999),
      words: title.lineOr('words', 2000),
      rating: title.numberOr('rating', max: 10),
      pictures: _picturesOf(title, logo: true),
    ),
    until: title.wholeOr('until', 1870, 2999),
    minutes: title.wholeOr('minutes', 1, 6000),
    genres: title.lines('genres', most: 8, each: 80),
    cast: title.lines('cast', most: 12, each: 80),
    directors: title.lines('directors', most: 12, each: 80),
    writers: title.lines('writers', most: 12, each: 80),
    released: title.textOr('released', pattern: _day),
    countries: title.lines('countries', most: 8, each: 80),
    seasons: [
      for (final (at, one) in title.listOr('seasons', max: 200).indexed) _season(_Object(one, 'title.seasons[$at]')),
    ],
  );
}

Season _season(_Object season) => Season(
      number: season.whole('number', 0, 9999),
      episodes: [
        for (final one in season.list('episodes', max: 5000)) _episode(_Object(one, '${season._at}.episode')),
      ],
    );

Episode _episode(_Object episode) => Episode(
      number: episode.whole('number', 1, 99999),
      hasPicture: episode.flag('picture'),
      name: episode.lineOr('name', 200),
      words: episode.lineOr('words', 2000),
      aired: episode.textOr('aired', pattern: _day),
      minutes: episode.wholeOr('minutes', 1, 6000),
    );

/// What a device says of itself, to be sealed: an introduction.
String writeIntroduction({required String name, required String platform}) => jsonEncode({'name': name, 'platform': platform});

/// The first step of a pairing.
String writePairingAsk({required List<int> session, required List<int> message}) =>
    jsonEncode({'session': wire(session), 'message': wire(message)});

/// The second step.
String writePairingProof({required List<int> session, required List<int> proof, required List<int> sealed}) =>
    jsonEncode({'session': wire(session), 'proof': wire(proof), 'sealed': wire(sealed)});
