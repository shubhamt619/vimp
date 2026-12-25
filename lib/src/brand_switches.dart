import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'look.dart';
import 'media_preview.dart';
import 'native/native_api.g.dart';

extension BrandParts on Brand {
  Brand withChoices(Choices choices) => Brand(
    logo: logo,
    lightVideoLogo: lightVideoLogo,
    intro: intro,
    outro: outro,
    choices: choices,
  );

  /// The scenes that will be added, which are both switched on and set up.
  Scene? get introInUse => choices.intro ? intro : null;
  Scene? get outroInUse => choices.outro ? outro : null;

  /// Whether a video would come out any different.
  bool get changesVideos =>
      choices.logo || introInUse != null || outroInUse != null;
}

extension ChoicesCopy on Choices {
  Choices copyWith({
    LogoPlacement? placement,
    bool? logo,
    bool? intro,
    bool? outro,
  }) => Choices(
    placement: placement ?? this.placement,
    logo: logo ?? this.logo,
    intro: intro ?? this.intro,
    outro: outro ?? this.outro,
  );
}

/// The order things play in: the intro, the user's video, then the outro.
class OrderStrip extends StatelessWidget {
  const OrderStrip({
    required this.brand,
    required this.item,
    required this.media,
    super.key,
  });

  final Brand brand;
  final MediaItem item;
  final MediaHostApi media;

  @override
  Widget build(BuildContext context) {
    final intro = brand.introInUse;
    final outro = brand.outroInUse;
    return Semantics(
      label: AppLocalizations.of(context).order(switch ((intro, outro)) {
        (null, null) => 'none',
        (_, null) => 'intro',
        (null, _) => 'outro',
        _ => 'both',
      }),
      excludeSemantics: true,
      child: SizedBox(
        height: 40,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            if (intro != null) Expanded(child: _picture(intro)),
            Expanded(
              flex: 3,
              child: MediaPreview(
                key: ValueKey(item.uri),
                item: item,
                media: media,
                maxSize: 480,
                fit: BoxFit.cover,
              ),
            ),
            if (outro != null) Expanded(child: _picture(outro)),
          ],
        ),
      ),
    );
  }

  Widget _picture(Scene scene) =>
      Image.memory(scene.picture, fit: BoxFit.cover, gaplessPlayback: true);
}

/// One switch each for the intro, the logo and the outro.
class BrandSwitches extends StatelessWidget {
  const BrandSwitches({
    required this.brand,
    required this.onChoose,
    required this.onSetUp,
    super.key,
  });

  final Brand brand;
  final ValueChanged<Choices> onChoose;

  /// Called for an intro or outro that hasn't been added yet.
  final VoidCallback onSetUp;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final choices = brand.choices;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(
            child: brand.intro == null
                ? _Switch.add(
                    label: strings.intro,
                    spoken: strings.addIntro,
                    onTap: onSetUp,
                  )
                : _Switch(
                    label: strings.intro,
                    on: choices.intro,
                    onTap: () =>
                        onChoose(choices.copyWith(intro: !choices.intro)),
                  ),
          ),
          Expanded(
            child: _Switch(
              label: strings.mainLogo,
              on: choices.logo,
              onTap: () => onChoose(choices.copyWith(logo: !choices.logo)),
            ),
          ),
          Expanded(
            child: brand.outro == null
                ? _Switch.add(
                    label: strings.outro,
                    spoken: strings.addOutro,
                    onTap: onSetUp,
                  )
                : _Switch(
                    label: strings.outro,
                    on: choices.outro,
                    onTap: () =>
                        onChoose(choices.copyWith(outro: !choices.outro)),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.label,
    required bool this.on,
    required this.onTap,
  }) : spoken = label;

  /// Offers something that hasn't been set up, so it is neither on nor off.
  const _Switch.add({
    required this.label,
    required this.spoken,
    required this.onTap,
  }) : on = null;

  final String label;
  final String spoken;
  final bool? on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = this.on ?? false;
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: on ? Look.paper : Look.quiet,
      fontWeight: FontWeight.w700,
    );
    return Semantics(
      label: spoken,
      button: this.on == null,
      toggled: this.on,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: on ? Look.ink : Look.paper,
        shape: RoundedRectangleBorder(
          borderRadius: Look.corner,
          side: BorderSide(color: on ? Look.ink : Look.line, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                if (this.on == null)
                  const Icon(Icons.add, size: 20, color: Look.quiet)
                else if (on)
                  const Icon(Icons.check, size: 20, color: Look.signal),
                Text(label, style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
