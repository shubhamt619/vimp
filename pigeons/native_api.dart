import 'package:pigeon/pigeon.dart';

// The typed bridge between Dart and Kotlin. After changing this file, run:
//   dart run pigeon --input pigeons/native_api.dart
@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/native/native_api.g.dart',
    dartPackageName: 'vimp',
    kotlinOut:
        'android/app/src/main/kotlin/io/github/shubhamt619/vimp/NativeApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'io.github.shubhamt619.vimp'),
  ),
)
enum MediaKind { video, photo }

class MediaItem {
  MediaItem({required this.uri, required this.kind});

  final String uri;
  final MediaKind kind;
}

/// Videos and photos the user shared or picked in one go.
class MediaBatch {
  MediaBatch({required this.items, required this.skipped});

  final List<MediaItem> items;

  /// How many files were left out because they are not videos or photos.
  final int skipped;
}

/// The user's logos, as PNG pictures to show on screen. They are null until added.
class Brand {
  Brand({this.logo, this.lightVideoLogo, required this.placement});

  final Uint8List? logo;

  /// Used where a video is light. Without it, [logo] is used everywhere.
  final Uint8List? lightVideoLogo;

  /// Where the user last put the logo.
  final LogoPlacement placement;
}

enum LogoSlot { main, lightVideos }

/// Why a file can't be used as a logo.
enum LogoProblem {
  notPng,
  fileTooBig,
  tooSmall,
  tooLarge,
  solidBackground,
  mostlyEmpty,
  unreadable,
}

/// The brand after picking a logo. If there is a [problem], nothing changed.
class LogoPick {
  LogoPick({required this.brand, this.problem});

  final Brand brand;
  final LogoProblem? problem;
}

enum LogoPlacement { topLeft, topRight, bottomLeft, bottomCentre, bottomRight }

/// Where the logo goes for one placement, in pixels of the preview picture.
class PreviewSpot {
  PreviewSpot({
    required this.placement,
    required this.logo,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final LogoPlacement placement;

  /// The logo that suits the picture there.
  final LogoSlot logo;
  final int left;
  final int top;
  final int width;
  final int height;
}

class LogoPreview {
  LogoPreview({
    required this.picture,
    required this.width,
    required this.height,
    required this.spots,
  });

  /// A JPEG, without the logo on it.
  final Uint8List picture;
  final int width;
  final int height;

  /// One for each placement, or none until there is a logo.
  final List<PreviewSpot> spots;
}

enum ExportOutcome {
  saved,
  cancelled,
  noStoragePermission,
  noSpace,
  unsupported,
  failed,
}

class ExportResult {
  ExportResult({required this.outcome, this.uri});

  final ExportOutcome outcome;

  /// The new file in the gallery, when [outcome] is saved.
  final String? uri;
}

@HostApi()
abstract class MediaHostApi {
  /// The share that opened the app, or null if it was opened another way.
  /// Each share is handed over once.
  MediaBatch? takeInitialShare();

  /// Opens the phone's picker. Returns null if the user goes back.
  @async
  MediaBatch? pickMedia();

  /// A JPEG preview no larger than [maxSize] pixels, or null if it can't be read.
  @async
  Uint8List? loadPreview(String uri, MediaKind kind, int maxSize);

  /// A larger preview that says where the logo goes, or null if it can't be read.
  @async
  LogoPreview? loadLogoPreview(MediaItem item, int maxSize);
}

@HostApi()
abstract class BrandHostApi {
  @async
  Brand loadBrand();

  /// Lets the user pick a logo, checks it and stores it. Returns null if the
  /// user goes back.
  @async
  LogoPick? pickLogo(LogoSlot slot);

  @async
  Brand removeLogo(LogoSlot slot);

  /// Remembers where the user put the logo.
  @async
  void setPlacement(LogoPlacement placement);
}

@HostApi()
abstract class ExportHostApi {
  /// Saves a copy of the video or photo with the logo on it to the gallery.
  @async
  ExportResult export(MediaItem item, LogoPlacement placement);

  /// Stops the export that is running, if any, and removes its files.
  void cancelExport();

  /// Opens the Android share list for saved videos and photos.
  void shareSaved(List<MediaItem> items);
}

@FlutterApi()
abstract class ExportFlutterApi {
  void onProgress(int percent);
}

@FlutterApi()
abstract class ShareFlutterApi {
  /// Called when something is shared while the app is already open.
  void onShare(MediaBatch batch);
}
