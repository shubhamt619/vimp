import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'native/native_api.g.dart';

/// Where the user adds, changes and removes their logos and scenes.
class BrandScreen extends StatefulWidget {
  const BrandScreen({
    required this.brand,
    required this.api,
    required this.scenes,
    required this.onCut,
    required this.onChanged,
    required this.onClose,
    super.key,
  });

  final Brand brand;
  final BrandHostApi api;
  final SceneHostApi scenes;

  /// Called with a video for the user to cut a scene from.
  final void Function(SceneSlot, SceneSource) onCut;
  final ValueChanged<Brand> onChanged;
  final VoidCallback onClose;

  @override
  State<BrandScreen> createState() => _BrandScreenState();
}

class _BrandScreenState extends State<BrandScreen> {
  bool _busy = false;

  /// What went wrong last, and under which logo or scene to show it.
  (Enum, String)? _problem;

  /// Runs one change at a time. [work] returns what went wrong, if anything.
  Future<void> _change(Enum slot, Future<String?> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final failed = AppLocalizations.of(context).logoFailed;
    String? problem;
    try {
      problem = await work();
    } on PlatformException {
      problem = failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem == null ? null : (slot, problem);
    });
  }

  void _show(Brand brand) {
    if (mounted) widget.onChanged(brand);
  }

  void _pick(LogoSlot slot) => _change(slot, () async {
    final strings = AppLocalizations.of(context);
    final pick = await widget.api.pickLogo(slot);
    if (pick == null) return null;
    _show(pick.brand);
    return switch (pick.problem) {
      null => null,
      LogoProblem.notPng => strings.logoNotPng,
      LogoProblem.fileTooBig => strings.logoFileTooBig,
      LogoProblem.tooSmall => strings.logoTooSmall,
      LogoProblem.tooLarge => strings.logoTooLarge,
      LogoProblem.solidBackground => strings.logoSolidBackground,
      LogoProblem.mostlyEmpty => strings.logoMostlyEmpty,
      LogoProblem.unreadable => strings.logoUnreadable,
    };
  });

  void _remove(LogoSlot slot) => _change(slot, () async {
    _show(await widget.api.removeLogo(slot));
    return null;
  });

  void _pickScene(SceneSlot slot) => _change(slot, () async {
    final strings = AppLocalizations.of(context);
    final pick = await widget.scenes.pickScene();
    if (pick?.source case final source? when mounted) {
      widget.onCut(slot, source);
    }
    return switch (pick?.problem) {
      null => null,
      SceneProblem.notMp4 => strings.sceneNotMp4,
      SceneProblem.tooSmall => strings.sceneTooSmall,
      SceneProblem.tooShort => strings.sceneTooShort,
      SceneProblem.unreadable => strings.sceneUnreadable,
    };
  });

  void _removeScene(SceneSlot slot) => _change(slot, () async {
    _show(await widget.scenes.removeScene(slot));
    return null;
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final logo = widget.brand.logo;
    final lightLogo = widget.brand.lightVideoLogo;
    return Scaffold(
      body: ScreenBody(
        children: [
          ScreenTitle(title: strings.yourBrand, onClose: widget.onClose),
          _LogoSection(
            title: strings.mainLogo,
            help: logo == null ? strings.mainLogoRules : strings.mainLogoHelp,
            problem: _problemFor(LogoSlot.main),
            picture: logo,
            background: logo == null ? Look.well : Look.ink,
            actions: [
              if (logo != null) ...[
                _action(strings.changeLogo, () => _pick(LogoSlot.main)),
                _action(strings.removeLogo, () => _remove(LogoSlot.main)),
              ],
            ],
          ),
          if (logo != null)
            _CompactSection(
              title: strings.lightLogo,
              help: lightLogo == null
                  ? strings.lightLogoSame
                  : strings.lightLogoOwn,
              problem: _problemFor(LogoSlot.lightVideos),
              picture: lightLogo ?? logo,
              fit: BoxFit.contain,
              actions: [
                if (lightLogo == null)
                  _action(
                    strings.addLightLogo,
                    () => _pick(LogoSlot.lightVideos),
                  )
                else ...[
                  _action(
                    strings.changeLogo,
                    () => _pick(LogoSlot.lightVideos),
                  ),
                  _action(
                    strings.removeLogo,
                    () => _remove(LogoSlot.lightVideos),
                  ),
                ],
              ],
            ),
          _scene(strings, SceneSlot.intro, widget.brand.intro),
          _scene(strings, SceneSlot.outro, widget.brand.outro),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(Look.edge),
            child: FilledButton(
              onPressed: _busy
                  ? null
                  : logo == null
                  ? () => _pick(LogoSlot.main)
                  : widget.onClose,
              child: Text(logo == null ? strings.addLogo : strings.done),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scene(AppLocalizations strings, SceneSlot slot, Scene? scene) {
    final intro = slot == SceneSlot.intro;
    return _CompactSection(
      title: intro ? strings.intro : strings.outro,
      help: scene == null
          ? strings.sceneOptional
          : strings.seconds((scene.durationMs / 1000).round()),
      problem: _problemFor(slot),
      picture: scene?.picture,
      actions: [
        if (scene == null)
          _action(
            intro ? strings.addIntro : strings.addOutro,
            () => _pickScene(slot),
          )
        else ...[
          _action(strings.changeLogo, () => _pickScene(slot)),
          _action(strings.removeLogo, () => _removeScene(slot)),
        ],
      ],
    );
  }

  String? _problemFor(Enum slot) => switch (_problem) {
    (final where, final problem) when where == slot => problem,
    _ => null,
  };

  Widget _action(String label, VoidCallback onPressed) =>
      TextButton(onPressed: _busy ? null : onPressed, child: Text(label));
}

class _LogoSection extends StatelessWidget {
  const _LogoSection({
    required this.title,
    required this.help,
    required this.problem,
    required this.picture,
    required this.background,
    required this.actions,
  });

  final String title;
  final String help;
  final String? problem;
  final Uint8List? picture;
  final Color background;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final picture = this.picture;
    final problem = this.problem;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Look.edge, 8, Look.edge, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: text.bodyLarge),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 96,
            color: background,
            padding: const EdgeInsets.all(24),
            child: picture == null
                ? null
                : Image.memory(
                    picture,
                    semanticLabel: title,
                    gaplessPlayback: true,
                  ),
          ),
          const SizedBox(height: 8),
          if (problem != null)
            Semantics(
              liveRegion: true,
              child: Text(
                problem,
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          Text(help, style: text.bodyMedium?.copyWith(color: Look.quiet)),
          Transform.translate(
            offset: const Offset(-12, 0),
            child: Wrap(children: actions),
          ),
        ],
      ),
    );
  }
}

/// A small picture beside its name, for everything after the main logo.
class _CompactSection extends StatelessWidget {
  const _CompactSection({
    required this.title,
    required this.help,
    required this.problem,
    required this.picture,
    required this.actions,
    this.fit = BoxFit.cover,
  });

  final String title;
  final String help;
  final String? problem;
  final Uint8List? picture;
  final BoxFit fit;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final picture = this.picture;
    final problem = this.problem;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Look.edge),
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Look.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            height: 72,
            color: Look.well,
            padding: EdgeInsets.all(fit == BoxFit.contain ? 10 : 0),
            child: picture == null
                ? const Icon(Icons.movie_outlined, color: Look.quiet)
                : Image.memory(
                    picture,
                    fit: fit,
                    excludeFromSemantics: true,
                    gaplessPlayback: true,
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: text.bodyLarge),
                ),
                if (problem != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      problem,
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Text(help, style: text.bodyMedium?.copyWith(color: Look.quiet)),
                Transform.translate(
                  offset: const Offset(-12, 0),
                  child: Wrap(children: actions),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
