import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/app.dart';
import 'package:vimp/src/native/native_api.g.dart';

final _onePixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

class _FakeMedia extends MediaHostApi {
  _FakeMedia({this.shared, this.picked, this.readable = true});

  MediaBatch? shared;
  final MediaBatch? picked;
  final bool readable;

  @override
  Future<MediaBatch?> takeInitialShare() async => shared;

  @override
  Future<MediaBatch?> pickMedia() async => picked;

  @override
  Future<Uint8List?> loadPreview(String uri, MediaKind kind, int size) async =>
      readable ? _onePixel : null;
}

MediaBatch _batch(List<MediaKind> kinds, {int skipped = 0}) => MediaBatch(
  items: [
    for (final (index, kind) in kinds.indexed)
      MediaItem(uri: 'content://media/$index', kind: kind),
  ],
  skipped: skipped,
);

Future<void> _open(WidgetTester tester, _FakeMedia media) async {
  await tester.pumpWidget(VimpApp(media: media));
  await tester.pumpAndSettle();
}

/// Sends a share the way the Kotlin code does while the app is open.
Future<void> _shareWhileOpen(WidgetTester tester, MediaBatch batch) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'dev.flutter.pigeon.vimp.ShareFlutterApi.onShare',
    ShareFlutterApi.pigeonChannelCodec.encodeMessage(<Object?>[batch]),
    (_) {},
  );
  await tester.pumpAndSettle();
}

const _start = 'Put your logo on a video';

void main() {
  testWidgets('opens the video that was shared', (tester) async {
    await _open(tester, _FakeMedia(shared: _batch([MediaKind.video])));

    expect(find.text('Your video'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('a second share replaces the first', (tester) async {
    await _open(tester, _FakeMedia(shared: _batch([MediaKind.video])));
    await _shareWhileOpen(tester, _batch([MediaKind.photo, MediaKind.photo]));

    expect(find.text('Your video'), findsNothing);
    expect(find.text('2 photos'), findsOneWidget);
  });

  testWidgets('says so when nothing shared can be used', (tester) async {
    await _open(tester, _FakeMedia(shared: _batch([], skipped: 1)));

    expect(find.text(_start), findsOneWidget);
    expect(
      find.text(
        'Vimp works with videos and photos. Pick one of those and try again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a good share clears the message about a bad one', (
    tester,
  ) async {
    await _open(tester, _FakeMedia(shared: _batch([], skipped: 1)));
    await _shareWhileOpen(tester, _batch([MediaKind.video]));

    expect(find.text('Your video'), findsOneWidget);
    expect(find.textContaining('Pick one of those'), findsNothing);
  });

  testWidgets('says how many files were left out', (tester) async {
    await _open(
      tester,
      _FakeMedia(
        shared: _batch([MediaKind.video, MediaKind.photo], skipped: 2),
      ),
    );

    expect(find.text('2 videos and photos'), findsOneWidget);
    expect(
      find.text("2 files were left out. They aren't videos or photos."),
      findsOneWidget,
    );
  });

  testWidgets('explains when a file cannot be opened', (tester) async {
    await _open(
      tester,
      _FakeMedia(shared: _batch([MediaKind.video]), readable: false),
    );

    expect(
      find.text("This file can't be opened. It may be damaged or deleted."),
      findsOneWidget,
    );
  });

  testWidgets('picks from inside the app, and back returns to the start', (
    tester,
  ) async {
    await _open(tester, _FakeMedia(picked: _batch([MediaKind.photo])));
    await tester.tap(find.text('Choose a video or photo'));
    await tester.pumpAndSettle();
    expect(find.text('Your photo'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_start), findsOneWidget);
  });

  testWidgets('fits a small phone with very large text', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await _open(tester, _FakeMedia());
    expect(tester.takeException(), isNull);

    await _shareWhileOpen(tester, _batch([MediaKind.video, MediaKind.photo]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('meets the tap size and contrast guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _FakeMedia());

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
