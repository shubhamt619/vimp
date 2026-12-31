import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'native/native_api.g.dart';
import 'scene_motion.dart';

/// Where the user adds, changes and removes their logos.
class BrandScreen extends StatefulWidget {
  const BrandScreen({
    required this.brand,
    required this.api,
    required this.onEditScenes,
    required this.onChanged,
    required this.onClose,
    super.key,
  });

  final Brand brand;
  final BrandHostApi api;

  /// Opens the screen for the intro and outro.
  final VoidCallback onEditScenes;
  final ValueChanged<Brand> onChanged;
  final VoidCallback onClose;

  @override
  State<BrandScreen> createState() => _BrandScreenState();
}

class _BrandScreenState extends State<BrandScreen> {
  bool _busy = false;

  /// What went wrong last, and under which logo to show it.
  (LogoSlot, String)? _problem;

  /// Runs one change at a time. [work] returns what went wrong, if anything.
  Future<void> _change(LogoSlot slot, Future<String?> Function() work) async {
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

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final logo = widget.brand.logo;
    final lightLogo = widget.brand.lightVideoLogo;
    final isNew = widget.brand.choices.scene == null;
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
              picture: Padding(
                padding: const EdgeInsets.all(10),
                child: Image.memory(
                  lightLogo ?? logo,
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                ),
              ),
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
          if (logo != null) _scenes(strings),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(Look.edge),
            child: FilledButton(
              onPressed: _busy
                  ? null
                  : logo == null
                  ? () => _pick(LogoSlot.main)
                  : isNew
                  ? widget.onEditScenes
                  : widget.onClose,
              child: Text(
                logo == null
                    ? strings.addLogo
                    : isNew
                    ? strings.next
                    : strings.done,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scenes(AppLocalizations strings) {
    final choices = widget.brand.choices;
    final style = choices.scene;
    return _CompactSection(
      title: strings.introAndOutro,
      help: style == null
          ? strings.scenesNotSetUp
          : strings.scenesInUse(switch ((choices.intro, choices.outro)) {
              (true, true) => 'both',
              (true, false) => 'intro',
              (false, true) => 'outro',
              _ => 'none',
            }, style.seconds),
      problem: null,
      picture: style == null
          ? const Icon(Icons.movie_outlined, color: Look.quiet)
          : ScenePicture(style: style, brand: widget.brand),
      actions: [
        _action(
          style == null ? strings.setUp : strings.changeLogo,
          widget.onEditScenes,
        ),
      ],
    );
  }

  String? _problemFor(LogoSlot slot) => switch (_problem) {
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
  });

  final String title;
  final String help;
  final String? problem;
  final Widget picture;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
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
          Container(width: 72, height: 72, color: Look.well, child: picture),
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
