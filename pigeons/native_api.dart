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
  Brand({this.logo, this.lightVideoLogo, required this.choices});

  final Uint8List? logo;

  /// Used where a video is light. Without it, [logo] is used everywhere.
  final Uint8List? lightVideoLogo;

  final Choices choices;
}

/// What the user last chose to add to a video. Photos always get the logo, and
/// never an intro or outro.
class Choices {
  Choices({
    required this.placement,
    required this.size,
    required this.logo,
    required this.intro,
    required this.outro,
    this.scene,
  });

  final LogoPlacement placement;
  final LogoSize size;
  final bool logo;
  final bool intro;
  final bool outro;

  /// How the intro and outro look. Null until the user has set them up, and
  /// then neither is added.
  final SceneStyle? scene;
}

/// How large the logo is on videos and photos: 1, 2, 2.5 or 4 times the usual.
enum LogoSize { x1, x2, x2Half, x4 }

/// The intro and outro: a colour with the logo in the middle, which moves as
/// one picture.
class SceneStyle {
  SceneStyle({
    required this.colour,
    required this.logoSize,
    required this.animation,
    required this.seconds,
  });

  final SceneColour colour;
  final SceneLogoSize logoSize;
  final SceneAnimation animation;

  /// From 1 to 3.
  final int seconds;
}

enum SceneColour { black, white, maroon, gold }

/// 2, 3 or 5 times the usual size of the logo on a video.
enum SceneLogoSize { x2, x3, x5 }

enum SceneAnimation { fade, zoom, slideUp, slideAcross, pop }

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

/// Where the logo goes for one placement and size, in pixels of the preview picture.
class PreviewSpot {
  PreviewSpot({
    required this.placement,
    required this.size,
    required this.logo,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final LogoPlacement placement;
  final LogoSize size;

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

  /// One for each placement at each size, or none until there is a logo.
  final List<PreviewSpot> spots;
}

enum ExportOutcome {
  saved,
  cancelled,
  noStoragePermission,
  noSpace,

  /// The file was deleted, moved, or is no longer shared with the app.
  missing,
  unsupported,
  failed,
}

class ExportResult {
  ExportResult({required this.outcome, this.uri});

  final ExportOutcome outcome;

  /// The new file in the gallery, when [outcome] is saved.
  final String? uri;
}

/// What there is to know before a save starts.
class SaveCheck {
  SaveCheck({this.problem, required this.longestMs});

  /// Why the save can't start, if it can't.
  final ExportOutcome? problem;

  /// The length of the longest video.
  final int longestMs;
}

/// How far a save has got.
class SaveStatus {
  SaveStatus({
    required this.items,
    required this.results,
    required this.percent,
    required this.running,
  });

  final List<MediaItem> items;

  /// One for each item that is done, in the same order. There are fewer than
  /// [items] while the save is running, or if it stopped early.
  final List<ExportResult> results;

  /// How much of the current item is done, from 0 to 100.
  final int percent;
  final bool running;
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

  /// Remembers what the user chose, for next time.
  @async
  void setChoices(Choices choices);
}

@HostApi()
abstract class ExportHostApi {
  /// Asks for permission if needed, then looks for anything the user should
  /// know before saving.
  @async
  SaveCheck checkSave(List<MediaItem> items);

  /// Starts saving finished copies to the gallery, one after another. It
  /// carries on when the app is closed.
  void startSave(List<MediaItem> items, Choices choices);

  /// The save that is running, or a finished one until [clearSave].
  SaveStatus? saveStatus();

  /// Stops the save. Copies that are already finished are kept.
  void cancelSave();

  /// Forgets a finished save, once the user has seen it.
  void clearSave();

  /// Opens the Android share list for saved videos and photos.
  void shareSaved(List<MediaItem> items);
}

/// A finished video that is open in the player.
class PlayerVideo {
  PlayerVideo({
    required this.textureId,
    required this.width,
    required this.height,
    required this.durationMs,
  });

  final int textureId;
  final int width;
  final int height;
  final int durationMs;
}

class PlayerStatus {
  PlayerStatus({
    required this.playing,
    required this.positionMs,
    required this.failed,
  });

  final bool playing;
  final int positionMs;

  /// The phone can't play it.
  final bool failed;
}

/// Plays one video at a time.
@HostApi()
abstract class PlayerHostApi {
  /// Gets ready to play, or returns null if the video can't be read.
  @async
  PlayerVideo? openVideo(String uri);
  void play();
  void pause();
  void seekTo(int positionMs);
  void closeVideo();
}

@FlutterApi()
abstract class PlayerFlutterApi {
  void onPlayerStatus(PlayerStatus status);
}

@FlutterApi()
abstract class ExportFlutterApi {
  void onSaveStatus(SaveStatus status);
}

@FlutterApi()
abstract class ShareFlutterApi {
  /// Called when something is shared while the app is already open.
  void onShare(MediaBatch batch);
}
