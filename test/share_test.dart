import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/native/native_api.g.dart';

import 'fakes.dart';

const _start = 'Put your logo on a video';

void main() {
  testWidgets('opens the video that was shared', (tester) async {
    await open(tester, FakeMedia(shared: batchOf([MediaKind.video])));

    expect(find.text('Your video'), findsOneWidget);
    // The video, the logo on it, and the strip that shows the order.
    expect(find.byType(Image), findsNWidgets(3));
  });

  testWidgets('a second share replaces the first', (tester) async {
    await open(tester, FakeMedia(shared: batchOf([MediaKind.video])));
    await shareWhileOpen(tester, batchOf([MediaKind.photo, MediaKind.photo]));

    expect(find.text('Your video'), findsNothing);
    expect(find.text('2 photos'), findsOneWidget);
  });

  testWidgets('says so when nothing shared can be used', (tester) async {
    await open(tester, FakeMedia(shared: batchOf([], skipped: 1)));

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
    await open(tester, FakeMedia(shared: batchOf([], skipped: 1)));
    await shareWhileOpen(tester, batchOf([MediaKind.video]));

    expect(find.text('Your video'), findsOneWidget);
    expect(find.textContaining('Pick one of those'), findsNothing);
  });

  testWidgets('says how many files were left out', (tester) async {
    await open(
      tester,
      FakeMedia(
        shared: batchOf([MediaKind.video, MediaKind.photo], skipped: 2),
      ),
    );

    expect(find.text('2 videos and photos'), findsOneWidget);
    expect(
      find.text("2 files were left out. They aren't videos or photos."),
      findsOneWidget,
    );
  });

  testWidgets('explains when a file cannot be opened', (tester) async {
    await open(
      tester,
      FakeMedia(shared: batchOf([MediaKind.video]), readable: false),
    );

    expect(
      find.text("This file can't be opened. It may be damaged or deleted."),
      findsOneWidget,
    );
  });

  testWidgets('picks from inside the app, and back returns to the start', (
    tester,
  ) async {
    await open(tester, FakeMedia(picked: batchOf([MediaKind.photo])));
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

    await open(tester, FakeMedia());
    expect(tester.takeException(), isNull);

    await shareWhileOpen(tester, batchOf([MediaKind.video, MediaKind.photo]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('meets the tap size and contrast guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, FakeMedia());

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
