// What a paired device asks of an Ecran server to show its library, in
// the app's own words: every failure of the way there is one of the
// domain's, which a page has a sentence for.

import 'dart:typed_data';

import '../domain/failure.dart';
import '../domain/language.dart';
import '../domain/ports.dart';
import '../domain/server.dart';
import '../domain/titles.dart';
import 'exchange.dart';
import 'ways.dart';
import 'wire.dart';

class EcranLibrary implements Library {
  EcranLibrary(this._ways, {required this.language});

  final PairedWays _ways;

  /// The language a title's words and pictures are asked in.
  final AppLanguage language;

  @override
  Future<ServerRows> rows() => _asked(_ways.rows, Patience.rows);

  @override
  Future<List<NamedShelf>> shelves(ShelfPage page) => _asked(() => _ways.shelves(page), Patience.catalogue);

  @override
  Future<Shelf> shelf(String id) => _asked(() async {
        final shelf = await _ways.shelf(id, language: language.code);
        // An answer about another shelf than the one asked for is none.
        if (shelf.id != id) throw const NotTheContract('another shelf than the one asked for');
        return shelf;
      }, Patience.catalogue);

  @override
  Future<TitleDetail> title(String id, TitleKind kind) => _asked(() async {
        try {
          final detail = await _ways.title(id, kind, language: language.code);
          if (detail.title.id != id) throw const NotTheContract('another title than the one asked for');
          return detail;
        } on Refusal catch (refusal) {
          if (refusal.status == 404 && refusal.word == ServerWord.notFound) throw const Failure(FailureKind.unknownTitle);
          rethrow;
        }
      }, Patience.catalogue);

  @override
  Future<Uint8List?> picture(String id, Picture which) async {
    try {
      return (await _asked(() => _ways.picture(id, which, language: language.code), Patience.catalogue)).bytes;
    } on Failure {
      return null;
    } on NoCatalogue {
      return null;
    }
  }

  @override
  void close() => _ways.close();

  /// Every way an ask fails, as the domain says it. Nothing of what
  /// failed is carried on but a status, the seconds waited and the name
  /// of a host whose certificate is not in order.
  static Future<T> _asked<T>(Future<T> Function() ask, Duration patience) async {
    try {
      return await ask();
    } on Failure {
      rethrow;
    } on NoCatalogue {
      rethrow;
    } on TimedOut {
      throw Failure(FailureKind.timedOut, number: patience.inSeconds);
    } on AnotherKey {
      throw const Failure(FailureKind.anotherServer);
    } on NotSecure catch (fault) {
      throw Failure(FailureKind.notSecure, host: fault.host);
    } on TooLarge {
      throw const Failure(FailureKind.unreadable);
    } on AskFault {
      throw const Failure(FailureKind.unreachable);
    } on NotTheContract {
      throw const Failure(FailureKind.unreadable);
    } on Refusal catch (refusal) {
      throw switch (refusal.word) {
        ServerWord.notPaired when refusal.status == 401 => const Failure(FailureKind.notPaired),
        ServerWord.guestOver => const Failure(FailureKind.guestOver),
        ServerWord.busy => const Failure(FailureKind.askedTooMuch),
        _ => Failure(FailureKind.status, number: refusal.status),
      };
    }
  }
}
