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
  Brand({
    this.logo,
    this.lightVideoLogo,
    this.intro,
    this.outro,
    required this.choices,
  });

  final Uint8List? logo;

  /// Used where a video is light. Without it, [logo] is used everywhere.
  final Uint8List? lightVideoLogo;

  final Scene? intro;
  final Scene? outro;
  final Choices choices;
}

/// A short video played before or after the user's video.
class Scene {
  Scene({required this.picture, required this.durationMs});

  /// A JPEG of its first picture.
  final Uint8List picture;
  final int durationMs;
}

/// What the user last chose to add to a video. An intro or outro that is
/// switched on but not set up is left out. Photos always get the logo.
class Choices {
  Choices({
    required this.placement,
    required this.logo,
    required this.intro,
    required this.outro,
  });

  final LogoPlacement placement;
  final bool logo;
  final bool intro;
  final bool outro;
}

enum SceneSlot { intro, outro }

/// Why a video can't be used for a scene.
enum SceneProblem { notMp4, tooSmall, tooShort, unreadable }

/// A video to cut a scene from.
class SceneSource {
  SceneSource({
    required this.uri,
    required this.durationMs,
    required this.width,
    required this.height,
  });

  final String uri;
  final int durationMs;
  final int width;
  final int height;
}

/// Either a [source] or a [problem].
class ScenePick {
  ScenePick({this.source, this.problem});

  final SceneSource? source;
  final SceneProblem? problem;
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
abstract class SceneHostApi {
  /// Lets the user pick a video and checks it. Returns null if the user goes back.
  @async
  ScenePick? pickScene();

  /// A small JPEG from close to [timeMs], or null if it can't be read.
  @async
  Uint8List? loadFrame(String uri, int timeMs);

  /// Gets ready to play the video, and returns the id of the texture to show.
  int openPlayer(String uri);

  /// Plays one part over and over.
  void playPart(int startMs, int lengthMs);
  void closePlayer();

  /// Cuts out one part and stores it. The original isn't needed afterwards.
  @async
  Brand saveScene(SceneSlot slot, String uri, int startMs, int lengthMs);

  @async
  Brand removeScene(SceneSlot slot);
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

@FlutterApi()
abstract class ExportFlutterApi {
  void onSaveStatus(SaveStatus status);
}

@FlutterApi()
abstract class ShareFlutterApi {
  /// Called when something is shared while the app is already open.
  void onShare(MediaBatch batch);
}
