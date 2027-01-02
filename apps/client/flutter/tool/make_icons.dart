// Writes the pictures Android is handed of the app: the banner a
// television's home screen lists it by, and its icon. Each is a drawing
// in Android's own words for one (a vector), so nothing is rendered and
// no package draws: a file is text, the same on every machine.
//
//     (cd apps/client/flutter && dart tool/make_icons.dart)
//
// Everything it draws is read from `packages/brand`: the colours, the
// mark's numbers and the lockup's proportions from `brand.json`, the
// word from `wordmark.json`, which holds its outlines. The word is never
// set in a font. Change the face there, then run this; a test holds the
// kept files equal to what this writes.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// A number as a drawing writes it: three decimals at most, no trailing
/// zeros. How much a drawing is scaled by is written finer (`places`),
/// since it is multiplied by a whole drawing's width.
String n(num value, {int places = 3}) {
  final fixed = value.toStringAsFixed(places).replaceFirst(RegExp(r'\.?0+$'), '');
  return fixed == '-0' ? '0' : fixed;
}

String _scale(num value) => n(value, places: 6);

/// The brand, as the repository keeps it.
class Brand {
  Brand(Directory folder)
      : _brand = jsonDecode(File('${folder.path}/brand.json').readAsStringSync()) as Map<String, dynamic>,
        _word = jsonDecode(File('${folder.path}/wordmark.json').readAsStringSync()) as Map<String, dynamic>;

  final Map<String, dynamic> _brand;
  final Map<String, dynamic> _word;

  String colour(String name) => (_brand['colours'] as Map<String, dynamic>)[name] as String;
  num fold(String name) => (_brand['fold'] as Map<String, dynamic>)[name] as num;
  num lockup(String name) => (_brand['lockup'] as Map<String, dynamic>)[name] as num;
  num ink(String name) => (_word['ink'] as Map<String, dynamic>)[name] as num;

  /// The word's outlines, in the font's units, y growing downward.
  String get word => _word['path'] as String;

  List<num> _corner(int which) => (((_brand['fold'] as Map<String, dynamic>)['corners'] as List)[which] as List).cast<num>();

  /// The fold's two halves as closed paths in the tile's own units, the
  /// rounding worked into them: the triangle grown by the rounding, each
  /// edge moved out by it and each corner an arc about the corner
  /// itself. As `packages/brand/src/fold.ts` draws them, which a test
  /// holds.
  ({String upper, String lower}) get halves {
    final r = fold('rounding'), foldY = fold('foldY');
    final top = _corner(0), tip = _corner(1), bottom = _corner(2);
    if (top[0] != bottom[0] || tip[1] != foldY || top[1] + bottom[1] != 2 * foldY) {
      throw StateError('the triangle is not the same above the fold as below it');
    }
    final length = sqrt(pow(tip[0] - top[0], 2) + pow(tip[1] - top[1], 2));
    final outX = r * (tip[1] - top[1]) / length, outY = r * (tip[0] - top[0]) / length;
    final left = top[0] - r, right = tip[0] + r;
    final arc = 'A${n(r)} ${n(r)} 0 0 1';
    return (
      upper: 'M${n(left)} ${n(foldY)}'
          'L${n(left)} ${n(top[1])}'
          '$arc ${n(top[0] + outX)} ${n(top[1] - outY)}'
          'L${n(tip[0] + outX)} ${n(tip[1] - outY)}'
          '$arc ${n(right)} ${n(foldY)}'
          'Z',
      lower: 'M${n(left)} ${n(foldY)}'
          'L${n(right)} ${n(foldY)}'
          '$arc ${n(tip[0] + outX)} ${n(tip[1] + outY)}'
          'L${n(bottom[0] + outX)} ${n(bottom[1] + outY)}'
          '$arc ${n(left)} ${n(bottom[1])}'
          'Z',
    );
  }
}

const String _written = '<!-- Written by tool/make_icons.dart from packages/brand: never by hand. -->';
const String _android = 'xmlns:android="http://schemas.android.com/apk/res/android"';
const String _aapt = 'xmlns:aapt="http://schemas.android.com/aapt"';

/// A path filled with the tile's ground: violet at its top left to
/// indigo at its bottom right, over a square `side` wide.
List<String> _ground(Brand brand, String path, num side, String indent) => [
      '$indent<path android:pathData="$path">',
      '$indent    <aapt:attr name="android:fillColor">',
      '$indent        <gradient android:type="linear" android:startX="0" android:startY="0" android:endX="${n(side)}" android:endY="${n(side)}"'
          ' android:startColor="${brand.colour('violet')}" android:endColor="${brand.colour('indigo')}"/>',
      '$indent    </aapt:attr>',
      '$indent</path>',
    ];

/// The fold, white above its line and fainter below it.
List<String> _fold(Brand brand, String indent) => [
      '$indent<path android:pathData="${brand.halves.upper}" android:fillColor="${brand.colour('white')}"/>',
      '$indent<path android:pathData="${brand.halves.lower}" android:fillColor="${brand.colour('white')}" android:fillAlpha="${n(brand.fold('lowerOpacity'))}"/>',
    ];

/// The banner's size, in Android's own units: what a television's home
/// screen asks for.
const int bannerWidth = 320, bannerHeight = 180;

/// How much of the banner's width the tile and the word take together.
const double _bannerFill = 0.8;

/// The banner: the brand's lockup on its dark ground, the tile and,
/// right of it, the word, its middle on the line of the fold; the two
/// centred as one.
String banner(Brand brand) {
  final side = brand.fold('side'), corner = brand.fold('tileCorner');
  final inkWidth = brand.ink('right') - brand.ink('left'), inkHeight = brand.ink('bottom') - brand.ink('top');
  // The lockup, in the tile's units.
  final wordScale = brand.lockup('wordHeight') / inkHeight;
  final wordLeft = side + brand.lockup('gap');
  final wordTop = brand.fold('foldY') - brand.lockup('wordHeight') / 2;
  final width = wordLeft + inkWidth * wordScale;
  // And where it stands in the banner.
  final scale = bannerWidth * _bannerFill / width;
  final left = (bannerWidth - width * scale) / 2, top = (bannerHeight - side * scale) / 2;
  final far = side - corner;
  final tile = 'M${n(corner)} 0H${n(far)}A${n(corner)} ${n(corner)} 0 0 1 ${n(side)} ${n(corner)}'
      'V${n(far)}A${n(corner)} ${n(corner)} 0 0 1 ${n(far)} ${n(side)}'
      'H${n(corner)}A${n(corner)} ${n(corner)} 0 0 1 0 ${n(far)}'
      'V${n(corner)}A${n(corner)} ${n(corner)} 0 0 1 ${n(corner)} 0Z';
  return [
    '<?xml version="1.0" encoding="utf-8"?>',
    _written,
    '<vector $_android $_aapt',
    '    android:width="${bannerWidth}dp" android:height="${bannerHeight}dp" android:viewportWidth="$bannerWidth" android:viewportHeight="$bannerHeight">',
    '    <path android:pathData="M0 0H${bannerWidth}V${bannerHeight}H0Z" android:fillColor="${brand.colour('ink')}"/>',
    '    <group android:translateX="${n(left)}" android:translateY="${n(top)}" android:scaleX="${_scale(scale)}" android:scaleY="${_scale(scale)}">',
    ..._ground(brand, tile, side, '        '),
    ..._fold(brand, '        '),
    '        <group android:translateX="${n(wordLeft - brand.ink('left') * wordScale)}" android:translateY="${n(wordTop - brand.ink('top') * wordScale)}"'
        ' android:scaleX="${_scale(wordScale)}" android:scaleY="${_scale(wordScale)}">',
    '            <path android:pathData="${brand.word}" android:fillColor="${brand.colour('white')}"/>',
    '        </group>',
    '    </group>',
    '</vector>',
    '',
  ].join('\n');
}

/// An icon's two layers are each this wide, in Android's own units, and
/// the system shows the middle of them, so wide, under a shape of its
/// own choosing.
const int iconLayer = 108, iconShown = 72;

/// The icon's ground: the tile's, over the whole layer, square
/// cornered, since the system cuts the icon's shape itself.
String iconGround(Brand brand) => [
      '<?xml version="1.0" encoding="utf-8"?>',
      _written,
      '<vector $_android $_aapt',
      '    android:width="${iconLayer}dp" android:height="${iconLayer}dp" android:viewportWidth="$iconLayer" android:viewportHeight="$iconLayer">',
      ..._ground(brand, 'M0 0H${iconLayer}V${iconLayer}H0Z', iconLayer, '    '),
      '</vector>',
      '',
    ].join('\n');

/// The icon's front: the fold, where it stands in the tile, the tile
/// being the part of the layer that is shown.
String iconFold(Brand brand) {
  final scale = iconShown / brand.fold('side'), edge = (iconLayer - iconShown) / 2;
  return [
    '<?xml version="1.0" encoding="utf-8"?>',
    _written,
    '<vector $_android',
    '    android:width="${iconLayer}dp" android:height="${iconLayer}dp" android:viewportWidth="$iconLayer" android:viewportHeight="$iconLayer">',
    '    <group android:translateX="${n(edge)}" android:translateY="${n(edge)}" android:scaleX="${_scale(scale)}" android:scaleY="${_scale(scale)}">',
    ..._fold(brand, '        '),
    '    </group>',
    '</vector>',
    '',
  ].join('\n');
}

/// The icon, as Android puts its two layers together.
String icon() => [
      '<?xml version="1.0" encoding="utf-8"?>',
      _written,
      '<adaptive-icon $_android>',
      '    <background android:drawable="@drawable/ic_launcher_background"/>',
      '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>',
      '</adaptive-icon>',
      '',
    ].join('\n');

/// Every picture, by where its file is under `android/app/src/main/res`.
Map<String, String> pictures(Brand brand) => {
      'drawable/banner.xml': banner(brand),
      'drawable/ic_launcher_background.xml': iconGround(brand),
      'drawable/ic_launcher_foreground.xml': iconFold(brand),
      'mipmap-anydpi-v26/ic_launcher.xml': icon(),
    };

void main() {
  // The app's folder, from where this file is in it.
  final app = File.fromUri(Platform.script).parent.parent;
  final brand = Brand(Directory('${app.path}/../../../packages/brand'));
  for (final MapEntry(key: name, value: text) in pictures(brand).entries) {
    final file = File('${app.path}/android/app/src/main/res/$name');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(text);
    stdout.writeln('wrote android/app/src/main/res/$name');
  }
}
