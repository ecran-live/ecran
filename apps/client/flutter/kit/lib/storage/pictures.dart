// The pictures of the server's catalogue, as an app's picture view asks
// for them: from this device's own keeping where a picture was fetched
// within a week, and from the server otherwise, with the device's
// credential, over the connection held to the server's key.
//
// What is kept is a file a picture in the app's caches, named by a hash
// of which picture it is: the system may take the folder away, and
// nothing but a fetch is lost. **A picture is never an address a
// system's picture view is handed.**

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../domain/language.dart';
import '../domain/ports.dart';
import '../domain/titles.dart';

class ServerPictures {
  /// `directory`: where the pictures are kept on this device.
  ServerPictures(this.directory, {this.freshFor = const Duration(days: 7), DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final Directory directory;
  final Duration freshFor;
  final DateTime Function() _now;
  Library? _library;
  AppLanguage _language = AppLanguage.english;
  final Map<String, Future<Uint8List?>> _asking = {};

  /// The server the pictures are asked of, from now on, and the language
  /// they are asked in; null: none is.
  void use(Library? library, {AppLanguage language = AppLanguage.english}) {
    _library = library;
    _language = language;
  }

  /// A picture's bytes; null where there is none, or the server cannot
  /// be asked now and nothing was kept. Two that ask for the same at once
  /// are one ask of the server.
  Future<Uint8List?> picture(String id, Picture which) {
    final library = _library;
    if (library == null) return Future.value();
    final name = _name(id, which, _language);
    // (What ends the ask gives nothing back: a future given back there
    // would be waited for, and it is this very one.)
    return _asking[name] ??= _picture(library, id, which, File('${directory.path}/$name')).whenComplete(() {
      _asking.remove(name);
    });
  }

  Future<Uint8List?> _picture(Library library, String id, Picture which, File file) async {
    final kept = await _kept(file);
    if (kept != null && _now().difference(kept.$2) < freshFor) return kept.$1;
    final fetched = await library.picture(id, which);
    // The server cannot be asked now: an older copy is better than an
    // empty frame.
    if (fetched == null) return kept?.$1;
    try {
      await directory.create(recursive: true);
      final coming = File('${file.path}.coming');
      await coming.writeAsBytes(fetched, flush: true);
      await coming.rename(file.path);
    } on FileSystemException {
      // Not kept: it is fetched again when it is next asked for.
    }
    return fetched;
  }

  static Future<(Uint8List, DateTime)?> _kept(File file) async {
    try {
      return (await file.readAsBytes(), await file.lastModified());
    } on FileSystemException {
      return null;
    }
  }

  /// Everything kept here is thrown away: when the app is connected to
  /// another server, whose pictures are another's.
  Future<void> forget() async {
    try {
      await for (final file in directory.list()) {
        if (file is File) await file.delete();
      }
    } on FileSystemException {
      // Nothing was kept.
    }
  }

  static String _name(String id, Picture which, AppLanguage language) =>
      sha256.convert(utf8.encode('${language.code}/$id/${which.name}')).toString();
}
