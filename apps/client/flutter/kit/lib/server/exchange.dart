// One request to a server, whose status is part of the answer: over plain
// HTTP or a certificate the system judges, or over TLS held to the one
// key a pairing handed over (docs/spec/encryption.md). No redirect is
// followed: what is sent to a server goes nowhere else.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../pairing/seal.dart' show same;

/// Why a request got no answer. None holds an address's path or a byte of
/// what came.
sealed class AskFault implements Exception {
  const AskFault();
}

final class TimedOut extends AskFault {
  const TimedOut();
}

/// Nothing answers there.
final class Unreachable extends AskFault {
  const Unreachable();
}

/// Whoever answers does not show the key of the pairing: another server,
/// and nothing was sent to it.
final class AnotherKey extends AskFault {
  const AnotherKey();
}

/// No secure connection could be made to a name: its certificate is not
/// in order. Whoever runs the server mends it.
final class NotSecure extends AskFault {
  const NotSecure(this.host);
  final String host;
}

/// More came than an answer may be.
final class TooLarge extends AskFault {
  const TooLarge();
}

class Answer {
  const Answer(this.status, this.type, this.body);
  final int status;

  /// The answer's own word for what it is, `application/json`, without
  /// what follows a semicolon; empty where it says none.
  final String type;
  final Uint8List body;
}

abstract interface class Exchange {
  /// It throws an [AskFault], and nothing else.
  Future<Answer> send(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    List<int>? body,
    Duration timeout = const Duration(seconds: 10),
    int most = 4 << 20,
  });

  void close();
}

/// The exchange over Dart's own sockets.
class SocketExchange implements Exchange {
  /// For what is asked before a device is paired, and at a name with a
  /// certificate: plain HTTP, or TLS as the system's own authorities
  /// judge it.
  SocketExchange({required String userAgent})
      : _held = false,
        _client = HttpClient() {
    _set(userAgent);
  }

  /// Held to a key: a client that sends nothing to whoever shows another.
  ///
  /// Dart asks `badCertificateCallback` only for a certificate its own
  /// trust refused; with no trusted authority at all, that is every
  /// certificate, at every connection, before a byte of a request is
  /// written. That whoever answers holds the key's private half is the
  /// handshake's to see to. Nothing else of the certificate is read:
  /// nobody vouches for it, it names no address and its days have no end.
  SocketExchange.heldTo(Uint8List key, {required String userAgent})
      : _held = true,
        _client = HttpClient(
          context: SecurityContext(withTrustedRoots: false)..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3,
        ) {
    _client.badCertificateCallback = (certificate, host, port) {
      final shown = keyOf(certificate.der);
      return shown != null && same(shown, key);
    };
    _set(userAgent);
  }

  final HttpClient _client;
  final bool _held;

  void _set(String userAgent) {
    _client
      ..findProxy = ((_) => 'DIRECT')
      ..connectionTimeout = const Duration(seconds: 8)
      ..userAgent = userAgent;
  }

  @override
  Future<Answer> send(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    List<int>? body,
    Duration timeout = const Duration(seconds: 10),
    int most = 4 << 20,
  }) async {
    // A held exchange never asks in the clear.
    if (_held && url.scheme != 'https') throw const Unreachable();
    try {
      return await _send(method, url, headers, body, most).timeout(timeout);
    } on TimeoutException {
      throw const TimedOut();
    } on HandshakeException {
      throw _held ? const AnotherKey() : NotSecure(url.host);
    } on TlsException {
      throw _held ? const AnotherKey() : NotSecure(url.host);
    } on SocketException {
      throw const Unreachable();
    } on HttpException {
      throw const Unreachable();
    }
  }

  Future<Answer> _send(String method, Uri url, Map<String, String> headers, List<int>? body, int most) async {
    final request = await _client.openUrl(method, url);
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    if (body != null) {
      request.contentLength = body.length;
      request.add(body);
    }
    final answer = await request.close();
    final bytes = BytesBuilder(copy: false);
    await for (final part in answer) {
      if (bytes.length + part.length > most) {
        throw const TooLarge();
      }
      bytes.add(part);
    }
    return Answer(answer.statusCode, answer.headers.contentType?.mimeType ?? '', bytes.takeBytes());
  }

  @override
  void close() => _client.close(force: true);
}

/// The public key a certificate carries, as it carries it (its
/// SubjectPublicKeyInfo, whole): the seventh thing in what is signed, or
/// the sixth where no version is written. Null for what is no certificate.
Uint8List? keyOf(Uint8List der) {
  try {
    final certificate = _Piece.at(der, 0);
    final signed = _Piece.at(der, certificate.inside);
    var at = signed.inside;
    var piece = _Piece.at(der, at);
    if (piece.tag == 0xa0) {
      at = piece.end;
      piece = _Piece.at(der, at);
    }
    // The serial, how it is signed, who signed it, its days, whose it is.
    for (final tag in const [0x02, 0x30, 0x30, 0x30, 0x30]) {
      if (piece.tag != tag) return null;
      at = piece.end;
      piece = _Piece.at(der, at);
    }
    if (piece.tag != 0x30 || piece.end > signed.end) return null;
    return Uint8List.sublistView(der, at, piece.end);
  } on RangeError {
    return null;
  } on FormatException {
    return null;
  }
}

/// One thing of DER's: a tag, a length, and what is inside.
class _Piece {
  _Piece(this.tag, this.inside, this.end);

  factory _Piece.at(Uint8List der, int at) {
    final tag = der[at];
    var length = der[at + 1];
    var inside = at + 2;
    if (length & 0x80 != 0) {
      final count = length & 0x7f;
      if (count == 0 || count > 3) throw const FormatException('a length that is not DER');
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | der[inside + i];
      }
      inside += count;
    }
    if (inside + length > der.length) throw const FormatException('a length past the end');
    return _Piece(tag, inside, inside + length);
  }

  final int tag;
  final int inside;
  final int end;
}
