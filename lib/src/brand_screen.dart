import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'native/native_api.g.dart';

/// Where the user adds, changes and removes their logos.
class BrandScreen extends StatefulWidget {
  const BrandScreen({
    required this.brand,
    required this.api,
    required this.onChanged,
    required this.onClose,
    super.key,
  });

  final Brand brand;
  final BrandHostApi api;
  final ValueChanged<Brand> onChanged;
  final VoidCallback onClose;

  @override
  State<BrandScreen> createState() => _BrandScreenState();
}

class _BrandScreenState extends State<BrandScreen> {
  bool _busy = false;

  /// What went wrong last, and under which logo to show it.
  (LogoSlot, String)? _problem;

  Future<void> _change(LogoSlot slot, Future<LogoPick?> Function() work) async {
    if (_busy) return;
    final strings = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      final pick = await work();
      if (pick != null && mounted) widget.onChanged(pick.brand);
      problem = switch (pick?.problem) {
        null => null,
        LogoProblem.notPng => strings.logoNotPng,
        LogoProblem.fileTooBig => strings.logoFileTooBig,
        LogoProblem.tooSmall => strings.logoTooSmall,
        LogoProblem.tooLarge => strings.logoTooLarge,
        LogoProblem.solidBackground => strings.logoSolidBackground,
        LogoProblem.mostlyEmpty => strings.logoMostlyEmpty,
        LogoProblem.unreadable => strings.logoUnreadable,
      };
    } on PlatformException {
      problem = strings.logoFailed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem == null ? null : (slot, problem);
    });
  }

  void _pick(LogoSlot slot) => _change(slot, () => widget.api.pickLogo(slot));

  void _remove(LogoSlot slot) => _change(
    slot,
    () async => LogoPick(brand: await widget.api.removeLogo(slot)),
  );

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
            _LogoSection(
              title: strings.lightLogo,
              help: lightLogo == null
                  ? strings.lightLogoSame
                  : strings.lightLogoOwn,
              problem: _problemFor(LogoSlot.lightVideos),
              picture: lightLogo ?? logo,
              background: Look.well,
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
            height: 150,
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
