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

@FlutterApi()
abstract class ShareFlutterApi {
  /// Called when something is shared while the app is already open.
  void onShare(MediaBatch batch);
}
