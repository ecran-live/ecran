// A page to browse: the title under the focus shown large, and under it
// the page's rows of posters. It draws what its model says: which rows
// there are, which card has the focus, where each row is drawn from.
// Only what is on the screen is built, so a row of any length costs what
// a screen of it costs.

import 'dart:math' as math;

import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/models/browse.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/widgets.dart';

import '../design/look.dart';
import '../design/pressable.dart';
import '../design/title_picture.dart';

class BrowsePage extends StatelessWidget {
  const BrowsePage({super.key, required this.model, required this.phrases, required this.pictures, required this.hasFocus});

  final BrowseModel model;
  final Phrasebook phrases;
  final TitlePictures pictures;

  /// Whether the focus is on this page, and not in the side bar.
  final bool hasFocus;

  @override
  Widget build(BuildContext context) {
    final problem = model.problem;
    if (problem != null) {
      return _Problem(headline: model.problemHeadline, why: problem, tryAgain: phrases.common.tryAgain, hasFocus: hasFocus);
    }
    final rows = model.visibleRows;
    final focused = model.focused;
    final first = focused == null ? 0 : math.max(0, rows.indexWhere((row) => row.key == focused.row));
    final notice = model.notice;
    return ClipRect(
      child: Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: Look.preview,
          child: _Preview(preview: model.preview, phrases: phrases, pictures: pictures),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: Look.preview,
          bottom: 0,
          child: ClipRect(
            // The row under the focus stands first under the preview.
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: first * Look.row),
              duration: Look.glide,
              builder: (context, at, _) {
                final from = (at / Look.row).floor().clamp(0, rows.length);
                return Stack(children: [
                  for (var place = from; place < math.min(rows.length, from + Look.rowsInView + 1); place++)
                    Positioned(
                      key: ValueKey('row.${rows[place].key}'),
                      left: 0,
                      right: 0,
                      top: place * Look.row - at,
                      height: Look.row,
                      child: _Row(row: rows[place], model: model, pictures: pictures, focused: hasFocus ? focused : null),
                    ),
                ]);
              },
            ),
          ),
        ),
        if (notice != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ColoredBox(
              color: Look.ground,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Look.pageLeft, 8, Look.edge, Look.edgeTop),
                child: Text(notice, key: const ValueKey('browse.notice'), style: Look.facts, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The title under the focus, large: its wide picture at the right,
/// fading into the ground, and what the server says of it at the left.
class _Preview extends StatelessWidget {
  const _Preview({required this.preview, required this.phrases, required this.pictures});

  final Preview? preview;
  final Phrasebook phrases;
  final TitlePictures pictures;

  @override
  Widget build(BuildContext context) {
    final shown = preview;
    if (shown == null) return const SizedBox.expand();
    final title = shown.title;
    final facts = [
      if (title.year != null) '${title.year}',
      if (title.rating != null) phrases.browse.rating(title.rating!),
      if (shown.notHere) phrases.browse.notHereYet,
    ].join(' · ');
    return LayoutBuilder(builder: (context, room) {
      final wide = room.maxWidth * 0.66;
      return Stack(children: [
        if (title.pictures.contains(Picture.wide))
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: wide,
            child: TitlePicture(
              key: const ValueKey('preview.picture'),
              pictures: pictures,
              id: title.id,
              which: Picture.wide,
              width: wide,
              alignment: Alignment.topCenter,
            ),
          ),
        // The picture comes out of the ground: from the left, where the
        // words are, and from below, where the rows begin.
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Look.ground, Look.ground, Color(0x000E0C13)], stops: [0, 0.34, 0.74]),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Look.ground, Color(0x000E0C13)],
                stops: [0, 0.4],
              ),
            ),
          ),
        ),
        Positioned(
          left: Look.pageLeft,
          bottom: 10,
          width: room.maxWidth * 0.56,
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.name ?? '', key: const ValueKey('preview.name'), style: Look.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (facts.isNotEmpty) Text(facts, key: const ValueKey('preview.facts'), style: Look.facts, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (title.words != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(title.words!, key: const ValueKey('preview.words'), style: Look.facts, maxLines: 3, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ),
        ),
      ]);
    });
  }
}

/// A row: its heading, and its posters from the one it is drawn from.
class _Row extends StatelessWidget {
  const _Row({required this.row, required this.model, required this.pictures, required this.focused});

  final BrowseRow row;
  final BrowseModel model;
  final TitlePictures pictures;

  /// The card under the focus, where the focus is on the page.
  final BrowseCard? focused;

  static const double _step = Look.poster + Look.posterGap;

  @override
  Widget build(BuildContext context) {
    final titles = model.titles(row) ?? const <ListedTitle>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: Look.rowHeading,
        child: Padding(
          padding: const EdgeInsets.only(left: Look.pageLeft, right: Look.edge, top: 2),
          child: Text(row.name, key: ValueKey('heading.${row.key}'), style: Look.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      SizedBox(
        height: Look.posterHeight,
        // The card the row is drawn from stands first, at the page's
        // left.
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: model.leads(row) * _step),
          duration: Look.glide,
          builder: (context, at, _) {
            final from = (at / _step).floor().clamp(0, titles.length);
            return Stack(clipBehavior: Clip.none, children: [
              for (var place = from; place < math.min(titles.length, from + Look.postersInView + 1); place++)
                Positioned(
                  key: ValueKey('card.${row.key}.${titles[place].id}'),
                  left: Look.pageLeft + place * _step - at,
                  top: 0,
                  width: Look.poster,
                  height: Look.posterHeight,
                  child: _Card(
                    title: titles[place],
                    pictures: pictures,
                    hasFocus: focused != null && focused!.row == row.key && focused!.title == titles[place].id,
                    isNotHere: model.isNotHere(titles[place], row),
                  ),
                ),
            ]);
          },
        ),
      ),
    ]);
  }
}

/// A poster: the title's picture where the server has one, and its name
/// on a plain ground where it has none, or has not sent it yet.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.pictures, required this.hasFocus, required this.isNotHere});

  final ListedTitle title;
  final TitlePictures pictures;
  final bool hasFocus;

  /// The server says it has nothing of the title to play yet: drawn
  /// dimmed.
  final bool isNotHere;

  @override
  Widget build(BuildContext context) => Semantics(
        label: title.name,
        focused: hasFocus,
        excludeSemantics: true,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: Opacity(
              opacity: isNotHere ? 0.4 : 1,
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(8)),
                child: ColoredBox(
                  color: Look.card,
                  child: Stack(fit: StackFit.expand, children: [
                    Padding(
                      padding: const EdgeInsets.all(7),
                      child: Text(title.name ?? '', style: Look.small, maxLines: 6, overflow: TextOverflow.ellipsis),
                    ),
                    if (title.pictures.contains(Picture.poster))
                      TitlePicture(pictures: pictures, id: title.id, which: Picture.poster, width: Look.poster),
                  ]),
                ),
              ),
            ),
          ),
          // The focus is a line around the card, in the ink.
          if (hasFocus)
            const Positioned(
              left: -4,
              top: -4,
              right: -4,
              bottom: -4,
              child: DecoratedBox(
                key: ValueKey('focus'),
                decoration: BoxDecoration(
                  border: Border.fromBorderSide(BorderSide(color: Look.ink, width: 2.5)),
                  borderRadius: BorderRadius.all(Radius.circular(11)),
                ),
              ),
            ),
        ]),
      );
}

/// A page with nothing at all to show: what is wrong, and one button.
class _Problem extends StatelessWidget {
  const _Problem({required this.headline, required this.why, required this.tryAgain, required this.hasFocus});

  final String headline;
  final String why;
  final String tryAgain;
  final bool hasFocus;

  @override
  Widget build(BuildContext context) => Center(
        child: FractionallySizedBox(
          widthFactor: 0.72,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(headline, key: const ValueKey('problem.headline'), style: Look.address, textAlign: TextAlign.center),
            const SizedBox(height: Look.gap),
            Text(why, key: const ValueKey('problem.why'), style: Look.quiet, textAlign: TextAlign.center),
            const SizedBox(height: Look.gap + 6),
            Framed(
              key: const ValueKey('problem.again'),
              hasFocus: hasFocus,
              child: Text(tryAgain, style: Look.words.copyWith(color: hasFocus ? Look.onFocus : Look.ink, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      );
}
