import 'dart:async';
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
  FakeBrand({bool hasLogo = true, this.placement = LogoPlacement.bottomRight})
    : _logos = {if (hasLogo) LogoSlot.main: onePixel};

  final Map<LogoSlot, Uint8List> _logos;

  LogoPlacement placement;

  /// What is wrong with the next logo picked.
  LogoProblem? problem;

  Brand get _brand => Brand(
    logo: _logos[LogoSlot.main],
    lightVideoLogo: _logos[LogoSlot.lightVideos],
    placement: placement,
  );

  @override
  Future<Brand> loadBrand() async => _brand;

  @override
  Future<LogoPick?> pickLogo(LogoSlot slot) async {
    if (problem == null) _logos[slot] = onePixel;
    return LogoPick(brand: _brand, problem: problem);
  }

  @override
  Future<Brand> removeLogo(LogoSlot slot) async {
    _logos.remove(slot);
    return _brand;
  }

  @override
  Future<void> setPlacement(LogoPlacement placement) async =>
      this.placement = placement;
}

/// Each export waits until the test calls [finish].
class FakeExport extends ExportHostApi {
  final exported = <String>[];
  final placements = <LogoPlacement>[];
  List<MediaItem>? shared;
  int cancels = 0;
  Completer<ExportResult>? _running;

  void finish(ExportOutcome outcome) => _running!.complete(
    ExportResult(
      outcome: outcome,
      uri: outcome == ExportOutcome.saved ? 'content://gallery/new' : null,
    ),
  );

  @override
  Future<ExportResult> export(MediaItem item, LogoPlacement placement) {
    exported.add(item.uri);
    placements.add(placement);
    return (_running = Completer()).future;
  }

  @override
  Future<void> cancelExport() async {
    cancels++;
    finish(ExportOutcome.cancelled);
  }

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
}) async {
  await tester.pumpWidget(
    VimpApp(
      native: Native(
        media: media,
        brand: brand ?? FakeBrand(),
        export: export ?? FakeExport(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Sends a share the way the Kotlin code does while the app is open.
Future<void> shareWhileOpen(WidgetTester tester, MediaBatch batch) => _send(
  tester,
  'ShareFlutterApi.onShare',
  ShareFlutterApi.pigeonChannelCodec.encodeMessage(<Object?>[batch]),
);

Future<void> reportProgress(WidgetTester tester, int percent) => _send(
  tester,
  'ExportFlutterApi.onProgress',
  ExportFlutterApi.pigeonChannelCodec.encodeMessage(<Object?>[percent]),
);

Future<void> _send(WidgetTester tester, String method, ByteData? data) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'dev.flutter.pigeon.vimp.$method',
    data,
    (_) {},
  );
  await tester.pumpAndSettle();
}
