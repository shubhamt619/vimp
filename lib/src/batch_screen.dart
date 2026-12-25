import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native_api.g.dart';

/// The videos and photos the user is working on.
class BatchScreen extends StatefulWidget {
  const BatchScreen({
    required this.batch,
    required this.media,
    required this.onClose,
    this.notice,
    super.key,
  });

  final MediaBatch batch;
  final MediaHostApi media;
  final VoidCallback onClose;
  final String? notice;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  int _selected = 0;

  String _title(AppLocalizations strings) {
    final items = widget.batch.items;
    final videos = items.where((item) => item.kind == MediaKind.video).length;
    if (videos == items.length) return strings.yourVideos(videos);
    if (videos == 0) return strings.yourPhotos(items.length);
    return strings.yourItems(items.length);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final items = widget.batch.items;
    final item = items[_selected];
    return Scaffold(
      body: ScreenBody(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, Look.edge, 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: widget.onClose,
                  tooltip: strings.close,
                  icon: const Icon(Icons.close, size: 28),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(_title(strings), style: text.titleLarge),
                  ),
                ),
              ],
            ),
          ),
          if (widget.notice case final notice?)
            Padding(
              padding: const EdgeInsets.fromLTRB(Look.edge, 0, Look.edge, 14),
              child: Semantics(
                liveRegion: true,
                child: Text(notice, style: text.bodyMedium),
              ),
            ),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 200),
              padding: const EdgeInsets.symmetric(horizontal: Look.edge),
              child: MediaPreview(
                key: ValueKey(item.uri),
                item: item,
                media: widget.media,
                maxSize: 1080,
                explainFailure: true,
              ),
            ),
          ),
          if (items.length > 1)
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(Look.edge, 16, Look.edge, 0),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => _Thumbnail(
                  label: strings.itemLabel(items[index].kind.name, index + 1),
                  selected: index == _selected,
                  onTap: () => setState(() => _selected = index),
                  child: MediaPreview(
                    key: ValueKey(items[index].uri),
                    item: items[index],
                    media: widget.media,
                    maxSize: 240,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(Look.edge),
            child: Text(
              strings.logoComingSoon,
              style: text.bodyMedium?.copyWith(color: Look.quiet),
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 72,
          foregroundDecoration: BoxDecoration(
            border: Border.all(
              color: selected ? Look.ink : Look.line,
              width: selected ? 3 : 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
