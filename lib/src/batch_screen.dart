import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native.dart';
import 'native/native_api.g.dart';

/// The videos and photos the user is working on, until they are saved.
class BatchScreen extends StatefulWidget {
  const BatchScreen({
    required this.batch,
    required this.native,
    required this.hasLogo,
    required this.onAddLogo,
    required this.onSaving,
    required this.onClose,
    this.notice,
    super.key,
  });

  final MediaBatch batch;
  final Native native;
  final bool hasLogo;
  final VoidCallback onAddLogo;

  /// Told when saving starts and stops.
  final ValueChanged<bool> onSaving;
  final VoidCallback onClose;
  final String? notice;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  int _selected = 0;

  /// The number of the video being saved, or null when nothing is.
  int? _current;
  final _progress = _Progress();

  /// The new videos in the gallery. The screen changes once there are some.
  List<MediaItem> _saved = const [];
  late String? _notice = widget.notice;

  late final List<MediaItem> _videos = [
    for (final item in widget.batch.items)
      if (item.kind == MediaKind.video) item,
  ];

  @override
  void dispose() {
    if (_current != null) {
      ExportFlutterApi.setUp(null);
      widget.native.export.cancelExport();
    }
    _progress.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_current != null) return;
    final strings = AppLocalizations.of(context);
    final saved = <MediaItem>[];
    String? problem;
    ExportFlutterApi.setUp(_progress);
    widget.onSaving(true);
    for (final (index, video) in _videos.indexed) {
      _progress.value = 0;
      setState(() {
        _current = index;
        _notice = null;
      });
      final result = await _export(video);
      // Leaving the screen stops the save.
      if (!mounted) return;
      if (result case ExportResult(outcome: ExportOutcome.saved, :final uri?)) {
        saved.add(MediaItem(uri: uri, kind: MediaKind.video));
        continue;
      }
      problem = switch (result.outcome) {
        ExportOutcome.cancelled => null,
        ExportOutcome.noStoragePermission => strings.noStoragePermission,
        ExportOutcome.noSpace => strings.noSpace,
        ExportOutcome.unsupportedVideo => strings.unsupportedVideo,
        ExportOutcome.saved || ExportOutcome.failed => strings.saveFailed,
      };
      // The next video would fail for the same reason.
      if (result.outcome
          case ExportOutcome.cancelled ||
              ExportOutcome.noStoragePermission ||
              ExportOutcome.noSpace) {
        break;
      }
    }
    widget.onSaving(false);
    final missing = _videos.length - saved.length;
    setState(() {
      _current = null;
      _saved = saved;
      if (saved.isNotEmpty) _selected = 0;
      _notice = saved.isNotEmpty && missing > 0
          ? [?problem, strings.someNotSaved(missing)].last
          : problem;
    });
  }

  Future<ExportResult> _export(MediaItem video) async {
    try {
      return await widget.native.export.exportVideo(
        video.uri,
        LogoPlacement.bottomRight,
      );
    } on PlatformException {
      return ExportResult(outcome: ExportOutcome.failed);
    }
  }

  void _share() =>
      widget.native.export.shareVideos([for (final item in _saved) item.uri]);

  String _title(AppLocalizations strings) {
    if (_saved.isNotEmpty) return strings.saved(_saved.length);
    final items = widget.batch.items;
    if (_videos.length == items.length) return strings.yourVideos(items.length);
    if (_videos.isEmpty) return strings.yourPhotos(items.length);
    return strings.yourItems(items.length);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final items = _saved.isEmpty ? widget.batch.items : _saved;
    final item = items[_selected];
    return Scaffold(
      body: ScreenBody(
        children: [
          ScreenTitle(title: _title(strings), onClose: widget.onClose),
          if (_notice case final notice?)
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
              // Positioned, so that a tall picture can't push the buttons away.
              child: Stack(
                children: [
                  Positioned.fill(
                    child: MediaPreview(
                      key: ValueKey(item.uri),
                      item: item,
                      media: widget.native.media,
                      maxSize: 1080,
                      explainFailure: true,
                    ),
                  ),
                ],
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
                    media: widget.native.media,
                    maxSize: 240,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(Look.edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _controls(strings, text),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _controls(AppLocalizations strings, TextTheme text) {
    final quiet = text.bodyMedium?.copyWith(color: Look.quiet);
    if (_saved.isNotEmpty) {
      return [
        FilledButton(onPressed: _share, child: Text(strings.shareNow)),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: widget.onClose, child: Text(strings.done)),
      ];
    }
    if (_current case final current?) {
      return [
        ValueListenableBuilder(
          valueListenable: _progress,
          builder: (context, percent, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.saving(_videos.length, current + 1, percent),
                style: text.bodyLarge,
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: percent / 100,
                minHeight: 8,
                color: Look.ink,
                backgroundColor: Look.line,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: widget.native.export.cancelExport,
          child: Text(strings.cancel),
        ),
      ];
    }
    if (_videos.isEmpty) return [Text(strings.photosNotYet, style: quiet)];
    if (!widget.hasLogo) {
      return [
        FilledButton(onPressed: widget.onAddLogo, child: Text(strings.addLogo)),
      ];
    }
    return [
      Text(
        _videos.length < widget.batch.items.length
            ? strings.onlyVideosSaved
            : strings.logoGoesBottomRight,
        style: quiet,
      ),
      const SizedBox(height: 14),
      FilledButton(onPressed: _save, child: Text(strings.save)),
    ];
  }
}

/// How much of the current video is done, from 0 to 100.
class _Progress extends ValueNotifier<int> implements ExportFlutterApi {
  _Progress() : super(0);

  @override
  void onProgress(int percent) => value = percent;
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
