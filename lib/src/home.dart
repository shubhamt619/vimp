import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'batch_screen.dart';
import 'brand_screen.dart';
import 'brand_switches.dart';
import 'native/native.dart';
import 'native/native_api.g.dart';
import 'save_status.dart';
import 'scene_screen.dart';
import 'start_screen.dart';

/// Shows the start screen, the brand screen, or whatever was last shared.
class Home extends StatefulWidget {
  const Home({required this.native, super.key});

  final Native native;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home>
    implements ShareFlutterApi, ExportFlutterApi {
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

  /// The save that is running, or a finished one the user is looking at. It
  /// runs outside this screen, so it may have started before the app opened.
  SaveStatus? _save;

  /// Something shared during a save. It opens when the save is dealt with.
  MediaBatch? _next;

  /// Something the user should know, shown until they do the next thing.
  String? _notice;

  @override
  void initState() {
    super.initState();
    // The splash screen stays until there is something useful to show.
    WidgetsBinding.instance.deferFirstFrame();
    ShareFlutterApi.setUp(this);
    ExportFlutterApi.setUp(this);
    _start();
  }

  @override
  void dispose() {
    ShareFlutterApi.setUp(null);
    ExportFlutterApi.setUp(null);
    super.dispose();
  }

  Future<void> _start() async {
    final native = widget.native;
    // All at once, because the user is waiting. Each can fail without the others:
    // the user can still add a logo, or choose a video from the start screen.
    final (brand, share, save) = await (
      _orNull(native.brand.loadBrand()),
      _orNull(native.media.takeInitialShare()),
      _orNull(native.export.saveStatus()),
    ).wait;
    if (brand != null) _brand = brand;
    WidgetsBinding.instance.allowFirstFrame();
    if (!mounted) return;
    setState(() => _starting = false);
    if (save != null && _save == null) onSaveStatus(save);
    // Something shared while the app was starting is newer, so it wins.
    if (_batch == null) {
      if (share != null) _open(share);
    } else {
      setState(() => _editingBrand = _brand.logo == null);
    }
  }

  Future<T?> _orNull<T>(Future<T?> call) async {
    try {
      return await call;
    } on PlatformException {
      return null;
    }
  }

  @override
  void onShare(MediaBatch batch) => _open(batch);

  @override
  void onSaveStatus(SaveStatus status) {
    if (!mounted) return;
    if (!status.running && status.savedNothing) {
      if (_next case final next?) {
        _open(next, notice: AppLocalizations.of(context).lastNotSaved);
        return;
      }
    }
    setState(() {
      _save = status;
      if (!status.running) _notice = null;
      // The app was closed in between, so this is all it knows.
      _batch ??= MediaBatch(items: status.items, skipped: 0);
      _scene = null;
      _editingBrand = false;
    });
  }

  void _open(MediaBatch batch, {String? notice}) {
    if (!mounted) return;
    final strings = AppLocalizations.of(context);
    if (_save?.running ?? false) {
      setState(() {
        if (batch.items.isNotEmpty) _next = batch;
        _notice = batch.items.isEmpty
            ? strings.nothingUsable
            : strings.opensNext;
      });
      return;
    }
    if (_save != null) _forgetSave();
    setState(() {
      _notice = switch (batch) {
        MediaBatch(items: []) => strings.nothingUsable,
        MediaBatch(skipped: > 0) => strings.someSkipped(batch.skipped),
        _ => notice,
      };
      _batch = batch.items.isEmpty ? null : batch;
      _next = null;
      _scene = null;
      // Nothing can be saved without a logo. The user comes back to it afterwards.
      _editingBrand = _batch != null && _brand.logo == null;
    });
  }

  void _forgetSave() {
    _save = null;
    widget.native.export.clearSave().ignore();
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

  void _close() {
    final next = _next;
    if (_scene == null && !_editingBrand && next != null) {
      _open(next);
      return;
    }
    setState(_goBack);
  }

  void _goBack() {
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
    if (_save != null) _forgetSave();
  }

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
      // A save carries on when the app is closed.
      canPop: (batch == null && !_editingBrand) || (_save?.running ?? false),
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
              save: _save,
              onClose: _close,
            ),
    );
  }
}
