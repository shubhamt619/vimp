import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'choices.dart';
import 'logo_placer.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native.dart';
import 'native/native_api.g.dart';
import 'save_status.dart';
import 'video_player.dart';

/// The videos and photos the user is working on, from choosing to sharing.
class BatchScreen extends StatefulWidget {
  const BatchScreen({
    required this.batch,
    required this.native,
    required this.brand,
    required this.onChoose,
    required this.onEditBrand,
    required this.onClose,
    this.save,
    this.notice,
    super.key,
  });

  final MediaBatch batch;
  final Native native;
  final Brand brand;
  final ValueChanged<Choices> onChoose;
  final VoidCallback onEditBrand;

  final VoidCallback onClose;

  /// The save that is running or finished, if any.
  final SaveStatus? save;
  final String? notice;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  int _selected = 0;

  /// True from the tap on save until the save is running.
  bool _starting = false;

  /// Why the save couldn't start.
  String? _problem;

  /// Files without a preview, so there is no logo to move on them.
  final _unreadable = <String>{};

  List<MediaItem> get _items => widget.batch.items;
  bool get _saving => widget.save?.running ?? false;

  /// What came of the save, once there is something to share.
  List<SaveResult> get _results => switch (widget.save) {
    final save? when !save.running && !save.savedNothing => save.tried,
    _ => const [],
  };

  @override
  void didUpdateWidget(BatchScreen old) {
    super.didUpdateWidget(old);
    if (widget.save == old.save) return;
    // A photo can be finished before any progress arrives.
    _starting = false;
    if (_results.isNotEmpty) _selected = 0;
  }

  Future<void> _save() async {
    if (_starting || _saving) return;
    final strings = AppLocalizations.of(context);
    setState(() {
      _starting = true;
      _problem = null;
    });
    String? problem;
    try {
      final check = await widget.native.export.checkSave(_items);
      if (!mounted) return;
      if (check.problem case final outcome?) {
        problem = _reason(strings, outcome, _items.first.kind);
      } else if (await _accepts(check.longestMs)) {
        await widget.native.export.startSave(_items, widget.brand.choices);
        // The buttons change when the first status arrives.
        return;
      }
    } on PlatformException {
      problem = strings.saveFailed(_items.first.kind.name);
    }
    if (!mounted) return;
    setState(() {
      _starting = false;
      _problem = problem;
    });
  }

  /// Asks before starting on something that takes long.
  Future<bool> _accepts(int longestMs) async {
    final minutes = longestMs ~/ Duration.millisecondsPerMinute;
    if (longestMs <= 10 * Duration.millisecondsPerMinute) return true;
    final strings = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.longTitle(minutes)),
        content: Text(strings.longHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.saveAnyway),
          ),
        ],
      ),
    );
    return (yes ?? false) && mounted;
  }

  String? _reason(
    AppLocalizations strings,
    ExportOutcome outcome,
    MediaKind kind,
  ) => switch (outcome) {
    ExportOutcome.saved || ExportOutcome.cancelled => null,
    ExportOutcome.noStoragePermission => strings.noStoragePermission,
    ExportOutcome.noSpace => strings.noSpace,
    ExportOutcome.missing => strings.missing(kind.name),
    ExportOutcome.unsupported => strings.unsupported(kind.name),
    ExportOutcome.failed => strings.saveFailed(kind.name),
  };

  /// What the user should know now, above the picture.
  String? _message(AppLocalizations strings) {
    if (_problem != null) return _problem;
    final save = widget.save;
    if (save == null || save.running) return widget.notice;
    final results = _results;
    if (results.isEmpty) {
      if (save.tried.isEmpty) return widget.notice;
      final last = save.tried.last;
      return _reason(strings, last.outcome, last.item.kind);
    }
    final shown = results[_selected];
    if (_reason(strings, shown.outcome, shown.item.kind) case final reason?) {
      return reason;
    }
    if (results.last.outcome == ExportOutcome.noSpace) return strings.noSpace;
    final failed = results.length - save.saved.length;
    if (failed > 0) return strings.someNotSaved(failed);
    final unfinished = save.items.length - results.length;
    return unfinished > 0 ? strings.stoppedEarly(unfinished) : widget.notice;
  }

  void _share() => widget.native.export.shareSaved(widget.save!.saved);

  String _title(AppLocalizations strings) {
    if (_results.isNotEmpty) return strings.saved(widget.save!.saved.length);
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
    final results = _results;
    final items = results.isEmpty
        ? _items
        : [for (final result in results) result.item];
    final item = items[_selected];
    return Scaffold(
      body: ScreenBody(
        children: [
          ScreenTitle(
            title: _title(strings),
            // Closing could look like a way to stop, and the save has Cancel.
            onClose: _saving ? null : widget.onClose,
          ),
          if (_message(strings) case final notice?)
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
                    child: results.isEmpty
                        ? LogoPlacer(
                            key: ValueKey(item.uri),
                            item: item,
                            media: widget.native.media,
                            brand: widget.brand,
                            onPlace: !_saving && !_starting
                                ? (place) => widget.onChoose(
                                    widget.brand.choices.copyWith(
                                      placement: place,
                                    ),
                                  )
                                : null,
                            onUnreadable: () =>
                                setState(() => _unreadable.add(item.uri)),
                          )
                        : item.kind == MediaKind.video &&
                              results[_selected].outcome == ExportOutcome.saved
                        ? VideoPlayer(
                            key: ValueKey(item.uri),
                            item: item,
                            media: widget.native.media,
                            api: widget.native.player,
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
                  label: strings.itemLabel(
                    items[index].kind.name,
                    results.isEmpty ? index + 1 : results[index].number,
                  ),
                  failed:
                      results.isNotEmpty &&
                      results[index].outcome != ExportOutcome.saved,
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
    if (_results.isNotEmpty) {
      return [
        FilledButton(onPressed: _share, child: Text(strings.shareNow)),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: widget.onClose, child: Text(strings.done)),
      ];
    }
    if (widget.save case final save? when save.running) {
      final number = min(save.results.length + 1, save.items.length);
      return [
        Text(
          strings.saving(save.items.length, number, save.percent),
          style: text.bodyLarge,
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: save.percent / 100,
          minHeight: 8,
          color: Look.ink,
          backgroundColor: Look.line,
        ),
        const SizedBox(height: 10),
        Text(strings.mayLeave, style: quiet),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: widget.native.export.cancelSave,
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
    final canSave = hasPhoto || brand.choices.changesVideos;
    final hint = !canSave
        ? strings.everythingOff
        : (brand.choices.logo || photo) && !_unreadable.contains(item.uri)
        ? strings.moveLogo
        : null;
    final choices = brand.choices;
    void choose(Choices choices) {
      if (!_starting) widget.onChoose(choices);
    }

    return [
      if (hint != null) ...[
        Text(hint, style: quiet),
        const SizedBox(height: 10),
      ],
      Row(
        children: [
          Expanded(
            child: Text(
              hasVideo ? strings.mainLogo : strings.logoSize,
              style: text.bodyLarge,
            ),
          ),
          // Photos always get the logo.
          if (hasVideo)
            Semantics(
              label: strings.logoOnVideos,
              child: Switch(
                value: choices.logo,
                activeThumbColor: Look.signal,
                activeTrackColor: Look.ink,
                onChanged: (on) => choose(choices.copyWith(logo: on)),
              ),
            ),
        ],
      ),
      if (choices.logo || photo) ...[
        const SizedBox(height: 6),
        ChoiceRow(
          options: {
            for (final (size, times) in const [
              (LogoSize.x1, '1'),
              (LogoSize.x2, '2'),
              (LogoSize.x2Half, '2.5'),
              (LogoSize.x4, '4'),
            ])
              size: strings.times(times),
          },
          selected: choices.size,
          onSelect: (size) => choose(choices.copyWith(size: size)),
        ),
      ],
      const SizedBox(height: 16),
      FilledButton(
        onPressed: canSave && !_starting ? _save : null,
        child: Text(strings.save),
      ),
    ];
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.label,
    required this.selected,
    required this.failed,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;

  /// Puts a cross on it.
  final bool failed;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: failed ? AppLocalizations.of(context).itemNotSaved(label) : label,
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
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              if (failed)
                const Align(
                  alignment: Alignment.bottomRight,
                  child: ColoredBox(
                    color: Look.ink,
                    child: Padding(
                      padding: EdgeInsets.all(3),
                      child: Icon(Icons.close, size: 20, color: Look.paper),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
