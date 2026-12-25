import 'native_api.g.dart';

/// Everything the screens ask the Kotlin side to do.
class Native {
  Native({
    MediaHostApi? media,
    BrandHostApi? brand,
    SceneHostApi? scenes,
    ExportHostApi? export,
  }) : media = media ?? MediaHostApi(),
       brand = brand ?? BrandHostApi(),
       scenes = scenes ?? SceneHostApi(),
       export = export ?? ExportHostApi();

  final MediaHostApi media;
  final BrandHostApi brand;
  final SceneHostApi scenes;
  final ExportHostApi export;
}
