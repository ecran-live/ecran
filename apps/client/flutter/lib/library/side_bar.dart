// The side bar: the app's sections at the screen's left edge, always
// there. Closed it is their icons; open, their names beside them, with
// the focus on one. It draws what the library's model says, and decides
// nothing.

import 'package:ecran_kit/models/library.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/widgets.dart';

import '../design/icons.dart';
import '../design/look.dart';

class SideBar extends StatelessWidget {
  const SideBar({super.key, required this.model, required this.phrases});

  final LibraryModel model;
  final Phrasebook phrases;

  @override
  Widget build(BuildContext context) {
    final open = model.sideBarIsOpen;
    return AnimatedContainer(
      duration: Look.glide,
      width: open ? Look.railOpen : Look.rail,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: open ? Look.bar : Look.ground,
        border: Border(right: BorderSide(color: open ? Look.line : Look.ground)),
      ),
      // Laid out as wide as it is when open, whatever of it shows: the
      // names do not move while it opens.
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: Look.railOpen,
        maxWidth: Look.railOpen,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [for (final entry in model.entries) _Entry(entry: entry, model: model, phrases: phrases)],
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.entry, required this.model, required this.phrases});

  final AppSection entry;
  final LibraryModel model;
  final Phrasebook phrases;

  @override
  Widget build(BuildContext context) {
    final sections = phrases.sections;
    final name = entry.called(sections);
    final open = model.sideBarIsOpen;
    final hasFocus = open && model.entry == entry;
    final isThisPage = model.section == entry;
    final Color color;
    if (hasFocus) {
      color = Look.onFocus;
    } else if (isThisPage) {
      color = open ? Look.ink : Look.violet;
    } else {
      color = Look.soft;
    }
    return Semantics(
      label: [
        sections.sideBar(name),
        if (isThisPage) sections.thisPage,
        if (!entry.isBuilt) sections.notBuiltYet,
      ].join(', '),
      focused: hasFocus,
      excludeSemantics: true,
      child: Opacity(
        // What is not made yet stands in its place, dimmed.
        opacity: entry.isBuilt ? 1 : 0.35,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 3, 12, 3),
          child: DecoratedBox(
            key: hasFocus ? const ValueKey('sidebar.focus') : null,
            decoration: BoxDecoration(
              color: hasFocus ? Look.ink : null,
              borderRadius: const BorderRadius.all(Radius.circular(9)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(children: [
                SectionIcon(entry, color: color),
                // A name begins past the closed bar's edge: closed, the bar
                // is the icons alone.
                const SizedBox(width: Look.rail - 42 + 6),
                Expanded(
                  child: Text(
                    name,
                    key: ValueKey('sidebar.${entry.name}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Look.words.copyWith(color: color, fontWeight: hasFocus || isThisPage ? FontWeight.w600 : FontWeight.w400),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
