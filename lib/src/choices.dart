import 'native/native_api.g.dart';

extension BrandParts on Brand {
  Brand withChoices(Choices choices) =>
      Brand(logo: logo, lightVideoLogo: lightVideoLogo, choices: choices);
}

extension ChoicesParts on Choices {
  Choices copyWith({
    LogoPlacement? placement,
    LogoSize? size,
    bool? logo,
    bool? intro,
    bool? outro,
    SceneStyle? scene,
  }) => Choices(
    placement: placement ?? this.placement,
    size: size ?? this.size,
    logo: logo ?? this.logo,
    intro: intro ?? this.intro,
    outro: outro ?? this.outro,
    scene: scene ?? this.scene,
  );

  /// Whether a video would come out any different.
  bool get changesVideos => logo || (scene != null && (intro || outro));
}

extension StyleParts on SceneStyle {
  SceneStyle copyWith({
    SceneColour? colour,
    SceneLogoSize? logoSize,
    SceneAnimation? animation,
    int? seconds,
  }) => SceneStyle(
    colour: colour ?? this.colour,
    logoSize: logoSize ?? this.logoSize,
    animation: animation ?? this.animation,
    seconds: seconds ?? this.seconds,
  );
}
