import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/native/native_api.g.dart';

import 'fakes.dart';

void main() {
  late FakeExport export;
  late FakePlayer player;
  setUp(() {
    export = FakeExport();
    player = FakePlayer();
  });

  /// Opens the share screen with [kinds] saved.
  Future<void> openSaved(WidgetTester tester, List<MediaKind> kinds) async {
    await open(
      tester,
      FakeMedia(shared: batchOf(kinds)),
      export: export,
      player: player,
    );
    await startSaving(tester, export);
    for (final _ in kinds) {
      await export.finish(tester, ExportOutcome.saved);
    }
    expect(find.text('Share now'), findsOneWidget);
  }

  Future<void> tapVideo(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pumpAndSettle();
  }

  testWidgets('plays, pauses and moves through the saved video', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openSaved(tester, [MediaKind.video]);
    expect(player.calls, isEmpty);
    expect(find.byType(Texture), findsNothing);

    await tapVideo(tester, 'Play');
    expect(player.calls, ['open content://gallery/0', 'play']);
    expect(find.byType(Texture), findsOneWidget);
    await player.report(tester, playing: true, positionMs: 5000);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 5000);
    expect(find.byIcon(Icons.play_arrow), findsNothing);

    await tapVideo(tester, 'Pause');
    expect(player.calls.last, 'pause');
    await player.report(tester, positionMs: 5000);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    expect(player.calls.last, 'seek 5000');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    await tapText(tester, 'Done');
    expect(player.calls.last, 'close');
    semantics.dispose();
  });

  testWidgets('stops when another file is chosen, and photos do not play', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openSaved(tester, [MediaKind.video, MediaKind.photo]);
    await tapVideo(tester, 'Play');
    await tapVideo(tester, 'Photo 2');
    expect(player.calls.last, 'close');
    expect(find.bySemanticsLabel('Play'), findsNothing);
    semantics.dispose();
  });

  testWidgets(
    'every video in a group gets the same choices and can be played',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await openSaved(tester, List.filled(3, MediaKind.video));
      final choices = export.choices.single;
      expect((choices.intro, choices.outro), (true, true));
      expect(choices.scene, isNotNull);

      await tapVideo(tester, 'Play');
      await tapVideo(tester, 'Video 3');
      await tapVideo(tester, 'Play');
      expect(player.calls, [
        'open content://gallery/0',
        'play',
        'close',
        'open content://gallery/2',
        'play',
      ]);
      await tapText(tester, 'Share now');
      expect(export.shared, hasLength(3));
      semantics.dispose();
    },
  );

  testWidgets('a video that does not play can still be shared', (tester) async {
    final semantics = tester.ensureSemantics();
    player.readable = false;
    await openSaved(tester, [MediaKind.video]);
    await tapVideo(tester, 'Play');
    expect(find.textContaining("can't play this video"), findsOneWidget);
    await tapText(tester, 'Share now');
    expect(export.shared, hasLength(1));
    semantics.dispose();
  });
}
