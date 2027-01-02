// The door a phone comes in by, asked over a socket as a phone's browser
// asks it, and as somebody who is no phone might: its one address, its
// two methods, how much it takes, and that nothing listens once it is
// shut. The sockets are this machine's own.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecran/system/door.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:flutter_test/flutter_test.dart';

const DoorPage words = DoorPage(
  language: 'en',
  asks: 'Your server\'s address, for the TV',
  send: 'Send to the TV',
  hint: 'Only the address <as it is>',
  sent: 'Sent. Look at the TV.',
  then: 'The TV asks before it connects.',
  another: 'Send another address',
);

typedef Answer = ({int status, Map<String, String> headers, String body});

/// One request, written as it is given, and what came back; a status of
/// 0 where the door said nothing and hung up.
Future<Answer> asked(OpenDoor door, String head, {List<int> body = const [], Duration wait = const Duration(seconds: 5)}) async {
  final at = Uri.parse(door.address);
  final socket = await Socket.connect(at.host, at.port);
  final got = <int>[];
  final done = Completer<void>();
  void end() {
    if (!done.isCompleted) done.complete();
  }

  socket.listen((piece) {
    got.addAll(piece);
    // An answer is whole once as much of it came as it says it has.
    final text = latin1.decode(got);
    final cut = text.indexOf('\r\n\r\n');
    final length = RegExp(r'content-length: (\d+)', caseSensitive: false).firstMatch(cut < 0 ? '' : text.substring(0, cut));
    if (length != null && got.length - cut - 4 >= int.parse(length.group(1)!)) end();
  }, onError: (Object _) => end(), onDone: end);
  try {
    socket.add(utf8.encode('$head\r\nHost: ${at.host}:${at.port}\r\nConnection: close\r\n\r\n'));
    socket.add(body);
    await socket.flush();
  } on SocketException {
    // The door hung up while it was written to.
  }
  await done.future.timeout(wait, onTimeout: () {});
  socket.destroy();
  final text = utf8.decode(got, allowMalformed: true);
  final cut = text.indexOf('\r\n\r\n');
  if (cut < 0) return (status: 0, headers: const <String, String>{}, body: '');
  final lines = text.substring(0, cut).split('\r\n');
  return (
    status: int.parse(lines.first.split(' ')[1]),
    headers: {
      for (final line in lines.skip(1)) line.substring(0, line.indexOf(':')).toLowerCase(): line.substring(line.indexOf(':') + 1).trim(),
    },
    body: text.substring(cut + 4),
  );
}

String form(String address) => 'address=${Uri.encodeQueryComponent(address)}';

Future<Answer> posted(OpenDoor door, String path, String body, {String more = ''}) {
  final bytes = utf8.encode(body);
  return asked(door, 'POST $path HTTP/1.1\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: ${bytes.length}$more', body: bytes);
}

void main() {
  late List<String> sent;
  String? why;
  final opened = <OpenDoor>[];

  Future<OpenDoor> open({Duration? sendWithin}) async {
    final door = SocketDoor(
      own: () async => InternetAddress.loopbackIPv4,
      chance: Random(7),
      sendWithin: sendWithin ?? const Duration(seconds: 5),
    );
    final one = (await door.open(
        page: words,
        onSent: (typed) {
          sent.add(typed);
          return why;
        }))!;
    opened.add(one);
    return one;
  }

  String pathOf(OpenDoor door) => Uri.parse(door.address).path;

  setUp(() {
    sent = [];
    why = null;
  });

  tearDown(() async {
    for (final one in opened) {
      await one.close();
    }
    opened.clear();
  });

  test('it listens on the address it was handed, at a port the system gives, under a word of its own', () async {
    final door = await open();
    final at = Uri.parse(door.address);
    expect(at.scheme, 'http');
    expect(at.host, '127.0.0.1');
    expect(at.port, greaterThan(1023));
    expect(pathOf(door), matches(RegExp('^/[$wordLetters]{$wordLength}\$')));
    expect(door.shown, door.address.substring('http://'.length));
    expect(door.shown, isNot(contains('http')));
  });

  test('the word is made anew at every opening, of letters and digits none of which is read as another', () {
    final chance = Random.secure();
    final words = {for (var i = 0; i < 200; i++) doorWord(chance)};
    expect(words.length, 200);
    expect(words.every((word) => word.length == 8), isTrue);
    expect(wordLetters.split('').toSet().intersection({'0', '1', 'o', 'l', 'i'}), isEmpty);
    expect(wordLetters.length, 31);
  });

  test('the page is one form that goes back to the same address, with no script and nothing fetched', () async {
    final door = await open();
    final page = await asked(door, 'GET ${pathOf(door)} HTTP/1.1');
    expect(page.status, 200);
    expect(page.headers['content-type'], 'text/html; charset=utf-8');
    expect(page.headers['cache-control'], 'no-store');
    expect(page.headers['content-security-policy'], startsWith("default-src 'none';"));
    expect(page.headers['content-security-policy'], contains("form-action 'self'"));
    expect(page.headers['referrer-policy'], 'no-referrer');
    expect(page.headers['x-content-type-options'], 'nosniff');
    expect(page.body, startsWith('<!doctype html><html lang="en">'));
    // A slash is written as its number, which a browser reads as a slash.
    expect(page.body, contains('<form method="post" action="&#47;${pathOf(door).substring(1)}">'));
    expect(page.body, contains('Your server&#39;s address, for the TV'));
    expect(page.body, contains('Only the address &lt;as it is&gt;'), reason: 'a word is drawn as text');
    expect(page.body, contains('<button>Send to the TV</button>'));
    for (final none in ['<script', ' src=', 'url(', '@import', '<link', '<img', 'http://', 'https://']) {
      expect(page.body.contains(none), isFalse, reason: none);
    }
    expect(sent, isEmpty);
  });

  test('anything but its own address is nothing, with no page, and is handed to nobody', () async {
    final door = await open();
    final path = pathOf(door);
    for (final other in ['/', '/k7m2q9xt', '$path/', '$path/more', '$path?address=192.168.1.20', '/${path.substring(1).toUpperCase()}']) {
      final answer = await asked(door, 'GET $other HTTP/1.1');
      expect(answer.status, 404, reason: other);
      expect(answer.body, isEmpty, reason: other);
    }
    expect((await posted(door, '/', form('192.168.1.20'))).status, 404);
    expect((await posted(door, '$path?x=1', form('192.168.1.20'))).status, 404);
    expect(sent, isEmpty);
  });

  test('what a phone typed is handed on as it was typed, and the phone is told that it was sent', () async {
    final door = await open();
    final answer = await posted(door, pathOf(door), form('https://server.example.com'));
    expect(answer.status, 200);
    expect(sent, ['https://server.example.com']);
    expect(answer.body, contains('Sent. Look at the TV.'));
    expect(answer.body, contains('The TV asks before it connects.'));
    expect(answer.body, contains('<a href="&#47;${pathOf(door).substring(1)}">Send another address</a>'));
    expect(answer.body, isNot(contains('<form')));
    expect(answer.body, isNot(contains('server.example.com')));
  });

  test('what was not taken stands in the field again under the sentence about it, each drawn as text', () async {
    final door = await open();
    why = 'That is <b>no</b> address & never was.';
    const typed = '"><script>alert(1)</script>';
    final answer = await posted(door, pathOf(door), form(typed));
    expect(answer.status, 200);
    expect(sent, [typed]);
    expect(answer.body, contains('<p class="why">That is &lt;b&gt;no&lt;&#47;b&gt; address &amp; never was.</p>'));
    expect(answer.body, contains('value="&quot;&gt;&lt;script&gt;alert(1)&lt;&#47;script&gt;"'));
    expect(answer.body, isNot(contains('<script')));
    expect(answer.body, contains('<form method="post"'));
  });

  test('a form\'s body is read as a browser writes one, and what is written wrongly as it stands', () {
    String of(String body) => fieldOf(Uint8List.fromList(latin1.encode(body)));
    expect(of('address=192.168.1.20'), '192.168.1.20');
    expect(of('address=https%3A%2F%2Fserver.example.com%3a8443'), 'https://server.example.com:8443');
    expect(of('other=1&address=a+b&more=2'), 'a b');
    expect(of('address=%C4%83'), 'ă');
    expect(of('address=100%25'), '100%');
    expect(of('address=%zz%4'), '%zz%4');
    expect(of('address=%ff'), '\u{fffd}');
    expect(of('address='), '');
    expect(of('other=192.168.1.20'), '');
    expect(of(''), '');
    expect(of('xaddress=1'), '');
  });

  test('more than two kibibytes is refused, said or not, and handed to nobody', () async {
    final door = await open();
    final path = pathOf(door);
    expect((await posted(door, path, form('a' * (mostSent - 8)))).status, 200);
    expect(sent.single.length, mostSent - 8);
    sent.clear();

    final said = await posted(door, path, form('a' * mostSent));
    expect(said.status, anyOf(413, 0));
    // What says that it is more is refused before any of it is read:
    // the door does not wait for what was never sent.
    final began = DateTime.now();
    final unread = await asked(door, 'POST $path HTTP/1.1\r\nContent-Length: ${mostSent + 1}', wait: const Duration(seconds: 3));
    expect(unread.status, 413);
    expect(DateTime.now().difference(began), lessThan(const Duration(seconds: 2)));
    // Sent in pieces that do not say how much they are.
    final pieces = utf8.encode('${(mostSent + 400).toRadixString(16)}\r\n${form('a' * (mostSent + 392))}\r\n0\r\n\r\n');
    final unsaid = await asked(door, 'POST $path HTTP/1.1\r\nTransfer-Encoding: chunked', body: pieces);
    expect(unsaid.status, anyOf(413, 0));
    expect(sent, isEmpty);
    // The door answers the next one.
    expect((await asked(door, 'GET $path HTTP/1.1')).status, 200);
  });

  test('every other method is refused, and handed to nobody', () async {
    final door = await open();
    for (final method in ['PUT', 'DELETE', 'PATCH', 'OPTIONS', 'HEAD']) {
      final answer = await asked(door, '$method ${pathOf(door)} HTTP/1.1\r\nContent-Length: 0');
      expect(answer.status, 405, reason: method);
      expect(answer.body, isEmpty, reason: method);
    }
    expect(sent, isEmpty);
  });

  test('a phone that does not finish what it sends is cut off, and nothing was sent', () async {
    final door = await open(sendWithin: const Duration(milliseconds: 200));
    final started = DateTime.now();
    final answer = await asked(
      door,
      'POST ${pathOf(door)} HTTP/1.1\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: 40',
      body: utf8.encode('address=192.168'),
    );
    expect(answer.status, 0);
    expect(DateTime.now().difference(started), lessThan(const Duration(seconds: 4)), reason: 'it was the door that hung up');
    expect(sent, isEmpty);
    expect((await asked(door, 'GET ${pathOf(door)} HTTP/1.1')).status, 200);
  });

  test('once it is shut nothing listens, and whoever was connected is cut off', () async {
    final door = await open();
    final at = Uri.parse(door.address);
    final staying = await Socket.connect(at.host, at.port);
    final gone = Completer<void>();
    void went() {
      if (!gone.isCompleted) gone.complete();
    }

    staying.listen((_) {}, onDone: went, onError: (Object _) => went());
    staying.add(utf8.encode('POST ${at.path} HTTP/1.1\r\nHost: x\r\nContent-Length: 40\r\n\r\naddress='));
    await staying.flush();
    // The door has the request in hand by now, and waits for its rest:
    // one that it had not begun to read would be let go by any closing.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect((await asked(door, 'GET ${at.path} HTTP/1.1')).status, 200);

    await door.close();
    await gone.future.timeout(const Duration(seconds: 3));
    staying.destroy();
    await expectLater(Socket.connect(at.host, at.port, timeout: const Duration(seconds: 2)), throwsA(isA<SocketException>()));
    expect(sent, isEmpty);
  });

  test('a television with no address of a home\'s, or one it may not listen on, has no door', () async {
    String? none(String typed) => null;
    expect(await SocketDoor(own: () async => null).open(page: words, onSent: none), isNull);
    // An address that is no address of this machine's.
    expect(await SocketDoor(own: () async => InternetAddress('192.0.2.1')).open(page: words, onSent: none), isNull);
    expect(await SocketDoor(own: () async => throw const SocketException('no network')).open(page: words, onSent: none), isNull);
  });

  test('the address a phone is told is one of the home\'s in numbers: a wired network\'s before a wireless one\'s', () {
    expect(pickOwn([('wlan0', '192.168.1.57')]), '192.168.1.57');
    expect(pickOwn([('wlan0', '192.168.1.57'), ('eth0', '192.168.1.58')]), '192.168.1.58');
    expect(pickOwn([('tun0', '10.8.0.2'), ('wlan0', '192.168.1.57')]), '192.168.1.57');
    expect(pickOwn([('rmnet0', '10.20.30.40')]), '10.20.30.40');
    expect(pickOwn([('wlan0', '192.168.1.57'), ('wlan0', '192.168.1.60')]), '192.168.1.57');
    // What is the machine's own, what no network gave, what is no home's,
    // and what is no address in numbers of the older kind.
    expect(pickOwn([('lo', '127.0.0.1'), ('wlan0', '169.254.7.7'), ('eth0', '203.0.113.7'), ('eth1', '100.64.0.7'), ('wlan1', 'fd00::57'), ('eth2', 'tv.local')]), isNull);
    expect(pickOwn([]), isNull);
  });
}
