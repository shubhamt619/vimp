import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/native/native_api.g.dart';

import 'fakes.dart';

void main() {
  late FakeExport export;
  setUp(() => export = FakeExport());

  Future<void> openWith(WidgetTester tester, List<MediaKind> kinds) =>
      open(tester, FakeMedia(shared: batchOf(kinds)), export: export);

  testWidgets('saves a video, shows progress, then shares it', (tester) async {
    await openWith(tester, [MediaKind.video]);
    await tapText(tester, 'Save & share');
    await reportProgress(tester, 42);
    expect(find.text('Making your copy: 42%'), findsOneWidget);

    export.finish(ExportOutcome.saved);
    await tester.pumpAndSettle();
    expect(find.text('Saved to your gallery'), findsOneWidget);

    await tapText(tester, 'Share now');
    expect(export.shared!.single.uri, 'content://gallery/new');

    await tapText(tester, 'Done');
    expect(find.text('Choose a video or photo'), findsOneWidget);
  });

  testWidgets(
    'saves videos and photos together and says when one could not be',
    (tester) async {
      await openWith(tester, [
        MediaKind.video,
        MediaKind.photo,
        MediaKind.photo,
      ]);
      await tapText(tester, 'Save & share');
      expect(find.text('1 of 3: 0%'), findsOneWidget);

      for (final outcome in [
        ExportOutcome.saved,
        ExportOutcome.unsupported,
        ExportOutcome.saved,
      ]) {
        export.finish(outcome);
        await tester.pumpAndSettle();
      }
      expect(export.exported, [
        'content://media/0',
        'content://media/1',
        'content://media/2',
      ]);
      expect(find.text('2 saved to your gallery'), findsOneWidget);
      expect(find.text("1 file wasn't saved."), findsOneWidget);

      await tapText(tester, 'Share now');
      expect(
        [for (final item in export.shared!) item.kind],
        [MediaKind.video, MediaKind.photo],
      );
    },
  );

  testWidgets('a tall video leaves room for the save button', (tester) async {
    await open(
      tester,
      FakeMedia(
        shared: batchOf([MediaKind.video, MediaKind.video]),
        picture: tallPicture,
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        MemoryImage(tallPicture),
        tester.element(find.byType(Scaffold)),
      ),
    );
    await tester.pumpAndSettle();

    final screen = tester.getRect(find.byType(Scaffold));
    final button = tester.getRect(find.byType(FilledButton));
    expect(button.bottom, lessThanOrEqualTo(screen.bottom));
  });

  testWidgets('cancel goes back to the video', (tester) async {
    await openWith(tester, [MediaKind.video, MediaKind.video]);
    await tapText(tester, 'Save & share');
    await tapText(tester, 'Cancel');

    expect(export.exported, hasLength(1));
    expect(find.text('Save & share'), findsOneWidget);
  });

  testWidgets('explains why a video was not saved', (tester) async {
    await openWith(tester, [MediaKind.video]);
    for (final (outcome, words) in [
      (ExportOutcome.noStoragePermission, 'needs permission'),
      (ExportOutcome.noSpace, 'phone is full'),
      (ExportOutcome.unsupported, "can't open this video"),
      (ExportOutcome.failed, "wasn't saved"),
    ]) {
      await tapText(tester, 'Save & share');
      export.finish(outcome);
      await tester.pumpAndSettle();
      expect(find.textContaining(words), findsOneWidget);
    }
  });

  testWidgets('a new share stops the save and says so', (tester) async {
    await openWith(tester, [MediaKind.video]);
    await tapText(tester, 'Save & share');
    await shareWhileOpen(tester, batchOf([MediaKind.video, MediaKind.video]));

    expect(export.cancels, 1);
    expect(find.text('2 videos'), findsOneWidget);
    expect(find.textContaining('last save was stopped'), findsOneWidget);
    expect(find.text('Save & share'), findsOneWidget);
  });

  testWidgets('talks about a photo when a photo was not saved', (tester) async {
    await openWith(tester, [MediaKind.photo]);
    await tapText(tester, 'Save & share');
    export.finish(ExportOutcome.failed);
    await tester.pumpAndSettle();
    expect(find.textContaining("Your photo wasn't saved"), findsOneWidget);
  });

  testWidgets('fits a small phone with very large text', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await openWith(tester, [MediaKind.video, MediaKind.video]);
    await tapText(tester, 'Save & share');
    expect(tester.takeException(), isNull);
    export.finish(ExportOutcome.saved);
    await tester.pumpAndSettle();
    export.finish(ExportOutcome.failed);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
