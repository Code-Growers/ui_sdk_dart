import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream drawer.test.ts cases.
///
/// Upstream `interactive` means the page behind stays usable, which in Dart is
/// a drawer that is not modal at its snap point.
void main() {
  const quarter = DrawerSnap.fraction(.25),
      half = DrawerSnap.fraction(.5),
      full = DrawerSnap.fraction(1);

  DrawerApi api(
    PrimitiveInstance<SdkDrawerOptions, bool, DrawerApi, DrawerParts> i,
  ) => i.api;

  PrimitiveInstance<SdkDrawerOptions, bool, DrawerApi, DrawerParts> create(
    SdkDrawerOptions options,
  ) {
    final instance = drawerPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  group('snap points while closed', () {
    test('a snap point set while closed is where it opens next', () {
      final instance = create(
        const SdkDrawerOptions.declarative(
          id: 'd',
          snapPoints: [quarter, half, full],
        ),
      );
      expect(api(instance).setSnap(full), isTrue);
      api(instance).open();
      expect(api(instance).drawer.snap, full);
    });

    test(
      'an uncontrolled drawer opens at its default snap point again once it unmounts',
      () {
        final instance = create(
          const SdkDrawerOptions.declarative(
            id: 'd',
            snapPoints: [quarter, half, full],
          ),
        );
        api(instance).open();
        api(instance).setSnap(full);
        api(instance).close();
        expect(api(instance).isOpen, isFalse);
        api(instance).open();
        expect(api(instance).drawer.snap, quarter);
      },
    );

    test('a controlled snap point stays as passed while closed', () {
      final instance = create(
        const SdkDrawerOptions.declarative(
          id: 'd',
          snapPoints: [quarter, half, full],
          snapPoint: half,
        ),
      );
      api(instance).open();
      api(instance).close();
      expect(api(instance).drawer.snap, half);
    });
  });

  group('opened through `open`', () {
    for (final (name, options) in [
      (
        '{"open":true}',
        const SdkDrawerOptions.declarative(
          id: 'initial-drawer',
          open: true,
          snapPoints: [quarter, full],
          defaultSnapPoint: quarter,
          modalAbove: quarter,
        ),
      ),
      (
        '{"defaultOpen":true}',
        const SdkDrawerOptions.declarative(
          id: 'initial-drawer',
          defaultOpen: true,
          snapPoints: [quarter, full],
          defaultSnapPoint: quarter,
          modalAbove: quarter,
        ),
      ),
    ]) {
      test('initial open state includes snap and modality for $name', () {
        final instance = create(options);
        expect(instance.context.state, isTrue);
        expect(api(instance).drawer.snap, quarter);
        final content = instance.parts.content.resolve(null);
        expect(content.open, isTrue);
        expect(content.modal, isFalse);
      });
    }

    test('controlled closed state has no initial snap point', () {
      final instance = create(
        const SdkDrawerOptions.declarative(
          id: 'closed-drawer',
          open: false,
          snapPoints: [quarter, full],
          modalAbove: quarter,
        ),
      );
      expect(instance.context.state, isFalse);
      expect(instance.parts.content.resolve(null).open, isFalse);
      expect(instance.parts.outlet.resolve(null), (
        open: false,
        progress: 0.0,
        expand: 0.0,
        dim: 0.0,
      ));
    });

    test('an initially controlled snap point overrides its default', () {
      final instance = create(
        const SdkDrawerOptions.declarative(
          id: 'controlled-snap',
          open: true,
          snapPoints: [quarter, full],
          defaultSnapPoint: quarter,
          snapPoint: full,
          modalAbove: quarter,
        ),
      );
      expect(api(instance).drawer.snap, full);
      expect(instance.parts.content.resolve(null).modal, isTrue);
    });

    test(
      "it starts at its first snap point with the option, before it's handed over, each time",
      () {
        SdkDrawerOptions options(bool open) => SdkDrawerOptions.declarative(
          id: 'd',
          snapPoints: const [quarter, half, full],
          modalAbove: quarter,
          open: open,
        );
        final instance = create(options(false));
        for (var i = 0; i < 2; i++) {
          instance.updateOptions(options(true));
          expect(instance.context.state, isTrue);
          expect(api(instance).drawer.snap, quarter);
          expect(instance.parts.content.resolve(null).modal, isFalse);
          instance.updateOptions(options(false));
          expect(instance.context.state, isFalse);
        }
      },
    );

    for (final (name, change, snap, modal) in [
      (
        'snap points',
        const SdkDrawerOptions.declarative(
          id: 'd',
          snapPoints: [quarter, full],
          modalAbove: quarter,
          open: true,
        ),
        quarter,
        false,
      ),
      (
        'a default snap point',
        const SdkDrawerOptions.declarative(
          id: 'd',
          snapPoints: [half, full],
          defaultSnapPoint: full,
          modalAbove: quarter,
          open: true,
        ),
        full,
        true,
      ),
    ]) {
      test(
        "it opens with $name changed with it, before they're handed over",
        () {
          final instance = create(
            const SdkDrawerOptions.declarative(
              id: 'd',
              snapPoints: [half, full],
              modalAbove: quarter,
              open: false,
            ),
          );
          instance.updateOptions(change);
          expect(instance.context.state, isTrue);
          expect(api(instance).drawer.snap, snap);
          expect(instance.parts.content.resolve(null).modal, modal);
        },
      );
    }
  });

  test(
    'an open drawer whose snap point and default both leave its snap points moves to the first left',
    () {
      const options = SdkDrawerOptions.declarative(
        id: 'd',
        defaultOpen: true,
        snapPoints: [half, full],
        defaultSnapPoint: half,
      );
      final instance = create(options);
      expect(api(instance).drawer.snap, half);
      instance.updateOptions(
        const SdkDrawerOptions.declarative(
          id: 'd',
          defaultOpen: true,
          snapPoints: [full],
          defaultSnapPoint: half,
        ),
      );
      expect(api(instance).drawer.snap, full);
    },
  );

  test('an open drawer whose snap points become empty keeps a snap point', () {
    final instance = create(
      const SdkDrawerOptions.declarative(
        id: 'd',
        defaultOpen: true,
        snapPoints: [half, full],
      ),
    );
    instance.updateOptions(
      const SdkDrawerOptions.declarative(
        id: 'd',
        defaultOpen: true,
        snapPoints: [],
      ),
    );
    expect(api(instance).drawer.snap, isNotNull);
  });
}
