import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream drawer-snap-points.test.ts cases.
void main() {
  const s20 = DrawerSnap.fraction(.2),
      s50 = DrawerSnap.fraction(.5),
      s60 = DrawerSnap.fraction(.6),
      s90 = DrawerSnap.fraction(.9),
      s100 = DrawerSnap.fraction(1);

  test(
    'an open drawer whose snap point leaves its snap points rests on the first new one',
    () {
      final instance = drawerPrimitive.create(
        const SdkDrawerOptions.declarative(
          id: 'd',
          defaultOpen: true,
          snapPoints: [s50, s100],
          defaultSnapPoint: s50,
        ),
      );
      addTearDown(instance.dispose);
      expect(instance.api.drawer.snap, s50);
      instance.updateOptions(
        const SdkDrawerOptions.declarative(
          id: 'd',
          defaultOpen: true,
          snapPoints: [s20, s60],
          defaultSnapPoint: s50,
        ),
      );
      expect(instance.api.isOpen, isTrue);
      expect(instance.api.drawer.snap, s20);
    },
  );

  test(
    'an open drawer whose snap point leaves its snap points rests on its default when they keep it',
    () {
      final instance = drawerPrimitive.create(
        const SdkDrawerOptions.declarative(
          id: 'd',
          defaultOpen: true,
          snapPoints: [s50, s100],
          defaultSnapPoint: s60,
        ),
      );
      addTearDown(instance.dispose);
      instance.updateOptions(
        const SdkDrawerOptions.declarative(
          id: 'd',
          defaultOpen: true,
          snapPoints: [s20, s60, s90],
          defaultSnapPoint: s60,
        ),
      );
      expect(instance.api.drawer.snap, s60);
    },
  );
}
