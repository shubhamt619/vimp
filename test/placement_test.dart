import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vimp/src/native/native_api.g.dart';

import 'fakes.dart';

void main() {
  testWidgets('one tap moves the logo, and the choice is kept', (tester) async {
    final semantics = tester.ensureSemantics();
    final brand = FakeBrand();
    final export = FakeExport();
    await open(
      tester,
      FakeMedia(shared: batchOf([MediaKind.photo])),
      brand: brand,
      export: export,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Logo in the bottom right')),
      isSemantics(isSelected: true),
    );

    await tester.tap(find.bySemanticsLabel('Logo in the top left'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Logo in the top left')),
      isSemantics(isSelected: true),
    );
    expect(brand.choices.placement, LogoPlacement.topLeft);

    await tapText(tester, 'Save & share');
    expect(export.choices.single.placement, LogoPlacement.topLeft);
    semantics.dispose();
  });

  testWidgets('starts where the logo was put last time', (tester) async {
    final export = FakeExport();
    await open(
      tester,
      FakeMedia(shared: batchOf([MediaKind.video])),
      brand: FakeBrand(placement: LogoPlacement.bottomCentre),
      export: export,
    );
    await tapText(tester, 'Save & share');
    expect(export.choices.single.placement, LogoPlacement.bottomCentre);
  });

  testWidgets('the logo stays put while saving', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, FakeMedia(shared: batchOf([MediaKind.video])));
    expect(find.bySemanticsLabel(RegExp('^Logo (in|at) ')), findsNWidgets(5));
    await tapText(tester, 'Save & share');
    expect(find.bySemanticsLabel(RegExp('^Logo (in|at) ')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a file without a preview has no boxes to tap', (tester) async {
    await open(
      tester,
      FakeMedia(shared: batchOf([MediaKind.video]), readable: false),
    );
    expect(find.textContaining('dotted box'), findsNothing);
    expect(find.text('Save & share'), findsOneWidget);
  });

  testWidgets('boxes are easy to tap and never overlap on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    await open(tester, FakeMedia(shared: batchOf([MediaKind.video])));

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    final boxes = [
      for (final element
          in find.bySemanticsLabel(RegExp('^Logo (in|at) ')).evaluate())
        tester.getRect(find.byElementPredicate((e) => e == element)),
    ];
    expect(boxes, hasLength(5));
    for (final (index, box) in boxes.indexed) {
      for (final other in boxes.skip(index + 1)) {
        expect(box.overlaps(other), isFalse);
      }
    }
    semantics.dispose();
  });
}
