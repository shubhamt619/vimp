import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'native/native_api.g.dart';

/// The same colours as in SceneStill.kt.
extension SceneColourValue on SceneColour {
  Color get value => switch (this) {
    SceneColour.black => const Color(0xFF000000),
    SceneColour.white => const Color(0xFFFFFFFF),
    SceneColour.maroon => const Color(0xFF4E0D1A),
    SceneColour.gold => const Color(0xFFC9A24A),
  };
}

extension SceneLogoTimes on SceneLogoSize {
  int get times => switch (this) {
    SceneLogoSize.x2 => 2,
    SceneLogoSize.x3 => 3,
    SceneLogoSize.x5 => 5,
  };
}

/// How an intro or outro looks at one moment. [right] and [down] are how far it
/// is from its place, as a share of the frame. [light] goes from 0, which is
/// black, to 1.
typedef SceneMoment = ({double scale, double right, double down, double light});

/// How it looks between arriving and leaving.
const SceneMoment sceneAtRest = (scale: 1, right: 0, down: 0, light: 1);

/// The finished video uses the same numbers, in SceneMotion.kt.
SceneMoment sceneMoment(SceneAnimation animation, int timeMs, int lengthMs) {
  final arrived = (timeMs / min(600, lengthMs * 0.4)).clamp(0.0, 1.0);
  final left = ((lengthMs - timeMs) / min(300, lengthMs * 0.2)).clamp(0.0, 1.0);
  final slowing = 1 - pow(1 - arrived, 3).toDouble();
  final to = arrived - 1;
  return switch (animation) {
    SceneAnimation.fade => (
      scale: 1,
      right: 0,
      down: 0,
      light: min(arrived, left),
    ),
    SceneAnimation.zoom => (
      scale: 1 + 0.1 * (timeMs / lengthMs).clamp(0.0, 1.0),
      right: 0,
      down: 0,
      light: min(arrived, left),
    ),
    SceneAnimation.slideUp => (
      scale: 1,
      right: 0,
      down: 1 - slowing,
      light: left,
    ),
    SceneAnimation.slideAcross => (
      scale: 1,
      right: 1 - slowing,
      down: 0,
      light: left,
    ),
    SceneAnimation.pop => (
      scale: max(0.02, 1 + 2.7 * to * to * to + 1.7 * to * to),
      right: 0,
      down: 0,
      light: left,
    ),
  };
}

/// One moment of an intro or outro, filling the space it is given.
class ScenePicture extends StatelessWidget {
  const ScenePicture({
    required this.style,
    required this.brand,
    this.moment = sceneAtRest,
    super.key,
  });

  final SceneStyle style;
  final Brand brand;
  final SceneMoment moment;

  /// The logo that suits the colour, by the same rule as LogoPair.kt.
  Uint8List? get _logo => style.colour.value.computeLuminance() > 0.4
      ? brand.lightVideoLogo ?? brand.logo
      : brand.logo;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: ColoredBox(
      color: const Color(0xFF000000),
      child: LayoutBuilder(
        builder: (context, box) {
          final logo = _logo;
          // The same as LogoLayout.SIZE in the Kotlin code.
          final side = box.biggest.shortestSide * 0.18 * style.logoSize.times;
          return Transform.translate(
            offset: Offset(
              moment.right * box.maxWidth,
              moment.down * box.maxHeight,
            ),
            child: Transform.scale(
              scale: moment.scale,
              child: Opacity(
                opacity: moment.light,
                child: Container(
                  color: style.colour.value,
                  alignment: Alignment.center,
                  child: logo == null
                      ? null
                      : SizedBox.square(
                          dimension: side,
                          child: Image.memory(
                            logo,
                            filterQuality: FilterQuality.medium,
                            excludeFromSemantics: true,
                            gaplessPlayback: true,
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
