// The door a phone comes in by: one small page that the television
// itself serves on the home's network, over Dart's own sockets, while
// the page that shows its address is on the screen.
//
// It decides nothing. What a phone typed is handed on as it was typed,
// and the phone is shown what comes back. What it holds is how little
// it takes: one path, which nobody knows who has not seen the screen or
// listened to the network; two methods; a body of two kibibytes, sent
// within seconds. The page has no script and fetches nothing, and every
// word on it is drawn as text.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/ports.dart';

/// The most a phone may send, in bytes.
const int mostSent = 2048;

/// How many letters and digits the door's own word has, and which: none
/// that is read as another.
const int wordLength = 8;
const String wordLetters = 'abcdefghjkmnpqrstuvwxyz23456789';

class SocketDoor implements PhoneDoor {
  /// `own`: the television's address on the home's network. `sendWithin`:
  /// how long a phone has to send what it typed; `idleFor`: how long a
  /// connection that says nothing is kept.
  SocketDoor({
    Future<InternetAddress?> Function()? own,
    Random? chance,
    this.sendWithin = const Duration(seconds: 5),
    this.idleFor = const Duration(seconds: 10),
  })  : _own = own ?? ownAddress,
        _chance = chance ?? Random.secure();

  final Future<InternetAddress?> Function() _own;
  final Random _chance;
  final Duration sendWithin;
  final Duration idleFor;

  /// It listens on the one address that the picture holds, at a port the
  /// system gives. A television that has no such address, or may not
  /// listen, has no door.
  @override
  Future<OpenDoor?> open({required DoorPage page, required String? Function(String typed) onSent}) async {
    final HttpServer server;
    final InternetAddress address;
    try {
      final own = await _own();
      if (own == null) return null;
      address = own;
      server = await HttpServer.bind(address, 0);
    } on IOException {
      return null;
    }
    server
      ..idleTimeout = idleFor
      ..defaultResponseHeaders.clear();
    final path = '/${doorWord(_chance)}';
    server.listen(
      (request) => unawaited(_answer(request, path, page, onSent)),
      onError: (Object _) {},
    );
    return _Open(server, 'http://${address.address}:${server.port}$path');
  }

  Future<void> _answer(HttpRequest request, String path, DoorPage page, String? Function(String typed) onSent) async {
    final response = request.response;
    response.headers
      ..set('cache-control', 'no-store')
      ..set('content-security-policy', "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'")
      ..set('referrer-policy', 'no-referrer')
      ..set('x-content-type-options', 'nosniff');
    try {
      // Anything but the door's own address is nothing, with no page:
      // whoever asks learns only that something listens.
      if (request.uri.path != path || request.uri.hasQuery) {
        response.statusCode = HttpStatus.notFound;
      } else if (request.method == 'GET') {
        _draw(response, doorHtml(page, path));
      } else if (request.method == 'POST') {
        final typed = await _typed(request).timeout(sendWithin);
        if (typed == null) {
          // It is told so, and cut off: the rest of it is not waited for.
          response
            ..statusCode = HttpStatus.requestEntityTooLarge
            ..contentLength = 0;
          return await _cut(response, saying: true);
        }
        final why = onSent(typed);
        _draw(response, why == null ? sentHtml(page, path) : doorHtml(page, path, why: why, typed: typed));
      } else {
        response.statusCode = HttpStatus.methodNotAllowed;
      }
      await response.close();
    } on TimeoutException {
      // A phone that does not finish is cut off, and nothing was sent.
      await _cut(response);
    } on IOException {
      // Whoever asked is gone, or the door was shut under them: there is
      // nothing left to hang up, and Dart's server is told of it once.
    }
  }

  /// Hangs up. `saying`: the answer's first lines are written before.
  static Future<void> _cut(HttpResponse response, {bool saying = false}) async {
    try {
      final socket = await response.detachSocket(writeHeaders: saying);
      if (saying) await socket.flush();
      socket.destroy();
    } on IOException {
      // It was gone already.
    } on StateError {
      // Its answer had begun: closing the door ends it.
    }
  }

  static void _draw(HttpResponse response, String html) {
    final bytes = utf8.encode(html);
    response
      ..statusCode = HttpStatus.ok
      ..headers.set('content-type', 'text/html; charset=utf-8')
      ..contentLength = bytes.length
      ..add(bytes);
  }

  /// What the form's one field held, or null where more was sent than a
  /// form of one field is.
  static Future<String?> _typed(HttpRequest request) async {
    if (request.contentLength > mostSent) return null;
    final body = BytesBuilder(copy: false);
    await for (final piece in request) {
      body.add(piece);
      if (body.length > mostSent) return null;
    }
    return fieldOf(body.takeBytes());
  }
}

class _Open implements OpenDoor {
  _Open(this._server, this.address);
  final HttpServer _server;

  @override
  final String address;

  @override
  String get shown => address.substring('http://'.length);

  /// Whoever is still connected is cut off with it.
  @override
  Future<void> close() => _server.close(force: true);
}

/// The door's own word: made anew at every opening, by a source of
/// chance that nobody guesses.
String doorWord(Random chance) =>
    String.fromCharCodes([for (var at = 0; at < wordLength; at++) wordLetters.codeUnitAt(chance.nextInt(wordLetters.length))]);

/// The television's own address on the home's network, as the system
/// says it. Nobody on a network is asked.
Future<InternetAddress?> ownAddress() async {
  final all = await NetworkInterface.list(type: InternetAddressType.IPv4);
  final picked = pickOwn([
    for (final one in all)
      for (final address in one.addresses) (one.name, address.address),
  ]);
  return picked == null ? null : InternetAddress(picked, type: InternetAddressType.IPv4);
}

/// Which of a device's addresses a phone is told: one in numbers of the
/// older kind, of a home's network by the kit's own rule, and not one a
/// device gives itself where no network gave it one. A wired network's
/// before a wireless one's, and those before any other.
String? pickOwn(List<(String, String)> named) {
  int rank(String name) => name.startsWith('eth') ? 0 : (name.startsWith('wlan') ? 1 : 2);
  final ofAHome = [
    for (final (name, address) in named)
      if (_four.hasMatch(address) && ServerAddress.isAtHome(address) && !address.startsWith('127.') && !address.startsWith('169.254.'))
        (rank(name), address),
  ];
  if (ofAHome.isEmpty) return null;
  var best = ofAHome.first;
  for (final one in ofAHome.skip(1)) {
    if (one.$1 < best.$1) best = one;
  }
  return best.$2;
}

final RegExp _four = RegExp(r'^[0-9]{1,3}(\.[0-9]{1,3}){3}$');

/// The field `address` of a form's body, as a browser writes one. What
/// is written wrongly is read as it stands: the rule for an address
/// judges it after.
String fieldOf(Uint8List body) {
  const name = 'address=';
  for (final pair in latin1.decode(body).split('&')) {
    if (!pair.startsWith(name)) continue;
    final written = pair.codeUnits.sublist(name.length);
    final bytes = BytesBuilder();
    for (var at = 0; at < written.length; at++) {
      final unit = written[at];
      final high = at + 2 < written.length ? _hex(written[at + 1]) : -1;
      final low = at + 2 < written.length ? _hex(written[at + 2]) : -1;
      if (unit == 0x25 && high >= 0 && low >= 0) {
        bytes.addByte(high * 16 + low);
        at += 2;
      } else {
        bytes.addByte(unit == 0x2b ? 0x20 : unit);
      }
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  }
  return '';
}

int _hex(int unit) {
  if (unit >= 0x30 && unit <= 0x39) return unit - 0x30;
  final lower = unit | 0x20;
  return lower >= 0x61 && lower <= 0x66 ? lower - 0x61 + 10 : -1;
}

const HtmlEscape _text = HtmlEscape();

const String _style = 'body{margin:0;background:#0e0c13;color:#f1eef7;font:18px/1.45 system-ui,sans-serif}'
    'main{max-width:26em;margin:0 auto;padding:2em 1.4em}'
    'h1{font-size:1.5em;margin:0 0 1.2em}'
    'label,p{display:block;margin:0 0 .8em}'
    'input,button{font:inherit;width:100%;box-sizing:border-box;padding:.7em .8em;border-radius:.6em;margin:0 0 .8em}'
    'input{background:#14121a;color:#f1eef7;border:2px solid #8b5cf6}'
    'button{background:#f1eef7;color:#14121a;border:0;font-weight:600}'
    '.soft{color:#a8a2b8;font-size:.85em}'
    '.why{color:#f87171}'
    'a{color:#f1eef7}';

String _whole(DoorPage page, String inside) => '<!doctype html><html lang="${_text.convert(page.language)}"><head><meta charset="utf-8">'
    '<meta name="viewport" content="width=device-width, initial-scale=1"><title>Ecran</title><style>$_style</style></head>'
    '<body><main><h1>Ecran</h1>$inside</main></body></html>';

/// The page a phone is shown: one field. `why`: what is said over the
/// field of what was typed and not taken, which stands in it again.
String doorHtml(DoorPage page, String path, {String? why, String typed = ''}) => _whole(
      page,
      '<form method="post" action="${_text.convert(path)}">'
      '<label for="address">${_text.convert(page.asks)}</label>'
      '${why == null ? '' : '<p class="why">${_text.convert(why)}</p>'}'
      '<input id="address" name="address" type="text" inputmode="url" autocapitalize="none" autocorrect="off" '
      'autocomplete="off" spellcheck="false" maxlength="300" required autofocus value="${_text.convert(typed)}">'
      '<button>${_text.convert(page.send)}</button></form>'
      '<p class="soft">${_text.convert(page.hint)}</p>',
    );

/// What a phone is shown once its address was taken.
String sentHtml(DoorPage page, String path) => _whole(
      page,
      '<p>${_text.convert(page.sent)}</p><p class="soft">${_text.convert(page.then)}</p>'
      '<p><a href="${_text.convert(path)}">${_text.convert(page.another)}</a></p>',
    );
