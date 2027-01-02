// A picture of a title's, drawn from its bytes. It is asked of what the
// page was handed, which asks the server with the device's credential:
// **no address of a picture's is handed to anything that draws.**

import 'dart:typed_data';

import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:flutter/widgets.dart';

class TitlePicture extends StatefulWidget {
  const TitlePicture({
    super.key,
    required this.pictures,
    required this.id,
    required this.which,
    required this.width,
    this.alignment = Alignment.center,
  });

  final TitlePictures pictures;

  /// The title's id, and which of its pictures.
  final String id;
  final Picture which;

  /// How wide it is drawn: it is read no larger than the screen shows it.
  final double width;
  final Alignment alignment;

  @override
  State<TitlePicture> createState() => _TitlePictureState();
}

class _TitlePictureState extends State<TitlePicture> {
  Uint8List? _bytes;

  /// Which picture was asked for last: an answer about another one is
  /// drawn nowhere.
  Object? _asked;

  void _ask() {
    final asked = _asked = Object();
    _bytes = null;
    widget.pictures.picture(widget.id, widget.which).then((bytes) {
      if (!mounted || !identical(_asked, asked) || bytes == null) return;
      setState(() => _bytes = bytes);
    }, onError: (Object _) {});
  }

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(TitlePicture old) {
    super.didUpdateWidget(old);
    // Another title's picture never stands in a title's place.
    if (old.id != widget.id || old.which != widget.which || !identical(old.pictures, widget.pictures)) _ask();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) return const SizedBox.shrink();
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      alignment: widget.alignment,
      cacheWidth: (widget.width * MediaQuery.devicePixelRatioOf(context)).round(),
      gaplessPlayback: true,
      excludeFromSemantics: true,
      // Bytes that are no picture draw nothing: what is under them stays.
      errorBuilder: (context, error, stack) => const SizedBox.shrink(),
    );
  }
}
