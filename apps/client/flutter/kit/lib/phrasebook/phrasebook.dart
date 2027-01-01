// Everything the app says, in one language: the phrasebook.
//
// **One page per screen** (`pages/`): a class that lists what that screen
// says, a getter for a fixed sentence and a function for one that holds
// a name or a number. **One file per page and language** (`english/`,
// `romanian/`): a language that lacks a sentence does not compile.
//
// Who says what, and when, is not here: a page's model decides that and
// takes the words from the page it is given. Two things are never from
// here: what the catalogue says (a title's name, its story), and the
// log, which is English for whoever reads it.
//
// A new language is a case of `AppLanguage`, a folder of pages, and a
// line in `Phrasebook.of`. **A page that names the device the app runs
// on is told which** (`Device`): "this TV".

import '../domain/language.dart';
import 'device.dart';
import 'english/browse.dart';
import 'english/common.dart';
import 'english/device.dart';
import 'english/failures.dart';
import 'english/sections.dart';
import 'english/setup.dart';
import 'pages/browse.dart';
import 'pages/common.dart';
import 'pages/failures.dart';
import 'pages/sections.dart';
import 'pages/setup.dart';
import 'romanian/browse.dart';
import 'romanian/common.dart';
import 'romanian/device.dart';
import 'romanian/failures.dart';
import 'romanian/sections.dart';
import 'romanian/setup.dart';

export '../domain/language.dart';
export 'device.dart';
export 'pages/browse.dart';
export 'pages/common.dart';
export 'pages/failures.dart';
export 'pages/sections.dart';
export 'pages/setup.dart';

class Phrasebook {
  const Phrasebook._({
    required this.language,
    required this.back,
    required this.common,
    required this.sections,
    required this.browse,
    required this.setup,
    required this.failures,
  });

  /// The phrasebook of a language, as the app on `device` says it.
  factory Phrasebook.of(AppLanguage language, {Device device = Device.tv}) => switch (language) {
        AppLanguage.english => Phrasebook._(
            language: language,
            back: EnglishDevice(device).back,
            common: const EnglishCommon(),
            sections: const EnglishSections(),
            browse: const EnglishBrowse(),
            setup: EnglishSetup(EnglishDevice(device)),
            failures: EnglishFailures(EnglishDevice(device)),
          ),
        AppLanguage.romanian => Phrasebook._(
            language: language,
            back: RomanianDevice(device).back,
            common: const RomanianCommon(),
            sections: const RomanianSections(),
            browse: const RomanianBrowse(),
            setup: RomanianSetup(RomanianDevice(device)),
            failures: RomanianFailures(RomanianDevice(device)),
          ),
      };

  final AppLanguage language;

  /// What goes back on this device, as its own button is called: the
  /// remote's "Back".
  final String back;

  final CommonPhrases common;
  final SectionPhrases sections;
  final BrowsePhrases browse;
  final SetupPhrases setup;
  final FailurePhrases failures;
}

/// Where a page's model gets the phrasebook from, each time it says
/// something: the language may change while the model lives.
typedef Phrases = Phrasebook Function();
