import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'choices.dart';
import 'look.dart';
import 'native/native_api.g.dart';
import 'scene_motion.dart';

/// Where the user designs their intro and outro. Both look the same.
class ScenesScreen extends StatefulWidget {
  const ScenesScreen({
    required this.brand,
    required this.onDone,
    required this.onClose,
    super.key,
  });

  final Brand brand;
  final ValueChanged<Choices> onDone;

  /// Leaves without keeping any changes.
  final VoidCallback onClose;

  @override
  State<ScenesScreen> createState() => _ScenesScreenState();
}

class _ScenesScreenState extends State<ScenesScreen>
    with SingleTickerProviderStateMixin {
  late SceneStyle _style =
      widget.brand.choices.scene ??
      SceneStyle(
        colour: SceneColour.black,
        logoSize: SceneLogoSize.x3,
        animation: SceneAnimation.fade,
        seconds: 2,
      );
  late bool _intro = widget.brand.choices.intro;
  late bool _outro = widget.brand.choices.outro;
  late final _player = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _play() {
    _player.duration = Duration(seconds: _style.seconds);
    _player.forward(from: 0);
  }

  /// Shows every change straight away, the way it will look in the video.
  void _change(SceneStyle style) {
    setState(() => _style = style);
    _play();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      body: ScreenBody(
        children: [
          ScreenTitle(title: strings.introAndOutro, onClose: widget.onClose),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 180),
              padding: const EdgeInsets.symmetric(horizontal: Look.edge),
              child: Stack(children: [Positioned.fill(child: _preview())]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Look.edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                _Setting(
                  label: strings.sceneColour,
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final colour in SceneColour.values)
                        Expanded(
                          child: _Swatch(
                            colour: colour,
                            selected: colour == _style.colour,
                            onTap: () =>
                                _change(_style.copyWith(colour: colour)),
                          ),
                        ),
                    ],
                  ),
                ),
                _Setting(
                  label: strings.logoSize,
                  child: ChoiceRow(
                    options: {
                      for (final size in SceneLogoSize.values)
                        size: strings.times('${size.times}'),
                    },
                    selected: _style.logoSize,
                    onSelect: (size) =>
                        _change(_style.copyWith(logoSize: size)),
                  ),
                ),
                _Setting(label: strings.animation, child: _animations(strings)),
                _Setting(
                  label: strings.length,
                  child: ChoiceRow(
                    options: {
                      for (final seconds in [1, 2, 3])
                        seconds: strings.shortSeconds(seconds),
                    },
                    selected: _style.seconds,
                    onSelect: (seconds) =>
                        _change(_style.copyWith(seconds: seconds)),
                  ),
                ),
                _Setting(
                  label: strings.useAs,
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: ToggleBox(
                          label: strings.intro,
                          on: _intro,
                          onTap: () => setState(() => _intro = !_intro),
                        ),
                      ),
                      Expanded(
                        child: ToggleBox(
                          label: strings.outro,
                          on: _outro,
                          onTap: () => setState(() => _outro = !_outro),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                FilledButton(
                  onPressed: () => widget.onDone(
                    widget.brand.choices.copyWith(
                      scene: _style,
                      intro: _intro,
                      outro: _outro,
                    ),
                  ),
                  child: Text(strings.done),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview() => Center(
    child: AspectRatio(
      aspectRatio: 9 / 16,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(border: Border.all(color: Look.line)),
            child: AnimatedBuilder(
              animation: _player,
              builder: (context, _) {
                final lengthMs = _style.seconds * 1000;
                return ScenePicture(
                  style: _style,
                  brand: widget.brand,
                  // Afterwards it stays in view, so the choices can be seen.
                  moment: _player.isAnimating
                      ? sceneMoment(
                          _style.animation,
                          (_player.value * lengthMs).round(),
                          lengthMs,
                        )
                      : sceneAtRest,
                );
              },
            ),
          ),
          Align(
            alignment: Alignment.bottomRight,
            child: IconButton.filled(
              onPressed: _play,
              tooltip: AppLocalizations.of(context).playAgain,
              style: IconButton.styleFrom(
                backgroundColor: Look.ink,
                foregroundColor: Look.paper,
                side: const BorderSide(color: Look.paper),
              ),
              icon: const Icon(Icons.replay),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _animations(AppLocalizations strings) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      border: Border.all(color: Look.line, width: 2),
      borderRadius: Look.corner,
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<SceneAnimation>(
        value: _style.animation,
        isExpanded: true,
        borderRadius: Look.corner,
        dropdownColor: Look.paper,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(fontWeight: FontWeight.w700),
        items: [
          for (final animation in SceneAnimation.values)
            DropdownMenuItem(
              value: animation,
              child: Text(strings.animationName(animation.name)),
            ),
        ],
        onChanged: (animation) =>
            _change(_style.copyWith(animation: animation)),
      ),
    ),
  );
}

/// A name beside its control, or above it when the text is large.
class _Setting extends StatelessWidget {
  const _Setting({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final name = Text(label, style: Theme.of(context).textTheme.bodyMedium);
    if (MediaQuery.textScalerOf(context).scale(16) > 21) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [name, const SizedBox(height: 4), child],
      );
    }
    return Row(
      children: [
        SizedBox(width: 88, child: name),
        Expanded(child: child),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.colour,
    required this.selected,
    required this.onTap,
  });

  final SceneColour colour;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).colourName(colour.name),
    button: true,
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: Look.corner,
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: selected ? Look.ink : Look.paper, width: 2),
          borderRadius: Look.corner,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colour.value,
            border: Border.all(color: Look.line),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
    ),
  );
}
