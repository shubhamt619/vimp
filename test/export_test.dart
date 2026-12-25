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
    await startSaving(tester, export);
    await export.report(tester, percent: 42);
    expect(find.text('Making your copy: 42%'), findsOneWidget);
    expect(find.textContaining('can leave the app'), findsOneWidget);
    expect(find.byTooltip('Close'), findsNothing);

    await export.finish(tester, ExportOutcome.saved);
    expect(find.text('Saved to your gallery'), findsOneWidget);
    await tapText(tester, 'Share now');
    expect(export.shared!.single.uri, 'content://gallery/0');

    await tapText(tester, 'Done');
    expect(find.text('Choose a video or photo'), findsOneWidget);
    expect(export.status, isNull);
  });

  testWidgets('one failure in a group is marked, with its reason', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openWith(tester, [MediaKind.video, MediaKind.photo, MediaKind.photo]);
    await startSaving(tester, export);
    expect(find.text('1 of 3: 0%'), findsOneWidget);
    await export.finish(tester, ExportOutcome.saved);
    expect(find.text('2 of 3: 0%'), findsOneWidget);
    await export.finish(tester, ExportOutcome.missing);
    await export.finish(tester, ExportOutcome.saved);

    expect(find.text('2 saved to your gallery'), findsOneWidget);
    expect(find.textContaining("1 file wasn't saved"), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Photo 2, not saved'));
    await tester.pumpAndSettle();
    expect(find.textContaining("photo can't be found"), findsOneWidget);

    await tapText(tester, 'Share now');
    expect(
      [for (final item in export.shared!) item.kind],
      [MediaKind.video, MediaKind.photo],
    );
    semantics.dispose();
  });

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

  testWidgets('a photo that is saved at once needs no progress', (
    tester,
  ) async {
    await openWith(tester, [MediaKind.photo, MediaKind.photo]);
    await tapText(tester, 'Save & share');
    await export.finish(tester, ExportOutcome.unsupported);
    await export.finish(tester, ExportOutcome.unsupported);
    final save = find.widgetWithText(FilledButton, 'Save & share');
    expect(tester.widget<FilledButton>(save).enabled, isTrue);
    expect(find.textContaining("can't open this photo"), findsOneWidget);
  });

  testWidgets('cancel goes back to the video', (tester) async {
    await openWith(tester, [MediaKind.video, MediaKind.video]);
    await startSaving(tester, export);
    await tapText(tester, 'Cancel');
    expect(export.cancels, 1);
    await export.finish(tester, ExportOutcome.cancelled);
    expect(find.text('Save & share'), findsOneWidget);
  });

  testWidgets('cancel keeps what is already saved', (tester) async {
    await openWith(tester, List.filled(3, MediaKind.video));
    await startSaving(tester, export);
    await export.finish(tester, ExportOutcome.saved);
    await export.finish(tester, ExportOutcome.cancelled);
    expect(find.text('Saved to your gallery'), findsOneWidget);
    expect(find.text('Stopped before 2 files were saved.'), findsOneWidget);
  });

  testWidgets('explains why a video was not saved', (tester) async {
    await openWith(tester, [MediaKind.video]);
    for (final (outcome, words) in [
      (ExportOutcome.noSpace, 'phone is full'),
      (ExportOutcome.missing, "can't be found"),
      (ExportOutcome.unsupported, "can't open this video"),
      (ExportOutcome.failed, "wasn't saved"),
    ]) {
      await startSaving(tester, export);
      await export.finish(tester, outcome);
      expect(find.textContaining(words), findsOneWidget);
    }
  });

  testWidgets('says so when a save can not start', (tester) async {
    await openWith(tester, [MediaKind.video]);
    for (final (outcome, words) in [
      (ExportOutcome.noStoragePermission, 'needs permission'),
      (ExportOutcome.noSpace, 'phone is full'),
    ]) {
      export.check = SaveCheck(problem: outcome, longestMs: 0);
      await tapText(tester, 'Save & share');
      expect(find.textContaining(words), findsOneWidget);
    }
    expect(export.status, isNull);
  });

  testWidgets('asks before saving a video over 10 minutes', (tester) async {
    export.check = SaveCheck(longestMs: 14 * 60 * 1000);
    await openWith(tester, [MediaKind.video]);
    await tapText(tester, 'Save & share');
    expect(find.text('This video is 14 minutes long'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(export.status, isNull);

    await tapText(tester, 'Save & share');
    await tapText(tester, 'Save anyway');
    expect(export.status!.running, isTrue);
  });

  testWidgets('comes back to a save that is still running', (tester) async {
    export.status = SaveStatus(
      items: batchOf([MediaKind.video, MediaKind.video]).items,
      results: [ExportResult(outcome: ExportOutcome.saved, uri: 'content://1')],
      percent: 30,
      running: true,
    );
    await open(tester, FakeMedia(), export: export);
    expect(find.text('2 of 2: 30%'), findsOneWidget);
    await export.finish(tester, ExportOutcome.saved);
    expect(find.text('2 saved to your gallery'), findsOneWidget);
  });

  testWidgets('something shared during a save waits its turn', (tester) async {
    await openWith(tester, [MediaKind.video]);
    await startSaving(tester, export);
    await shareWhileOpen(tester, batchOf([MediaKind.video, MediaKind.video]));
    expect(export.cancels, 0);
    expect(find.textContaining('opens next'), findsOneWidget);

    await export.finish(tester, ExportOutcome.saved);
    expect(find.text('Saved to your gallery'), findsOneWidget);
    expect(find.textContaining('opens next'), findsNothing);
    await tapText(tester, 'Done');
    expect(find.text('2 videos'), findsOneWidget);
  });

  testWidgets('talks about a photo when a photo was not saved', (tester) async {
    await openWith(tester, [MediaKind.photo]);
    await startSaving(tester, export);
    await export.finish(tester, ExportOutcome.failed);
    expect(find.textContaining("Your photo wasn't saved"), findsOneWidget);
  });

  testWidgets('fits a small phone with very large text', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await openWith(tester, [MediaKind.video, MediaKind.video]);
    await startSaving(tester, export);
    expect(tester.takeException(), isNull);
    await export.finish(tester, ExportOutcome.saved);
    await export.finish(tester, ExportOutcome.failed);
    expect(tester.takeException(), isNull);
  });
}
