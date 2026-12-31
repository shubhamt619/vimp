import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/native/native_api.g.dart';
import 'package:vimp/src/scene_motion.dart';

import 'fakes.dart';

void main() {
  late FakeBrand brand;
  late FakeExport export;
  setUp(() {
    brand = FakeBrand();
    export = FakeExport();
  });

  Future<void> openApp(WidgetTester tester, [List<MediaKind>? kinds]) => open(
    tester,
    FakeMedia(shared: kinds == null ? null : batchOf(kinds)),
    brand: brand,
    export: export,
  );

  Future<void> openScenes(WidgetTester tester) async {
    await openApp(tester);
    await tapText(tester, 'Your brand');
    await tapText(tester, 'Change', last: true);
    expect(find.text('Use as'), findsOneWidget);
  }

  testWidgets('every choice is kept, and used for the next video', (
    tester,
  ) async {
    await openScenes(tester);
    await tester.tap(find.bySemanticsLabel('White'));
    await tapText(tester, '5x');
    await tapText(tester, 'Pop');
    await tapText(tester, 'Slide up', last: true);
    await tapText(tester, '1 sec');
    await tapText(tester, 'Outro');
    await tapText(tester, 'Done');
    expect(find.text('Before your videos, 1 second'), findsOneWidget);

    await tapText(tester, 'Done');
    await shareWhileOpen(tester, batchOf([MediaKind.video]));
    expect(find.text('Intro'), findsNothing);
    await tapText(tester, 'Save & share');
    final chosen = export.choices.single;
    expect((chosen.intro, chosen.outro), (true, false));
    final scene = chosen.scene!;
    expect(
      (scene.colour, scene.logoSize, scene.animation, scene.seconds),
      (SceneColour.white, SceneLogoSize.x5, SceneAnimation.slideUp, 1),
    );
  });

  testWidgets('closing keeps the old intro and outro', (tester) async {
    await openScenes(tester);
    await tapText(tester, '5x');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Your brand'), findsOneWidget);
    expect(brand.choices.scene!.logoSize, SceneLogoSize.x2);
  });

  testWidgets('the preview plays each change once', (tester) async {
    await openScenes(tester);
    double light() =>
        tester.widget<ScenePicture>(find.byType(ScenePicture)).moment.light;
    expect(light(), 1);
    await tester.tap(find.text('1 sec'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(light(), closeTo(0.5, 0.05));
    await tester.pumpAndSettle();
    expect(light(), 1);
  });

  test('scenes move by the same numbers as SceneMotion.kt', () {
    (double, double, double, double) at(SceneAnimation animation, int ms) {
      final now = sceneMoment(animation, ms, 2000);
      double short(double value) => (value * 1000).round() / 1000;
      return (
        short(now.scale),
        short(now.right),
        short(now.down),
        short(now.light),
      );
    }

    expect(at(SceneAnimation.fade, 0), (1, 0, 0, 0));
    expect(at(SceneAnimation.fade, 300), (1, 0, 0, 0.5));
    expect(at(SceneAnimation.fade, 1850), (1, 0, 0, 0.5));
    expect(at(SceneAnimation.zoom, 1000), (1.05, 0, 0, 1));
    expect(at(SceneAnimation.slideUp, 300), (1, 0, 0.125, 1));
    expect(at(SceneAnimation.slideAcross, 300), (1, 0.125, 0, 1));
    expect(at(SceneAnimation.pop, 0), (0.02, 0, 0, 1));
    expect(at(SceneAnimation.pop, 300), (1.088, 0, 0, 1));
    for (final animation in SceneAnimation.values) {
      expect(at(animation, 2000).$4, 0);
    }
  });

  testWidgets('offers the set-up to someone with only a logo', (tester) async {
    brand = FakeBrand(hasScene: false);
    await openApp(tester, [MediaKind.video]);
    expect(find.text('Use as'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Save & share');
    expect(export.choices.single.scene, isNull);
  });

  testWidgets('photos need no intro and have no logo switch', (tester) async {
    brand = FakeBrand(hasScene: false);
    await openApp(tester, [MediaKind.photo]);
    expect(find.text('Your photo'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    expect(find.text('2.5x'), findsOneWidget);
  });

  testWidgets('the logo can be left out, but not everything', (tester) async {
    await openApp(tester, [MediaKind.video]);
    final save = find.widgetWithText(FilledButton, 'Save & share');
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('2.5x'), findsNothing);
    expect(tester.widget<FilledButton>(save).enabled, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    brand = FakeBrand(hasScene: false);
    await tester.pumpWidget(const SizedBox());
    await openApp(tester, [MediaKind.video]);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.textContaining('nothing to add'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).enabled, isFalse);
  });

  testWidgets('meets the tap size and contrast guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await openScenes(tester);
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

    await openScenes(tester);
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Done');
    await tapText(tester, 'Done');
    await shareWhileOpen(tester, batchOf([MediaKind.video]));
    expect(find.text('Your video'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
