import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vimp/src/app.dart';
import 'package:vimp/src/native/native.dart';
import 'package:vimp/src/native/native_api.g.dart';

final onePixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

/// 400 pixels wide and 1600 tall.
final tallPicture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAZAAAAZAAQAAAAB/XSnAAAAAZklEQVR42u3BMQEAAADCoPVP'
  'bQlPoAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
  'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA+Bj7PAAFxjje8AAAAAElFTkSuQmCC',
);

class FakeMedia extends MediaHostApi {
  FakeMedia({this.shared, this.picked, this.readable = true, this.picture});

  final MediaBatch? shared;
  final MediaBatch? picked;
  final bool readable;
  final Uint8List? picture;

  @override
  Future<MediaBatch?> takeInitialShare() async => shared;

  @override
  Future<MediaBatch?> pickMedia() async => picked;

  @override
  Future<Uint8List?> loadPreview(String uri, MediaKind kind, int size) async =>
      readable ? picture ?? onePixel : null;

  @override
  Future<LogoPreview?> loadLogoPreview(MediaItem item, int maxSize) async {
    if (!readable) return null;
    final (width, height) = picture == null ? (900, 1000) : (400, 1600);
    return LogoPreview(
      picture: picture ?? onePixel,
      width: width,
      height: height,
      spots: [
        for (final (placement, left, top) in [
          (LogoPlacement.topLeft, 0.04, 0.04),
          (LogoPlacement.topRight, 0.78, 0.04),
          (LogoPlacement.bottomLeft, 0.04, 0.8),
          (LogoPlacement.bottomCentre, 0.41, 0.8),
          (LogoPlacement.bottomRight, 0.78, 0.8),
        ])
          PreviewSpot(
            placement: placement,
            logo: placement == LogoPlacement.topLeft
                ? LogoSlot.lightVideos
                : LogoSlot.main,
            left: (width * left).round(),
            top: (height * top).round(),
            width: (width * 0.18).round(),
            height: (width * 0.18).round(),
          ),
      ],
    );
  }
}

class FakeBrand extends BrandHostApi {
  FakeBrand({
    bool hasLogo = true,
    bool hasScenes = false,
    LogoPlacement placement = LogoPlacement.bottomRight,
  }) : choices = Choices(
         placement: placement,
         logo: true,
         intro: true,
         outro: true,
       ),
       scenes = {
         if (hasScenes)
           for (final slot in SceneSlot.values) slot: 3000,
       },
       _logos = {if (hasLogo) LogoSlot.main: onePixel};

  final Map<LogoSlot, Uint8List> _logos;

  /// The length of each scene, in milliseconds.
  final Map<SceneSlot, int> scenes;

  Choices choices;

  /// What is wrong with the next logo picked.
  LogoProblem? problem;

  Scene? _scene(SceneSlot slot) => switch (scenes[slot]) {
    null => null,
    final length => Scene(picture: onePixel, durationMs: length),
  };

  Brand get brand => Brand(
    logo: _logos[LogoSlot.main],
    lightVideoLogo: _logos[LogoSlot.lightVideos],
    intro: _scene(SceneSlot.intro),
    outro: _scene(SceneSlot.outro),
    choices: choices,
  );

  @override
  Future<Brand> loadBrand() async => brand;

  @override
  Future<LogoPick?> pickLogo(LogoSlot slot) async {
    if (problem == null) _logos[slot] = onePixel;
    return LogoPick(brand: brand, problem: problem);
  }

  @override
  Future<Brand> removeLogo(LogoSlot slot) async {
    _logos.remove(slot);
    return brand;
  }

  @override
  Future<void> setChoices(Choices choices) async => this.choices = choices;
}

class FakeScenes extends SceneHostApi {
  FakeScenes(this._brand, {this.durationMs = 10000, this.problem});

  final FakeBrand _brand;
  final int durationMs;
  SceneProblem? problem;
  final played = <(int, int)>[];
  final saved = <(SceneSlot, int, int)>[];
  bool open = false;

  @override
  Future<ScenePick?> pickScene() async => problem == null
      ? ScenePick(
          source: SceneSource(
            uri: 'content://media/scene',
            durationMs: durationMs,
            width: 1080,
            height: 1920,
          ),
        )
      : ScenePick(problem: problem);

  @override
  Future<Uint8List?> loadFrame(String uri, int timeMs) async => onePixel;

  @override
  Future<int> openPlayer(String uri) async {
    open = true;
    return 1;
  }

  @override
  Future<void> playPart(int startMs, int lengthMs) async =>
      played.add((startMs, lengthMs));

  @override
  Future<void> closePlayer() async => open = false;

  @override
  Future<Brand> saveScene(
    SceneSlot slot,
    String uri,
    int startMs,
    int lengthMs,
  ) async {
    saved.add((slot, startMs, lengthMs));
    _brand.scenes[slot] = lengthMs;
    return _brand.brand;
  }

  @override
  Future<Brand> removeScene(SceneSlot slot) async {
    _brand.scenes.remove(slot);
    return _brand.brand;
  }
}

/// Each export waits until the test calls [finish].
class FakeExport extends ExportHostApi {
  /// What the phone says about the save that is running or finished.
  SaveStatus? status;
  SaveCheck check = SaveCheck(longestMs: 5000);
  final choices = <Choices>[];
  List<MediaItem>? shared;
  int cancels = 0;

  /// Reports progress on the current item, or its result and the next item.
  Future<void> report(
    WidgetTester tester, {
    int percent = 0,
    ExportOutcome? outcome,
  }) async {
    final before = status!;
    final results = [
      ...before.results,
      if (outcome != null)
        ExportResult(
          outcome: outcome,
          uri: outcome == ExportOutcome.saved
              ? 'content://gallery/${before.results.length}'
              : null,
        ),
    ];
    status = SaveStatus(
      items: before.items,
      results: results,
      percent: percent,
      running:
          results.length < before.items.length &&
          outcome != ExportOutcome.cancelled &&
          outcome != ExportOutcome.noSpace,
    );
    await _send(
      tester,
      'ExportFlutterApi.onSaveStatus',
      ExportFlutterApi.pigeonChannelCodec.encodeMessage(<Object?>[status]),
    );
  }

  Future<void> finish(WidgetTester tester, ExportOutcome outcome) =>
      report(tester, outcome: outcome);

  @override
  Future<SaveCheck> checkSave(List<MediaItem> items) async => check;

  @override
  Future<void> startSave(List<MediaItem> items, Choices choices) async {
    this.choices.add(choices);
    status = SaveStatus(items: items, results: [], percent: 0, running: true);
  }

  @override
  Future<SaveStatus?> saveStatus() async => status;

  @override
  Future<void> cancelSave() async => cancels++;

  @override
  Future<void> clearSave() async => status = null;

  @override
  Future<void> shareSaved(List<MediaItem> items) async => shared = items;
}

MediaBatch batchOf(List<MediaKind> kinds, {int skipped = 0}) => MediaBatch(
  items: [
    for (final (index, kind) in kinds.indexed)
      MediaItem(uri: 'content://media/$index', kind: kind),
  ],
  skipped: skipped,
);

Future<void> open(
  WidgetTester tester,
  FakeMedia media, {
  FakeBrand? brand,
  FakeScenes? scenes,
  FakeExport? export,
}) async {
  final fakeBrand = brand ?? FakeBrand();
  await tester.pumpWidget(
    VimpApp(
      native: Native(
        media: media,
        brand: fakeBrand,
        scenes: scenes ?? FakeScenes(fakeBrand),
        export: export ?? FakeExport(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapText(
  WidgetTester tester,
  String text, {
  bool last = false,
}) async {
  final found = last ? find.text(text).last : find.text(text);
  await tester.ensureVisible(found);
  await tester.pumpAndSettle();
  await tester.tap(found);
  await tester.pumpAndSettle();
}

/// Sends a share the way the Kotlin code does while the app is open.
Future<void> shareWhileOpen(WidgetTester tester, MediaBatch batch) => _send(
  tester,
  'ShareFlutterApi.onShare',
  ShareFlutterApi.pigeonChannelCodec.encodeMessage(<Object?>[batch]),
);

/// Taps save, and waits for the first progress.
Future<void> startSaving(WidgetTester tester, FakeExport export) async {
  await tapText(tester, 'Save & share');
  await export.report(tester);
}

Future<void> _send(WidgetTester tester, String method, ByteData? data) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'dev.flutter.pigeon.vimp.$method',
    data,
    (_) {},
  );
  await tester.pumpAndSettle();
}
