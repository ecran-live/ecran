// Where a server answers, as somebody types it or as it is found on the
// home's network; and where a pairing's code is typed, by that address.

/// Why what was typed is not taken.
sealed class AddressFault implements Exception {
  const AddressFault();
}

final class NotAnAddress extends AddressFault {
  const NotAnAddress();
}

/// The address is not one of a home's network, and only those are asked
/// over plain HTTP: the app sends nothing in the clear anywhere else.
final class NeedsHttps extends AddressFault {
  const NeedsHttps(this.host);
  final String host;
}

/// The machine's own addresses, as its system says them. Nobody on a
/// network is asked.
abstract interface class OwnAddresses {
  /// Whether an address in numbers is one this machine has now.
  bool holds(String numbers);
}

/// A scheme, a host and a port, and nothing after them.
class ServerAddress {
  const ServerAddress._(this.text, this.shown);

  /// As somebody types it: `http://` is filled in where no scheme is
  /// given, and the usual port where a plain address names none. What
  /// comes after the host and the port is let go.
  factory ServerAddress.typed(String typed) {
    final trimmed = typed.trim();
    if (trimmed.isEmpty || trimmed.length > 300) throw const NotAnAddress();
    final Uri parts;
    try {
      parts = Uri.parse(trimmed.contains('://') ? trimmed : 'http://$trimmed');
    } on FormatException {
      throw const NotAnAddress();
    }
    final scheme = parts.scheme.toLowerCase();
    // Dart gives an IPv6 host without its brackets.
    final bare = parts.host.toLowerCase();
    final host = bare.contains(':') ? '[$bare]' : bare;
    if ((scheme != 'http' && scheme != 'https') || !_isAHost(host) || parts.userInfo.isNotEmpty) throw const NotAnAddress();
    if (parts.hasPort && (parts.port < 1 || parts.port > 65535)) throw const NotAnAddress();
    if (scheme != 'https' && !isAtHome(host)) throw NeedsHttps(host);
    final usual = scheme == 'http' ? usualPort : 443;
    final port = parts.hasPort ? parts.port : usual;
    return ServerAddress._(
      scheme == 'https' && port == usual ? 'https://$host' : '$scheme://$host:$port',
      port == usual ? host : '$host:$port',
    );
  }

  /// The port of a server that says no other.
  static const int usualPort = 32726;

  /// `http://192.0.2.10:32726`, with no slash at its end.
  final String text;

  /// What the screens show: the host, and the port where it is not the
  /// usual one of its scheme.
  final String shown;

  /// Whether this is an address of the home's, where nobody vouches for a
  /// server: a device that was paired holds it to its key there. Anywhere
  /// else the address is a name with a certificate, which the system
  /// looks at.
  bool get isPlain => text.startsWith('http://');

  /// The same host and port, encrypted.
  ServerAddress get encrypted => isPlain ? ServerAddress._('https://${text.substring('http://'.length)}', shown) : this;

  int get _port => Uri.parse(text).hasPort ? Uri.parse(text).port : (isPlain ? usualPort : 443);

  /// The same server as a browser on its own machine is given it:
  /// `http://localhost:32726`. Null at a name with a certificate, which
  /// is opened as it is from everywhere.
  ServerAddress? get onItsOwnMachine =>
      isPlain ? ServerAddress._('http://localhost:$_port', _port == usualPort ? 'localhost' : 'localhost:$_port') : null;

  /// Whether an address of the home's is this very machine's: the
  /// loopback, or an address in numbers that the machine has. A name is
  /// not looked up, and is nobody's.
  bool isOf(OwnAddresses thisMachine) {
    if (!isPlain) return false;
    final host = Uri.parse(text).host.toLowerCase();
    if (host == 'localhost' || host == '::1') return true;
    final numbers = _numbers(host);
    if (numbers != null && numbers[0] == 127) return true;
    return thisMachine.holds(host);
  }

  /// The address of a path of the contract's: `/v1/server`.
  Uri url(String path) => Uri.parse('$text$path');

  @override
  bool operator ==(Object other) => other is ServerAddress && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => shown;

  static final RegExp _name = RegExp(r'^[a-z0-9.-]+$');
  static final RegExp _six = RegExp(r'^\[[0-9a-f:.]+\]$');

  static bool _isAHost(String host) {
    if (host.startsWith('[')) return _six.hasMatch(host);
    return host.isNotEmpty && !host.startsWith('.') && !host.startsWith('-') && _name.hasMatch(host);
  }

  static List<int>? _numbers(String host) {
    final parts = host.split('.');
    if (parts.length != 4) return null;
    final numbers = [for (final part in parts) int.tryParse(part)];
    if (numbers.any((n) => n == null || n < 0 || n > 255) || parts.any((p) => p.isEmpty || p.length > 3)) return null;
    return numbers.cast<int>();
  }

  /// Whether a host is asked over plain HTTP: the private addresses, this
  /// machine, a name with no dot in it, and a name of `.local`. A VPN's
  /// addresses, a public one and a name of the internet's are not.
  static bool isAtHome(String host) {
    if (host.startsWith('[')) {
      final address = host.substring(1, host.length - 1);
      return address == '::1' || const ['fc', 'fd', 'fe8', 'fe9', 'fea', 'feb'].any(address.startsWith);
    }
    final numbers = _numbers(host);
    if (numbers != null) {
      return switch ((numbers[0], numbers[1])) {
        (10, _) || (127, _) || (192, 168) || (169, 254) => true,
        (172, final second) => second >= 16 && second <= 31,
        _ => false,
      };
    }
    final parts = host.split('.');
    if (parts.length == 4 && parts.every((p) => int.tryParse(p) != null)) return false;
    return (parts.length == 1 && int.tryParse(host) == null) || host.endsWith('.local');
  }
}

/// Where a pairing's code is typed, as the page that shows the code says
/// it: at the server's own pages, which a browser is shown only where
/// nothing crosses a network unencrypted.
///
/// **At a name with a certificate** the server's page opens in any
/// browser: the page names the address. **At an address of the home's** a
/// browser on another machine than the server's own is shown no page: the
/// page with the code names the two ways that open them (an Ecran that is
/// paired already, and a browser on the server's own machine), and
/// nothing on it leads a browser anywhere else.
class CodePlace {
  CodePlace(ServerAddress server, {OwnAddresses? own})
      : opens = server.isPlain ? null : server.text,
        onItsMachine = server.onItsOwnMachine?.text,
        opensHere = server.isPlain
            ? (own != null && server.isOf(own) ? server.onItsOwnMachine?.url(_page) : null)
            : server.url(_page),
        picture = server.isPlain ? null : server.url(_page);

  static const String _page = '/devices/pair';

  /// At a name with a certificate: the address a browser opens, in words.
  final String? opens;

  /// At an address of the home's: what a browser on the server's own
  /// machine opens, in words (`http://localhost:32726`).
  final String? onItsMachine;

  /// The page where the code is typed, for a browser on this device; null
  /// where a browser here would be shown no page.
  final Uri? opensHere;

  /// The same page for a phone's camera: at a name alone.
  final Uri? picture;
}
