// The servers of the home's network, found by Android's own finder. The
// Kotlin side listens for the service `_ecran._tcp` while somebody
// listens here; what it says is read here, each member held, since a
// name and an address are what anybody on the network may say.

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:flutter/services.dart';

import 'channels.dart';

class AndroidFinding implements ServerFinding {
  const AndroidFinding();

  static const EventChannel _found = EventChannel(Channels.finding);

  /// A network that cannot be looked through gives nothing: the page
  /// then has its typed address alone.
  @override
  Stream<List<FoundServer>> servers() =>
      _found.receiveBroadcastStream().map(readFound).handleError((Object _) {}, test: (fault) => fault is PlatformException || fault is MissingPluginException);
}

/// How many servers a list holds at the most, and how long a name is:
/// a name of the network's is 63 bytes.
const int mostFound = 32;
const int longestName = 63;

/// What the finder said, as the page's model takes it: each a name, and
/// an address where what was said is one of a home's network. What is
/// off is left out; a name is said once.
List<FoundServer> readFound(Object? said) {
  if (said is! List) return const [];
  final found = <FoundServer>[];
  final names = <String>{};
  for (final one in said) {
    if (found.length == mostFound) break;
    if (one is! Map) continue;
    final name = one['name'];
    if (name is! String || name.isEmpty || name.length > longestName || name.contains(_notDrawn) || !names.add(name)) continue;
    found.add(FoundServer(name: name, address: _address(one['host'], one['port'])));
  }
  return List.unmodifiable(found);
}

final RegExp _notDrawn = RegExp(r'[\x00-\x1f\x7f]');

/// An address in numbers of the home's network and a port, or nothing.
/// A name is not taken from the network: it would be looked up.
ServerAddress? _address(Object? host, Object? port) {
  if (host is! String || port is! int || port < 1 || port > 65535) return null;
  final written = host.contains(':') ? '[$host]' : host;
  if (!written.startsWith('[') && !_numbers.hasMatch(written)) return null;
  try {
    return ServerAddress.typed('$written:$port');
  } on AddressFault {
    return null;
  }
}

final RegExp _numbers = RegExp(r'^[0-9]{1,3}(\.[0-9]{1,3}){3}$');
