// The pictures of the server's catalogue, as this device keeps them: a
// week in a folder of the app's caches, asked of the server otherwise.

import 'dart:io';
import 'dart:typed_data';

import 'package:ecran_kit/domain/language.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/storage/pictures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../models/fakes.dart';

void main() {
  late Directory folder;
  late FakeLibrary library;
  // A file is written at the machine's own moment: the test's clock
  // begins there, and is moved on by the test.
  var now = DateTime.now();
  final poster = Uint8List.fromList([0xff, 0xd8, 0xff, 1, 2, 3]);

  setUp(() {
    folder = Directory.systemTemp.createTempSync('ecran-pictures-');
    library = FakeLibrary()..pictures['tt0063350 poster'] = poster;
    now = DateTime.now();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  ServerPictures made() => ServerPictures(Directory('${folder.path}/pictures'), now: () => now)..use(library);

  test('a picture is asked of the server once, and comes from this device for a week', () async {
    final pictures = made();
    expect(await pictures.picture('tt0063350', Picture.poster), poster);
    now = now.add(const Duration(days: 6, hours: 23, minutes: 50));
    expect(await pictures.picture('tt0063350', Picture.poster), poster);
    expect(library.asked, ['picture tt0063350 poster']);

    // Another app's start finds it kept.
    expect(await made().picture('tt0063350', Picture.poster), poster);
    expect(library.asked, hasLength(1));
  });

  test('after a week it is asked for again, and the newer one is kept', () async {
    final pictures = made();
    await pictures.picture('tt0063350', Picture.poster);
    now = now.add(const Duration(days: 7, minutes: 10));
    final newer = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]);
    library.pictures['tt0063350 poster'] = newer;
    expect(await pictures.picture('tt0063350', Picture.poster), newer);
    expect(library.asked, hasLength(2));
  });

  test('a server that cannot be asked now: the older copy, and nothing where there is none', () async {
    final pictures = made();
    await pictures.picture('tt0063350', Picture.poster);
    now = now.add(const Duration(days: 30));
    library.pictures.clear();
    expect(await pictures.picture('tt0063350', Picture.poster), poster);
    expect(await pictures.picture('tt0063350', Picture.wide), isNull);
    expect(await pictures.picture('tt0000001', Picture.poster), isNull);
  });

  test('two that ask for the same picture at once are one ask of the server', () async {
    final pictures = made();
    final both = await Future.wait([pictures.picture('tt0063350', Picture.poster), pictures.picture('tt0063350', Picture.poster)]);
    expect(both, [poster, poster]);
    expect(library.asked, hasLength(1));
  });

  test('a picture in another language is another picture', () async {
    final pictures = made();
    await pictures.picture('tt0063350', Picture.poster);
    pictures.use(library, language: AppLanguage.romanian);
    await pictures.picture('tt0063350', Picture.poster);
    expect(library.asked, hasLength(2));
  });

  test('a file\'s name says nothing of which title it is', () async {
    await made().picture('tt0063350', Picture.poster);
    final names = Directory('${folder.path}/pictures').listSync().map((f) => f.uri.pathSegments.last).toList();
    expect(names, hasLength(1));
    expect(names.single, matches(RegExp(r'^[0-9a-f]{64}$')));
  });

  test('with no server nothing is asked; and another server\'s pictures are thrown away', () async {
    final pictures = made();
    await pictures.picture('tt0063350', Picture.poster);
    await pictures.forget();
    expect(Directory('${folder.path}/pictures').listSync(), isEmpty);
    pictures.use(null);
    expect(await pictures.picture('tt0063350', Picture.poster), isNull);
    expect(library.asked, hasLength(1));
    // Forgetting where nothing was ever kept is nothing.
    await ServerPictures(Directory('${folder.path}/never')).forget();
  });
}
