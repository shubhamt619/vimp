import 'native_api.g.dart';

/// Everything the screens ask the Kotlin side to do.
class Native {
  Native({
    MediaHostApi? media,
    BrandHostApi? brand,
    ExportHostApi? export,
    PlayerHostApi? player,
  }) : media = media ?? MediaHostApi(),
       brand = brand ?? BrandHostApi(),
       export = export ?? ExportHostApi(),
       player = player ?? PlayerHostApi();

  final MediaHostApi media;
  final BrandHostApi brand;
  final ExportHostApi export;
  final PlayerHostApi player;
}
