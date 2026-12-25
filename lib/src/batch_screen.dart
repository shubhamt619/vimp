import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'brand_switches.dart';
import 'logo_placer.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native.dart';
import 'native/native_api.g.dart';

/// The videos and photos the user is working on, until they are saved.
class BatchScreen extends StatefulWidget {
  const BatchScreen({
    required this.batch,
    required this.native,
    required this.brand,
    required this.onChoose,
    required this.onEditBrand,
    required this.onSaving,
    required this.onClose,
    this.notice,
    super.key,
  });

  final MediaBatch batch;
  final Native native;
  final Brand brand;
  final ValueChanged<Choices> onChoose;
  final VoidCallback onEditBrand;

  /// Told when saving starts and stops.
  final ValueChanged<bool> onSaving;
  final VoidCallback onClose;
  final String? notice;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  int _selected = 0;

  /// The number of the video or photo being saved, or null when nothing is.
  int? _current;
  final _progress = _Progress();

  /// The new files in the gallery. The screen changes once there are some.
  List<MediaItem> _saved = const [];
  late String? _notice = widget.notice;

  /// Files without a preview, so there is no logo to move on them.
  final _unreadable = <String>{};

  List<MediaItem> get _items => widget.batch.items;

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
    for (final (index, item) in _items.indexed) {
      _progress.value = 0;
      setState(() {
        _current = index;
        _notice = null;
      });
      final result = await _export(item);
      // Leaving the screen stops the save.
      if (!mounted) return;
      if (result case ExportResult(outcome: ExportOutcome.saved, :final uri?)) {
        saved.add(MediaItem(uri: uri, kind: item.kind));
        continue;
      }
      problem = switch (result.outcome) {
        ExportOutcome.cancelled => null,
        ExportOutcome.noStoragePermission => strings.noStoragePermission,
        ExportOutcome.noSpace => strings.noSpace,
        ExportOutcome.unsupported => strings.unsupported(item.kind.name),
        ExportOutcome.saved ||
        ExportOutcome.failed => strings.saveFailed(item.kind.name),
      };
      // The next one would fail for the same reason.
      if (result.outcome
          case ExportOutcome.cancelled ||
              ExportOutcome.noStoragePermission ||
              ExportOutcome.noSpace) {
        break;
      }
    }
    widget.onSaving(false);
    final missing = _items.length - saved.length;
    setState(() {
      _current = null;
      _saved = saved;
      if (saved.isNotEmpty) _selected = 0;
      _notice = saved.isNotEmpty && missing > 0
          ? [?problem, strings.someNotSaved(missing)].last
          : problem;
    });
  }

  Future<ExportResult> _export(MediaItem item) async {
    try {
      return await widget.native.export.export(item, widget.brand.choices);
    } on PlatformException {
      return ExportResult(outcome: ExportOutcome.failed);
    }
  }

  void _share() => widget.native.export.shareSaved(_saved);

  String _title(AppLocalizations strings) {
    if (_saved.isNotEmpty) return strings.saved(_saved.length);
    final kinds = {for (final item in _items) item.kind};
    if (kinds.length > 1) return strings.yourItems(_items.length);
    return switch (kinds.single) {
      MediaKind.video => strings.yourVideos(_items.length),
      MediaKind.photo => strings.yourPhotos(_items.length),
    };
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final items = _saved.isEmpty ? _items : _saved;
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
                    child: _saved.isEmpty
                        ? LogoPlacer(
                            key: ValueKey(item.uri),
                            item: item,
                            media: widget.native.media,
                            brand: widget.brand,
                            onPlace: _current == null
                                ? (place) => widget.onChoose(
                                    widget.brand.choices.copyWith(
                                      placement: place,
                                    ),
                                  )
                                : null,
                            onUnreadable: () =>
                                setState(() => _unreadable.add(item.uri)),
                          )
                        : MediaPreview(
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
                strings.saving(_items.length, current + 1, percent),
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
    if (widget.brand.logo == null) {
      return [
        FilledButton(
          onPressed: widget.onEditBrand,
          child: Text(strings.addLogo),
        ),
      ];
    }
    final brand = widget.brand;
    final item = _items[_selected];
    final photo = item.kind == MediaKind.photo;
    final hasVideo = _items.any((item) => item.kind == MediaKind.video);
    final hasPhoto = _items.any((item) => item.kind == MediaKind.photo);
    // Photos always get the logo, so there is something to do for them.
    final canSave = hasPhoto || brand.changesVideos;
    final hint = !canSave
        ? strings.everythingOff
        : (brand.choices.logo || photo) && !_unreadable.contains(item.uri)
        ? strings.moveLogo
        : null;
    return [
      if (hint != null) ...[
        Text(hint, style: quiet),
        const SizedBox(height: 14),
      ],
      if (hasVideo) ...[
        if (_items.length == 1) ...[
          OrderStrip(brand: brand, item: item, media: widget.native.media),
          const SizedBox(height: 10),
        ],
        BrandSwitches(
          brand: brand,
          onChoose: widget.onChoose,
          onSetUp: widget.onEditBrand,
        ),
        const SizedBox(height: 14),
      ],
      FilledButton(
        onPressed: canSave ? _save : null,
        child: Text(strings.save),
      ),
    ];
  }
}

/// How much of the current one is done, from 0 to 100.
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
