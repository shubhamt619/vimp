import 'native_api.g.dart';

/// Everything the screens ask the Kotlin side to do.
class Native {
  Native({MediaHostApi? media, BrandHostApi? brand, ExportHostApi? export})
    : media = media ?? MediaHostApi(),
      brand = brand ?? BrandHostApi(),
      export = export ?? ExportHostApi();

  final MediaHostApi media;
  final BrandHostApi brand;
  final ExportHostApi export;
}
