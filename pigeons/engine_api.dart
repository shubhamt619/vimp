import 'package:pigeon/pigeon.dart';

// The typed bridge between Dart and Kotlin. After changing this file, run:
//   dart run pigeon --input pigeons/engine_api.dart
@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/engine/engine_api.g.dart',
    dartPackageName: 'vimp',
    kotlinOut:
        'android/app/src/main/kotlin/io/github/shubhamt619/vimp/EngineApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'io.github.shubhamt619.vimp'),
  ),
)
class EngineInfo {
  EngineInfo({required this.media3Version, required this.androidSdk});

  final String media3Version;
  final int androidSdk;
}

@HostApi()
abstract class EngineHostApi {
  EngineInfo getEngineInfo();
}
