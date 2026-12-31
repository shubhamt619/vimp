import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native_api.g.dart';

/// A preview with the logo on it. Dotted boxes show where else it can go.
class LogoPlacer extends StatefulWidget {
  const LogoPlacer({
    required this.item,
    required this.media,
    required this.brand,
    required this.onPlace,
    required this.onUnreadable,
    super.key,
  });

  final MediaItem item;
  final MediaHostApi media;
  final Brand brand;

  /// Null while the logo can't be moved.
  final ValueChanged<LogoPlacement>? onPlace;
  final VoidCallback onUnreadable;

  @override
  State<LogoPlacer> createState() => _LogoPlacerState();
}

class _LogoPlacerState extends State<LogoPlacer> {
  LogoPreview? _preview;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    LogoPreview? preview;
    try {
      preview = await widget.media.loadLogoPreview(widget.item, 1080);
    } on PlatformException {
      // Shown in the same way as a file that can't be read.
    }
    if (!mounted) return;
    setState(() {
      _preview = preview;
      _failed = preview == null;
    });
    if (preview == null) widget.onUnreadable();
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    if (preview == null) return NoPicture(explain: _failed);
    return Center(
      child: AspectRatio(
        aspectRatio: preview.width / preview.height,
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              Positioned.fill(
                child: Image.memory(preview.picture, fit: BoxFit.fill),
              ),
              if (_showsLogo) ..._places(preview, box.biggest),
            ],
          ),
        ),
      ),
    );
  }

  /// Photos always get the logo.
  bool get _showsLogo =>
      widget.brand.choices.logo || widget.item.kind == MediaKind.photo;

  /// The logo in its place, and dotted boxes in the others, all at the chosen
  /// size. Large boxes overlap, so the user taps the part of the picture that a
  /// box belongs to.
  Iterable<Widget> _places(LogoPreview preview, Size picture) sync* {
    final choices = widget.brand.choices;
    final scale = picture.width / preview.width;
    final spots = [
      for (final spot in preview.spots)
        if (spot.size == choices.size) spot,
    ];
    final place = widget.onPlace;
    final logo = spots
        .where((spot) => spot.placement == choices.placement)
        .map((spot) => _area(spot, scale))
        .firstOrNull;
    for (final spot in spots) {
      final chosen = spot.placement == choices.placement;
      if (chosen || place == null) continue;
      final box = _area(spot, scale);
      yield Positioned.fromRect(
        rect: box,
        child: CustomPaint(painter: _DottedBox(logo?.shift(-box.topLeft))),
      );
    }
    for (final spot in spots) {
      final chosen = spot.placement == choices.placement;
      if (chosen) yield _logo(spot, _area(spot, scale));
      if (!chosen && place == null) continue;
      void move() => place?.call(spot.placement);
      yield Positioned.fromRect(
        rect: _tapArea(spot.placement, picture),
        child: Semantics(
          label: AppLocalizations.of(context).logoPlace(spot.placement.name),
          button: !chosen,
          selected: chosen,
          onTap: chosen ? null : move,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: chosen ? null : move,
          ),
        ),
      );
    }
  }

  Rect _area(PreviewSpot spot, double scale) => Rect.fromLTWH(
    spot.left * scale,
    spot.top * scale,
    spot.width * scale,
    spot.height * scale,
  );

  Widget _logo(PreviewSpot spot, Rect area) {
    final brand = widget.brand;
    final logo = switch (spot.logo) {
      LogoSlot.main => brand.logo,
      LogoSlot.lightVideos => brand.lightVideoLogo ?? brand.logo,
    };
    if (logo == null) return const SizedBox.shrink();
    return Positioned.fromRect(
      rect: area,
      child: Image.memory(
        logo,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        // The same as LogoLayout.OPACITY in the Kotlin code.
        opacity: const AlwaysStoppedAnimation(0.85),
      ),
    );
  }

  /// The top half is split in two and the bottom half in three.
  static Rect _tapArea(LogoPlacement placement, Size picture) {
    final Size(:width, :height) = picture;
    final (left, right) = switch (placement) {
      LogoPlacement.topLeft => (0.0, 1 / 2),
      LogoPlacement.topRight => (1 / 2, 1.0),
      LogoPlacement.bottomLeft => (0.0, 1 / 3),
      LogoPlacement.bottomCentre => (1 / 3, 2 / 3),
      LogoPlacement.bottomRight => (2 / 3, 1.0),
    };
    final top = switch (placement) {
      LogoPlacement.topLeft || LogoPlacement.topRight => 0.0,
      _ => height / 2,
    };
    return Rect.fromLTRB(width * left, top, width * right, top + height / 2);
  }
}

/// White dashes on a dark line, so the box shows on any picture.
class _DottedBox extends CustomPainter {
  const _DottedBox(this.logo);

  /// Kept clear, so that the lines don't run through the logo.
  final Rect? logo;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
      );
    final dashes = Path();
    for (final PathMetric line in outline.computeMetrics()) {
      final step = line.length / (line.length / 8).round();
      for (var at = 0.0; at < line.length; at += step) {
        dashes.addPath(line.extractPath(at, at + step / 2), Offset.zero);
      }
    }
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    if (logo case final logo?) {
      canvas.clipRect(logo, clipOp: ClipOp.difference);
    }
    canvas
      ..drawPath(outline, stroke(Look.ink))
      ..drawPath(dashes, stroke(Look.paper));
  }

  @override
  bool shouldRepaint(_DottedBox oldDelegate) => logo != oldDelegate.logo;
}
