import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native_api.g.dart';

/// A finished video. It shows a still picture until the user plays it.
class VideoPlayer extends StatefulWidget {
  const VideoPlayer({
    required this.item,
    required this.media,
    required this.api,
    super.key,
  });

  final MediaItem item;
  final MediaHostApi media;
  final PlayerHostApi api;

  @override
  State<VideoPlayer> createState() => _VideoPlayerState();
}

class _VideoPlayerState extends State<VideoPlayer> implements PlayerFlutterApi {
  bool _opening = false;
  PlayerVideo? _video;
  PlayerStatus _status = PlayerStatus(
    playing: false,
    positionMs: 0,
    failed: false,
  );

  /// Where the user is dragging to, in milliseconds.
  double? _dragging;

  @override
  void dispose() {
    if (_opening || _video != null) {
      PlayerFlutterApi.setUp(null);
      widget.api.closeVideo().ignore();
    }
    super.dispose();
  }

  @override
  void onPlayerStatus(PlayerStatus status) {
    if (mounted) setState(() => _status = status);
  }

  void _fail() =>
      onPlayerStatus(PlayerStatus(playing: false, positionMs: 0, failed: true));

  Future<void> _toggle() async {
    if (_opening) return;
    try {
      if (_video != null) {
        await (_status.playing ? widget.api.pause() : widget.api.play());
        return;
      }
      setState(() => _opening = true);
      PlayerFlutterApi.setUp(this);
      final video = await widget.api.openVideo(widget.item.uri);
      // The user moved on while it was opening, and dispose has closed it.
      if (!mounted) return;
      setState(() {
        _opening = false;
        _video = video;
      });
      if (video == null) {
        _fail();
      } else {
        await widget.api.play();
      }
    } on PlatformException {
      _opening = false;
      _fail();
    }
  }

  Future<void> _seek(double positionMs) async {
    setState(() {
      _dragging = null;
      _status = PlayerStatus(
        playing: _status.playing,
        positionMs: positionMs.round(),
        failed: _status.failed,
      );
    });
    try {
      await widget.api.seekTo(positionMs.round());
    } on PlatformException {
      // It plays on from where it was.
    }
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    final picture = MediaPreview(
      item: widget.item,
      media: widget.media,
      maxSize: 1080,
      explainFailure: true,
    );
    if (_status.failed) {
      return Stack(
        fit: StackFit.expand,
        children: [
          picture,
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              color: Look.ink,
              padding: const EdgeInsets.all(12),
              child: Text(
                AppLocalizations.of(context).cantPlay,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Look.paper),
              ),
            ),
          ),
        ],
      );
    }
    final player = Stack(
      fit: StackFit.expand,
      children: [
        // Stays behind the video, which is see-through until it starts.
        picture,
        if (video != null) Texture(textureId: video.textureId),
        _button(),
        if (video != null)
          Align(alignment: Alignment.bottomCenter, child: _bar(video)),
      ],
    );
    if (video == null) return player;
    return Center(
      child: AspectRatio(
        aspectRatio: video.width / video.height,
        child: player,
      ),
    );
  }

  /// The whole picture can be tapped.
  Widget _button() {
    final strings = AppLocalizations.of(context);
    return Semantics(
      label: _status.playing ? strings.pause : strings.play,
      button: true,
      excludeSemantics: true,
      onTap: _toggle,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: _status.playing || _opening
            ? null
            : Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Look.ink,
                    shape: BoxShape.circle,
                    border: Border.all(color: Look.paper, width: 2),
                  ),
                  child: const Icon(
                    Icons.play_arrow,
                    size: 44,
                    color: Look.paper,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _bar(PlayerVideo video) {
    final strings = AppLocalizations.of(context);
    final length = max(1, video.durationMs).toDouble();
    final position = (_dragging ?? _status.positionMs.toDouble()).clamp(
      0.0,
      length,
    );
    return Container(
      height: 48,
      color: Look.ink.withValues(alpha: 0.7),
      child: Semantics(
        label: strings.position,
        child: SliderTheme(
          data: const SliderThemeData(
            trackHeight: 4,
            activeTrackColor: Look.signal,
            thumbColor: Look.signal,
            inactiveTrackColor: Look.quiet,
          ),
          child: Slider(
            value: position,
            max: length,
            semanticFormatterCallback: (value) => _time(value.round()),
            onChanged: (value) => setState(() => _dragging = value),
            onChangeEnd: _seek,
          ),
        ),
      ),
    );
  }

  static String _time(int ms) {
    final seconds = ms ~/ 1000;
    return '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';
  }
}
