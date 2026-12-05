import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream gesture/curves.test.ts cases. Upstream's
/// `dimAmount` and `expandAmount` are the `dim` and `expand` of
/// [DrawerController.outletAt]; an undimmed snap point is `modalAbove`.
DrawerController<void, void> drawer(List<double> snaps, {int? undimmed}) =>
    DrawerController<void, void>(
        points: [for (final s in snaps) DrawerSnap.pixels(s)],
        modalAbove: undimmed == null
            ? null
            : DrawerSnap.pixels(snaps[undimmed]),
        initialOpen: true,
      )
      ..viewport = 1000
      ..content = 1000;

void main() {
  group('styling curves', () {
    const snaps = [160.0, 400.0, 800.0];

    test(
      'without an undimmed snap point, the dim ramps in up to the smallest',
      () {
        final d = drawer(snaps);
        expect(d.outletAt(0).dim, 0);
        expect(d.outletAt(80).dim, .5);
        expect(d.outletAt(600).dim, 1);
      },
    );

    test('above an undimmed snap point, the dim ramps to the next one', () {
      final d = drawer(snaps, undimmed: 1);
      expect(d.outletAt(400).dim, 0);
      expect(d.outletAt(600).dim, .5);
      expect(d.outletAt(800).dim, 1);
    });

    test('expand runs from the second-largest snap point to the largest', () {
      expect(drawer(snaps).outletAt(400).expand, 0);
      expect(drawer(snaps).outletAt(700).expand, .75);
      expect(drawer([800]).outletAt(500).expand, .625);
    });
  });
}
