import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/native/native_api.g.dart';

import 'fakes.dart';

void main() {
  late FakeBrand brand;
  late FakeScenes scenes;
  late FakeExport export;
  setUp(() {
    brand = FakeBrand();
    scenes = FakeScenes(brand);
    export = FakeExport();
  });

  Future<void> openApp(WidgetTester tester, [List<MediaKind>? kinds]) => open(
    tester,
    FakeMedia(shared: kinds == null ? null : batchOf(kinds)),
    brand: brand,
    scenes: scenes,
    export: export,
  );

  Future<void> openChooser(WidgetTester tester, String button) async {
    await openApp(tester);
    await tapText(tester, 'Your brand');
    await tapText(tester, button);
  }

  testWidgets('drags to a part of a video and uses it as the intro', (
    tester,
  ) async {
    await openChooser(tester, 'Add an intro');
    expect(find.text('Choose your intro'), findsOneWidget);
    expect(scenes.played, [(0, 3000)]);

    // One second is 56 wide.
    await tester.drag(find.byType(ListView), const Offset(-112, 0));
    await tester.pumpAndSettle();
    expect(scenes.played.last.$1, closeTo(2000, 400));

    await tapText(tester, '4 seconds');
    await tapText(tester, 'Use these 4 seconds');
    expect(scenes.saved.single.$1, SceneSlot.intro);
    expect(scenes.saved.single.$3, 4000);
    expect(scenes.open, isFalse);

    expect(find.text('Your brand'), findsOneWidget);
    expect(find.text('4 seconds'), findsOneWidget);
    await tapText(tester, 'Remove', last: true);
    expect(find.text('Add an intro'), findsOneWidget);
  });

  testWidgets('a scene can never run past the end of the video', (
    tester,
  ) async {
    await openChooser(tester, 'Add an outro');
    await tester.fling(find.byType(ListView), const Offset(-900, 0), 5000);
    await tester.pumpAndSettle();
    expect(scenes.played.last, (7000, 3000));
    await tapText(tester, '4 seconds');
    expect(scenes.played.last, (6000, 4000));
  });

  testWidgets('a short video offers only the lengths it has', (tester) async {
    scenes = FakeScenes(brand, durationMs: 3021);
    await openChooser(tester, 'Add an outro');
    expect(find.text('2 seconds'), findsOneWidget);
    expect(find.text('3 seconds'), findsOneWidget);
    expect(find.text('4 seconds'), findsNothing);
  });

  testWidgets('explains every reason to refuse a scene', (tester) async {
    await openApp(tester);
    await tapText(tester, 'Your brand');
    const words = {
      SceneProblem.notMp4: "isn't an MP4",
      SceneProblem.tooSmall: '720p or better. ',
      SceneProblem.tooShort: 'too short',
      SceneProblem.unreadable: "can't open that video",
    };
    expect(words.keys, unorderedEquals(SceneProblem.values));
    for (final MapEntry(key: problem, value: expected) in words.entries) {
      scenes.problem = problem;
      await tapText(tester, 'Add an intro');
      expect(
        find.textContaining(expected.trim()),
        findsAtLeastNWidgets(1),
        reason: '$problem',
      );
    }
  });

  testWidgets('each switch is one tap and is remembered', (tester) async {
    brand = FakeBrand(hasScenes: true);
    final semantics = tester.ensureSemantics();
    await openApp(tester, [MediaKind.video]);
    expect(
      find.bySemanticsLabel('Order: intro, your video, outro'),
      findsOneWidget,
    );

    await tapText(tester, 'Intro');
    expect(find.bySemanticsLabel('Order: your video, outro'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Intro')),
      isSemantics(hasToggledState: true, isToggled: false),
    );
    expect(brand.choices.intro, isFalse);

    await tapText(tester, 'Logo');
    expect(find.bySemanticsLabel(RegExp('^Logo in')), findsNothing);
    await tapText(tester, 'Save & share');
    final chosen = export.choices.single;
    expect((chosen.intro, chosen.logo, chosen.outro), (false, false, true));
    semantics.dispose();
  });

  testWidgets('a missing intro offers to add one and never blocks saving', (
    tester,
  ) async {
    await openApp(tester, [MediaKind.video]);
    final save = find.widgetWithText(FilledButton, 'Save & share');
    expect(tester.widget<FilledButton>(save).enabled, isTrue);
    await tapText(tester, 'Intro');
    expect(find.text('Your brand'), findsOneWidget);
    expect(find.text('Add an intro'), findsOneWidget);
  });

  testWidgets('says so when everything is off', (tester) async {
    await openApp(tester, [MediaKind.video]);
    await tapText(tester, 'Logo');
    expect(find.textContaining('nothing to add'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save & share');
    expect(tester.widget<FilledButton>(save).enabled, isFalse);
  });

  testWidgets('photos have no switches and keep their logo', (tester) async {
    brand = FakeBrand(hasScenes: true)
      ..choices = Choices(
        placement: LogoPlacement.topLeft,
        logo: false,
        intro: false,
        outro: false,
      );
    final semantics = tester.ensureSemantics();
    await openApp(tester, [MediaKind.photo]);
    expect(find.text('Intro'), findsNothing);
    expect(find.bySemanticsLabel('Logo in the top left'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save & share');
    expect(tester.widget<FilledButton>(save).enabled, isTrue);
    semantics.dispose();
  });

  testWidgets('the strip works with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await openChooser(tester, 'Add an intro');
    final strip = find.semantics.byLabel('Start of the scene');
    tester.semantics.increase(strip);
    await tester.pumpAndSettle();
    expect(scenes.played.last, (1000, 3000));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });

  testWidgets('fits a small phone with very large text', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    brand = FakeBrand(hasScenes: true);
    scenes = FakeScenes(brand);
    await openApp(tester, [MediaKind.video]);
    expect(tester.takeException(), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapText(tester, 'Your brand');
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Change', last: true);
    expect(find.text('Choose your outro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
