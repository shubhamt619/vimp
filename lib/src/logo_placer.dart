import 'dart:math';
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
              for (final spot in _showsLogo ? preview.spots : <PreviewSpot>[])
                if (spot.placement == widget.brand.choices.placement)
                  _logo(spot, _area(spot, box.maxWidth / preview.width))
                else if (widget.onPlace case final place?)
                  _box(
                    spot,
                    _area(spot, box.maxWidth / preview.width),
                    box.biggest,
                    place,
                  ),
            ],
          ),
        ),
      ),
    );
  }

  /// Photos always get the logo.
  bool get _showsLogo =>
      widget.brand.choices.logo || widget.item.kind == MediaKind.photo;

  Rect _area(PreviewSpot spot, double scale) => Rect.fromLTWH(
    spot.left * scale,
    spot.top * scale,
    spot.width * scale,
    spot.height * scale,
  );

  String _label(PreviewSpot spot) =>
      AppLocalizations.of(context).logoPlace(spot.placement.name);

  Widget _logo(PreviewSpot spot, Rect area) {
    final brand = widget.brand;
    final logo = switch (spot.logo) {
      LogoSlot.main => brand.logo,
      LogoSlot.lightVideos => brand.lightVideoLogo ?? brand.logo,
    };
    if (logo == null) return const SizedBox.shrink();
    return Positioned.fromRect(
      rect: area,
      child: Semantics(
        label: _label(spot),
        selected: true,
        child: Image.memory(
          logo,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          // The same as LogoLayout.OPACITY in the Kotlin code.
          opacity: const AlwaysStoppedAnimation(0.85),
        ),
      ),
    );
  }

  Widget _box(
    PreviewSpot spot,
    Rect area,
    Size picture,
    ValueChanged<LogoPlacement> place,
  ) {
    final target = _tapArea(area, picture);
    void move() => place(spot.placement);
    return Positioned.fromRect(
      rect: target,
      child: Semantics(
        label: _label(spot),
        button: true,
        selected: false,
        onTap: move,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: move,
          child: CustomPaint(painter: _DottedBox(area.shift(-target.topLeft))),
        ),
      ),
    );
  }

  /// At least 48 wide and tall where there is room, and never over another box.
  static Rect _tapArea(Rect area, Size picture) {
    final width = max(area.width, min(48.0, picture.width / 3));
    final height = max(area.height, min(48.0, picture.height / 2));
    return Rect.fromLTWH(
      (area.center.dx - width / 2).clamp(0.0, picture.width - width),
      (area.center.dy - height / 2).clamp(0.0, picture.height - height),
      width,
      height,
    );
  }
}

/// White dashes on a dark line, so the box shows on any picture.
class _DottedBox extends CustomPainter {
  const _DottedBox(this.box);

  final Rect box;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(4)));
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
    canvas
      ..drawPath(outline, stroke(Look.ink))
      ..drawPath(dashes, stroke(Look.paper));
  }

  @override
  bool shouldRepaint(_DottedBox oldDelegate) => box != oldDelegate.box;
}
