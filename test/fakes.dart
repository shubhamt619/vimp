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
        for (final (size, times) in [
          (LogoSize.x1, 1),
          (LogoSize.x2, 2),
          (LogoSize.x2Half, 2.5),
          (LogoSize.x4, 4),
        ])
          for (final (placement, x, y) in [
            (LogoPlacement.topLeft, 0, 0),
            (LogoPlacement.topRight, 1, 0),
            (LogoPlacement.bottomLeft, 0, 1),
            (LogoPlacement.bottomCentre, 0.5, 1),
            (LogoPlacement.bottomRight, 1, 1),
          ])
            PreviewSpot(
              placement: placement,
              size: size,
              logo: placement == LogoPlacement.topLeft
                  ? LogoSlot.lightVideos
                  : LogoSlot.main,
              left: (width * (0.04 + x * (0.92 - 0.18 * times))).round(),
              top: (width * 0.04 + y * (height - width * (0.08 + 0.18 * times)))
                  .round(),
              width: (width * 0.18 * times).round(),
              height: (width * 0.18 * times).round(),
            ),
      ],
    );
  }
}

SceneStyle sceneStyle() => SceneStyle(
  colour: SceneColour.maroon,
  logoSize: SceneLogoSize.x2,
  animation: SceneAnimation.pop,
  seconds: 3,
);

class FakeBrand extends BrandHostApi {
  FakeBrand({
    bool hasLogo = true,
    bool hasScene = true,
    LogoPlacement placement = LogoPlacement.bottomRight,
  }) : choices = Choices(
         placement: placement,
         size: LogoSize.x1,
         logo: true,
         intro: true,
         outro: true,
         scene: hasScene ? sceneStyle() : null,
       ),
       _logos = {if (hasLogo) LogoSlot.main: onePixel};

  final Map<LogoSlot, Uint8List> _logos;

  Choices choices;

  /// What is wrong with the next logo picked.
  LogoProblem? problem;

  Brand get brand => Brand(
    logo: _logos[LogoSlot.main],
    lightVideoLogo: _logos[LogoSlot.lightVideos],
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

class FakePlayer extends PlayerHostApi {
  bool readable = true;
  final calls = <String>[];

  @override
  Future<PlayerVideo?> openVideo(String uri) async {
    calls.add('open $uri');
    if (!readable) return null;
    return PlayerVideo(textureId: 1, width: 9, height: 16, durationMs: 10000);
  }

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> seekTo(int positionMs) async => calls.add('seek $positionMs');

  @override
  Future<void> closeVideo() async => calls.add('close');

  Future<void> report(
    WidgetTester tester, {
    bool playing = false,
    int positionMs = 0,
    bool failed = false,
  }) => _send(
    tester,
    'PlayerFlutterApi.onPlayerStatus',
    PlayerFlutterApi.pigeonChannelCodec.encodeMessage(<Object?>[
      PlayerStatus(playing: playing, positionMs: positionMs, failed: failed),
    ]),
  );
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
  FakeExport? export,
  FakePlayer? player,
}) async {
  await tester.pumpWidget(
    VimpApp(
      native: Native(
        media: media,
        brand: brand ?? FakeBrand(),
        export: export ?? FakeExport(),
        player: player ?? FakePlayer(),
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
