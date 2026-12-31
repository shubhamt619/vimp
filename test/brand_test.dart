import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/native/native_api.g.dart';

import 'fakes.dart';

void main() {
  testWidgets('the first video waits for a logo, then an intro and outro', (
    tester,
  ) async {
    final brand = FakeBrand(hasLogo: false, hasScene: false);
    await open(
      tester,
      FakeMedia(shared: batchOf([MediaKind.video])),
      brand: brand,
    );
    expect(find.text('Your brand'), findsOneWidget);

    await tapText(tester, 'Add logo');
    await tapText(tester, 'Next');
    expect(find.text('Use as'), findsOneWidget);
    await tapText(tester, 'Done');
    expect(brand.choices.scene!.colour, SceneColour.black);
    expect(find.text('Your video'), findsOneWidget);
    expect(find.text('Save & share'), findsOneWidget);
  });

  testWidgets('leaving without a logo asks for one instead of saving', (
    tester,
  ) async {
    await open(
      tester,
      FakeMedia(shared: batchOf([MediaKind.video])),
      brand: FakeBrand(hasLogo: false),
    );
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Your video'), findsOneWidget);
    expect(find.text('Save & share'), findsNothing);
    await tapText(tester, 'Add logo');
    expect(find.text('Your brand'), findsOneWidget);
  });

  testWidgets('explains every reason to refuse a logo', (tester) async {
    final brand = FakeBrand(hasLogo: false);
    await open(tester, FakeMedia(), brand: brand);
    await tapText(tester, 'Your brand');

    const words = {
      LogoProblem.notPng: "isn't a PNG",
      LogoProblem.fileTooBig: 'over 10 MB',
      LogoProblem.tooSmall: 'too small',
      LogoProblem.tooLarge: 'too large',
      LogoProblem.solidBackground: 'solid background',
      LogoProblem.mostlyEmpty: 'mostly empty space',
      LogoProblem.unreadable: "can't be opened",
    };
    expect(words.keys, unorderedEquals(LogoProblem.values));
    for (final MapEntry(key: problem, value: expected) in words.entries) {
      brand.problem = problem;
      await tapText(tester, 'Add logo');
      expect(find.textContaining(expected), findsOneWidget);
    }

    brand.problem = null;
    await tapText(tester, 'Add logo');
    expect(find.textContaining("can't be opened"), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('adds and removes the logo for light videos', (tester) async {
    await open(tester, FakeMedia());
    await tapText(tester, 'Your brand');
    await tapText(tester, 'Add a darker logo');
    expect(find.text('Change'), findsNWidgets(3));

    await tester.ensureVisible(find.text('Remove').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    expect(find.text('Add a darker logo'), findsOneWidget);
  });

  testWidgets('fits a small phone with very large text', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await open(tester, FakeMedia());
    await tapText(tester, 'Your brand');
    expect(tester.takeException(), isNull);
  });

  testWidgets('meets the tap size and contrast guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, FakeMedia());
    await tapText(tester, 'Your brand');

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
