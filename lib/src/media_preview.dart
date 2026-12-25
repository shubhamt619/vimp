import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'native/native_api.g.dart';

/// A still picture of a video or photo.
class MediaPreview extends StatefulWidget {
  const MediaPreview({
    required this.item,
    required this.media,
    required this.maxSize,
    this.fit = BoxFit.contain,
    this.explainFailure = false,
    super.key,
  });

  final MediaItem item;
  final MediaHostApi media;
  final int maxSize;
  final BoxFit fit;
  final bool explainFailure;

  @override
  State<MediaPreview> createState() => _MediaPreviewState();
}

class _MediaPreviewState extends State<MediaPreview> {
  late final Future<Uint8List?> _picture = widget.media.loadPreview(
    widget.item.uri,
    widget.item.kind,
    widget.maxSize,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _picture,
      builder: (context, snapshot) {
        final picture = snapshot.data;
        if (picture != null) {
          return Image.memory(picture, fit: widget.fit, gaplessPlayback: true);
        }
        final failed = snapshot.connectionState == ConnectionState.done;
        return NoPicture(explain: failed && widget.explainFailure);
      },
    );
  }
}

/// Fills the space of a picture that is loading or can't be read.
class NoPicture extends StatelessWidget {
  const NoPicture({required this.explain, super.key});

  /// Whether to say that the file can't be read.
  final bool explain;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Look.well,
      child: explain
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Look.edge),
                child: Text(
                  AppLocalizations.of(context).noPreview,
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : null,
    );
  }
}
