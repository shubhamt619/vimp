import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native_api.g.dart';

/// Where the user chooses which 2 to 4 seconds of a video to use as a scene.
class SceneScreen extends StatefulWidget {
  const SceneScreen({
    required this.slot,
    required this.source,
    required this.api,
    required this.onSaved,
    required this.onClose,
    super.key,
  });

  final SceneSlot slot;
  final SceneSource source;
  final SceneHostApi api;
  final ValueChanged<Brand> onSaved;
  final VoidCallback onClose;

  @override
  State<SceneScreen> createState() => _SceneScreenState();
}

class _SceneScreenState extends State<SceneScreen> {
  /// How wide one second is on the strip.
  static const _second = 56.0;

  final _scroll = ScrollController();
  int? _texture;
  bool _saving = false;
  String? _problem;

  /// The lengths this video is long enough for, in seconds. A video that says
  /// it lasts 2 seconds is often a few milliseconds shorter.
  late final List<int> _lengths = [
    for (final seconds in [2, 3, 4])
      if (seconds == 2 || seconds * 1000 <= widget.source.durationMs + 50)
        seconds,
  ];
  late int _length = min(3, _lengths.last);
  int _startMs = 0;

  int get _lastStartMs => max(0, widget.source.durationMs - _length * 1000);

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final texture = await widget.api.openPlayer(widget.source.uri);
      if (!mounted) return;
      setState(() => _texture = texture);
      await _play();
    } on PlatformException {
      // The user can still choose from the pictures on the strip.
    }
  }

  @override
  void dispose() {
    widget.api.closePlayer().ignore();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    try {
      await widget.api.playPart(_startMs, _length * 1000);
    } on PlatformException {
      // As above.
    }
  }

  /// Called when the strip stops moving.
  bool _stripStopped(ScrollEndNotification _) {
    final start = (_scroll.offset / _second * 1000).round();
    final startMs = start.clamp(0, _lastStartMs);
    if (startMs != _startMs) {
      setState(() => _startMs = startMs);
      _play();
    }
    return false;
  }

  void _setLength(int seconds) {
    setState(() {
      _length = seconds;
      _startMs = min(_startMs, _lastStartMs);
    });
    _scroll.jumpTo(_startMs / 1000 * _second);
    _play();
  }

  void _moveBy(int seconds) {
    final startMs = (_startMs + seconds * 1000).clamp(0, _lastStartMs);
    setState(() => _startMs = startMs);
    _scroll.jumpTo(startMs / 1000 * _second);
    _play();
  }

  Future<void> _save() async {
    final strings = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      final brand = await widget.api.saveScene(
        widget.slot,
        widget.source.uri,
        _startMs,
        _length * 1000,
      );
      // Even if the user has left this screen, the scene is stored.
      widget.onSaved(brand);
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = strings.sceneFailed;
      });
      await _play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final quiet = text.bodyMedium?.copyWith(color: Look.quiet);
    final source = widget.source;
    final texture = _texture;
    return Scaffold(
      body: ScreenBody(
        children: [
          ScreenTitle(
            title: strings.chooseScene(widget.slot.name),
            onClose: widget.onClose,
          ),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 160),
              padding: const EdgeInsets.symmetric(horizontal: Look.edge),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: source.width / source.height,
                        child: texture == null
                            ? const NoPicture(explain: false)
                            : Texture(textureId: texture),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _strip(strings),
          Padding(
            padding: const EdgeInsets.all(Look.edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_problem case final problem?)
                  Semantics(
                    liveRegion: true,
                    child: Text(problem, style: text.bodyMedium),
                  )
                else
                  Text(strings.dragScene, style: quiet),
                const SizedBox(height: 14),
                Row(
                  spacing: 8,
                  children: [
                    for (final seconds in _lengths)
                      Expanded(
                        child: _Length(
                          label: strings.seconds(seconds),
                          selected: seconds == _length,
                          onTap: _saving ? null : () => _setLength(seconds),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(
                    _saving ? strings.savingScene : strings.useScene(_length),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One picture for each second. It slides under a frame that stays put.
  Widget _strip(AppLocalizations strings) {
    final seconds = widget.source.durationMs / 1000;
    final startSecond = _startMs ~/ 1000;
    return Semantics(
      slider: true,
      label: strings.sceneStart,
      value: strings.seconds(startSecond),
      increasedValue: strings.seconds(
        min(startSecond + 1, _lastStartMs ~/ 1000),
      ),
      decreasedValue: strings.seconds(max(startSecond - 1, 0)),
      onIncrease: _saving ? null : () => _moveBy(1),
      onDecrease: _saving ? null : () => _moveBy(-1),
      excludeSemantics: true,
      child: SizedBox(
        height: 64,
        child: LayoutBuilder(
          builder: (context, box) {
            final frame = _length * _second;
            final side = (box.maxWidth - frame) / 2;
            return Stack(
              children: [
                NotificationListener<ScrollEndNotification>(
                  onNotification: _stripStopped,
                  child: ListView.builder(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    physics: _saving
                        ? const NeverScrollableScrollPhysics()
                        : const ClampingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: side,
                      vertical: 6,
                    ),
                    itemCount: seconds.ceil(),
                    itemBuilder: (context, second) => SizedBox(
                      width: _second * min(1, seconds - second),
                      child: _Frame(
                        key: ValueKey(second),
                        api: widget.api,
                        uri: widget.source.uri,
                        timeMs: second * 1000,
                      ),
                    ),
                  ),
                ),
                // Fades what is left out.
                for (final edge in [
                  Alignment.centerLeft,
                  Alignment.centerRight,
                ])
                  Align(
                    alignment: edge,
                    child: IgnorePointer(
                      child: Container(
                        width: side,
                        color: Look.paper.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                Center(
                  child: IgnorePointer(
                    child: Container(
                      width: frame + 14,
                      decoration: BoxDecoration(
                        border: Border.all(color: Look.ink, width: 3),
                        borderRadius: Look.corner,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Look.signal, width: 4),
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Frame extends StatefulWidget {
  const _Frame({
    required this.api,
    required this.uri,
    required this.timeMs,
    super.key,
  });

  final SceneHostApi api;
  final String uri;
  final int timeMs;

  @override
  State<_Frame> createState() => _FrameState();
}

class _FrameState extends State<_Frame> {
  late final Future<Uint8List?> _picture = widget.api.loadFrame(
    widget.uri,
    widget.timeMs,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _picture,
    builder: (context, snapshot) {
      final picture = snapshot.data;
      if (picture == null) return const NoPicture(explain: false);
      return Image.memory(picture, fit: BoxFit.cover, gaplessPlayback: true);
    },
  );
}

class _Length extends StatelessWidget {
  const _Length({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    inMutuallyExclusiveGroup: true,
    enabled: onTap != null,
    child: InkWell(
      onTap: onTap,
      borderRadius: Look.corner,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: selected ? Look.ink : Look.line, width: 2),
          borderRadius: Look.corner,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: selected ? Look.ink : Look.quiet,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}
