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
  Brand({this.logo, this.lightVideoLogo});

  final Uint8List? logo;

  /// Used where a video is light. Without it, [logo] is used everywhere.
  final Uint8List? lightVideoLogo;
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

enum ExportOutcome {
  saved,
  cancelled,
  noStoragePermission,
  noSpace,
  unsupportedVideo,
  failed,
}

class ExportResult {
  ExportResult({required this.outcome, this.uri});

  final ExportOutcome outcome;

  /// The new video in the gallery, when [outcome] is saved.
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
}

@HostApi()
abstract class ExportHostApi {
  /// Saves a copy of the video with the logo on it to the gallery.
  @async
  ExportResult exportVideo(String uri, LogoPlacement placement);

  /// Stops the export that is running, if any, and removes its files.
  void cancelExport();

  /// Opens the Android share list for saved videos.
  void shareVideos(List<String> uris);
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
