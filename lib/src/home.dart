import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'batch_screen.dart';
import 'native/native_api.g.dart';
import 'start_screen.dart';

/// Shows the start screen, or whatever was last shared or picked.
class Home extends StatefulWidget {
  const Home({required this.media, super.key});

  final MediaHostApi media;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> implements ShareFlutterApi {
  bool _starting = true;
  MediaBatch? _batch;

  /// Something the user should know, shown until they do the next thing.
  String? _notice;

  @override
  void initState() {
    super.initState();
    ShareFlutterApi.setUp(this);
    _start();
  }

  @override
  void dispose() {
    ShareFlutterApi.setUp(null);
    super.dispose();
  }

  Future<void> _start() async {
    MediaBatch? share;
    try {
      share = await widget.media.takeInitialShare();
    } on PlatformException {
      // The start screen still works, so carry on without the share.
    }
    if (!mounted) return;
    setState(() => _starting = false);
    // Something shared while the app was starting is newer, so it wins.
    if (share != null && _batch == null) _open(share);
  }

  @override
  void onShare(MediaBatch batch) => _open(batch);

  void _open(MediaBatch batch) {
    if (!mounted) return;
    final strings = AppLocalizations.of(context);
    setState(() {
      _batch = batch.items.isEmpty ? null : batch;
      _notice = switch (batch) {
        MediaBatch(items: []) => strings.nothingUsable,
        MediaBatch(skipped: > 0) => strings.someSkipped(batch.skipped),
        _ => null,
      };
    });
  }

  Future<void> _pick() async {
    try {
      final batch = await widget.media.pickMedia();
      if (batch != null) _open(batch);
    } on PlatformException {
      if (!mounted) return;
      final notice = AppLocalizations.of(context).pickerFailed;
      setState(() => _notice = notice);
    }
  }

  void _close() => setState(() {
    _batch = null;
    _notice = null;
  });

  @override
  Widget build(BuildContext context) {
    if (_starting && _batch == null) return const Scaffold();
    final batch = _batch;
    return PopScope(
      canPop: batch == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: batch == null
          ? StartScreen(notice: _notice, onChoose: _pick)
          : BatchScreen(
              key: ObjectKey(batch),
              batch: batch,
              notice: _notice,
              media: widget.media,
              onClose: _close,
            ),
    );
  }
}
