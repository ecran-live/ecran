// Android's own side, held from Dart with no build: what the manifest
// asks for and lets out, the pictures against the brand, and the words
// the Kotlin and the Dart must say alike.

import 'dart:io';

import 'package:ecran/design/look.dart';
import 'package:ecran/system/channels.dart';
import 'package:ecran/system/finding.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/make_icons.dart';

const String android = 'android/app/src/main';
const String kotlin = '$android/kotlin/live/ecran/app';

String read(String path) => File(path).readAsStringSync();

void main() {
  final brand = Brand(Directory('../../../packages/brand'));

  group('the pictures', () {
    test('every kept picture is what the tool writes from the brand', () {
      final written = pictures(brand);
      expect(written.keys, hasLength(4));
      for (final MapEntry(key: name, value: text) in written.entries) {
        expect(read('$android/res/$name'), text, reason: '$name: run `dart tool/make_icons.dart`');
      }
    });

    test('the fold is drawn as the brand draws it', () {
      final tile = read('../../../packages/brand/svg/tile.svg');
      expect(tile, contains('d="${brand.halves.upper}"'));
      expect(tile, contains('d="${brand.halves.lower}"'));
    });

    test('the banner is as large as a television asks, and says the app\'s name in the brand\'s own outlines', () {
      final banner = read('$android/res/drawable/banner.xml');
      expect(banner, contains('android:width="320dp" android:height="180dp"'));
      expect(banner, contains('android:pathData="${brand.word}"'));
      expect(banner, isNot(contains('<text')));
    });

    test('nothing of the lockup stands outside the banner', () {
      final group = RegExp(r'<group android:translateX="([0-9.]+)" android:translateY="([0-9.]+)" android:scaleX="([0-9.]+)"').firstMatch(banner(brand))!;
      final left = double.parse(group[1]!), top = double.parse(group[2]!), scale = double.parse(group[3]!);
      final inkWidth = brand.ink('right') - brand.ink('left'), inkHeight = brand.ink('bottom') - brand.ink('top');
      final width = brand.fold('side') + brand.lockup('gap') + inkWidth * brand.lockup('wordHeight') / inkHeight;
      expect(left, greaterThan(16));
      expect(top, greaterThan(16));
      expect(left + width * scale, lessThan(bannerWidth - 16));
      expect(top + brand.fold('side') * scale, lessThan(bannerHeight - 16));
    });

    test('a number is written with three decimals at the most and no trailing zeros', () {
      expect([n(7), n(0.58), n(91.4951), n(100.0), n(-0.0001), n(213)], ['7', '0.58', '91.495', '100', '0', '213']);
    });
  });

  group('the manifest', () {
    final manifest = read('$android/AndroidManifest.xml');

    test('the app asks for the network and for nothing else', () {
      final asked = RegExp(r'<uses-permission[^>]*android:name="([^"]+)"').allMatches(manifest).map((m) => m[1]).toList();
      expect(asked, ['android.permission.INTERNET']);
      expect(manifest, isNot(contains('<queries')));
      expect(Directory('android/app/src').listSync().map((e) => e.path.split('/').last), ['main'], reason: 'one manifest, so one list of what is asked for');
    });

    test('nothing the app keeps is backed up or handed to another device', () {
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:dataExtractionRules="@xml/nothing_leaves"'));
      final rules = read('$android/res/xml/nothing_leaves.xml');
      for (final way in ['cloud-backup', 'device-transfer']) {
        final part = RegExp('<$way>(.*?)</$way>', dotAll: true).firstMatch(rules)![1]!;
        expect(part, isNot(contains('<include')), reason: way);
        for (final place in ['root', 'file', 'database', 'sharedpref', 'external']) {
          expect(part, contains('<exclude domain="$place" path="."/>'), reason: '$way: $place');
        }
      }
    });

    test('a television\'s home screen lists it, by its banner, and no touch screen is needed', () {
      expect(manifest, contains('<category android:name="android.intent.category.LEANBACK_LAUNCHER"/>'));
      expect(manifest, contains('android:banner="@drawable/banner"'));
      expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
      expect(manifest, contains('<uses-feature android:name="android.hardware.touchscreen" android:required="false"/>'));
      expect(manifest, contains('<uses-feature android:name="android.software.leanback" android:required="false"/>'));
    });
  });

  group('the build', () {
    final build = read('android/app/build.gradle.kts');

    test('it is Ecran, from Android 10, and targets the Android whose home\'s network needs no grant', () {
      expect(build, contains('applicationId = "live.ecran.app"'));
      expect(build, contains('namespace = "live.ecran.app"'));
      expect(build, contains('minSdk = 29'));
      expect(build, contains('targetSdk = 36'));
    });

    test('no library of others\' is built into the app', () {
      expect(build, isNot(contains('dependencies {')));
      expect(build, isNot(contains('implementation(')));
    });
  });

  group('the Kotlin and the Dart say alike', () {
    test('the doors\' names', () {
      final doors = read('$kotlin/Channels.kt');
      expect(doors, contains('const val FINDING = "${Channels.finding}"'));
      expect(doors, contains('const val KEEPING = "${Channels.keeping}"'));
      expect(doors, contains('const val DEVICE = "${Channels.device}"'));
      // And nowhere else in the Kotlin is a door named.
      for (final file in Directory(kotlin).listSync().whereType<File>().where((f) => !f.path.endsWith('Channels.kt'))) {
        expect(file.readAsStringSync(), isNot(contains('"live.ecran.app/')), reason: file.path);
      }
    });

    test('how many servers a list holds', () {
      expect(read('$kotlin/Finding.kt'), contains('const val MOST = $mostFound\n'));
    });

    test('the window\'s ground is the pages\' own', () {
      final ground = Look.ground.toARGB32().toRadixString(16).substring(2).toUpperCase();
      expect(read('$android/res/values/styles.xml'), contains('<color name="ground">#$ground</color>'));
    });
  });
}
