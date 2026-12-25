import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'batch_screen.dart';
import 'brand_screen.dart';
import 'brand_switches.dart';
import 'native/native.dart';
import 'native/native_api.g.dart';
import 'scene_screen.dart';
import 'start_screen.dart';

/// Shows the start screen, the brand screen, or whatever was last shared.
class Home extends StatefulWidget {
  const Home({required this.native, super.key});

  final Native native;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> implements ShareFlutterApi {
  bool _starting = true;
  Brand _brand = Brand(
    choices: Choices(
      placement: LogoPlacement.bottomRight,
      logo: true,
      intro: true,
      outro: true,
    ),
  );
  MediaBatch? _batch;
  bool _editingBrand = false;

  /// The video the user is cutting a scene from, while editing the brand.
  ({SceneSlot slot, SceneSource source})? _scene;
  bool _saving = false;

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
    try {
      _brand = await widget.native.brand.loadBrand();
    } on PlatformException {
      // The user can still add a logo, so carry on without one.
    }
    MediaBatch? share;
    try {
      share = await widget.native.media.takeInitialShare();
    } on PlatformException {
      // The start screen still works, so carry on without the share.
    }
    if (!mounted) return;
    setState(() => _starting = false);
    // Something shared while the app was starting is newer, so it wins.
    if (_batch == null) {
      if (share != null) _open(share);
    } else {
      setState(() => _editingBrand = _brand.logo == null);
    }
  }

  @override
  void onShare(MediaBatch batch) => _open(batch);

  void _open(MediaBatch batch) {
    if (!mounted) return;
    final strings = AppLocalizations.of(context);
    setState(() {
      _notice = switch (batch) {
        MediaBatch(items: []) => strings.nothingUsable,
        _ when _saving => strings.saveInterrupted,
        MediaBatch(skipped: > 0) => strings.someSkipped(batch.skipped),
        _ => null,
      };
      _batch = batch.items.isEmpty ? null : batch;
      _saving = false;
      _scene = null;
      // Nothing can be saved without a logo. The user comes back to it afterwards.
      _editingBrand = _batch != null && _brand.logo == null;
    });
  }

  Future<void> _pick() async {
    try {
      final batch = await widget.native.media.pickMedia();
      if (batch != null) _open(batch);
    } on PlatformException {
      if (!mounted) return;
      final notice = AppLocalizations.of(context).pickerFailed;
      setState(() => _notice = notice);
    }
  }

  void _close() => setState(() {
    if (_scene != null) {
      _scene = null;
      return;
    }
    if (_editingBrand) {
      _editingBrand = false;
      return;
    }
    _batch = null;
    _notice = null;
    _saving = false;
  });

  Future<void> _choose(Choices choices) async {
    setState(() => _brand = _brand.withChoices(choices));
    try {
      await widget.native.brand.setChoices(choices);
    } on PlatformException {
      // It still applies now. It just won't be remembered for next time.
    }
  }

  void _sceneSaved(SceneSource source, Brand brand) {
    if (!mounted) return;
    setState(() {
      _brand = brand;
      if (_scene?.source == source) _scene = null;
    });
  }

  void _editBrand() => setState(() => _editingBrand = true);

  @override
  Widget build(BuildContext context) {
    if (_starting) return const Scaffold();
    final batch = _batch;
    final scene = _scene;
    return PopScope(
      canPop: batch == null && !_editingBrand,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: scene != null
          ? SceneScreen(
              key: ObjectKey(scene.source),
              slot: scene.slot,
              source: scene.source,
              api: widget.native.scenes,
              onSaved: (brand) => _sceneSaved(scene.source, brand),
              onClose: _close,
            )
          : _editingBrand
          ? BrandScreen(
              brand: _brand,
              api: widget.native.brand,
              scenes: widget.native.scenes,
              onCut: (slot, source) =>
                  setState(() => _scene = (slot: slot, source: source)),
              onChanged: (brand) => setState(() => _brand = brand),
              onClose: _close,
            )
          : batch == null
          ? StartScreen(notice: _notice, onChoose: _pick, onBrand: _editBrand)
          : BatchScreen(
              key: ObjectKey(batch),
              batch: batch,
              notice: _notice,
              native: widget.native,
              brand: _brand,
              onChoose: _choose,
              onEditBrand: _editBrand,
              onSaving: (saving) => _saving = saving,
              onClose: _close,
            ),
    );
  }
}
