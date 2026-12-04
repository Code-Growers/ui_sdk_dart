import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  const half = DrawerSnap.fraction(.5), full = DrawerSnap.fraction(1);

  test('a drawer opens from a trigger and steps between snap points', () {
    final snaps = <(DrawerSnap, DrawerSnapReason)>[];
    final instance = drawerPrimitive.create(
      SdkDrawerOptions.declarative(
        id: 'sheet',
        snapPoints: const [half, full],
        onSnapPointChange: (change) => snaps.add((change.value, change.reason)),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts, api = instance.api;
    expect(api.drawer.side, DrawerSide.bottom);
    parts.trigger.resolve(const DialogTriggerProps(id: 'open')).press();
    expect((api.isOpen, instance.context.state), (true, true));
    expect(parts.content.resolve(null).modal, isTrue);

    var handle = parts.handle.resolve(null);
    expect((handle.snap, handle.controls), (half, 'sheet'));
    handle.press();
    expect(parts.handle.resolve(null).snap, full);
    expect(snaps.single, (full, DrawerSnapReason.handle));
    handle = parts.handle.resolve(null);
    expect(handle.key('Home'), isTrue);
    expect(parts.handle.resolve(null).snap, half);
    expect(parts.outlet.resolve(null).open, isTrue);

    parts.close.resolve(const DialogCloseProps()).press();
    expect(api.isOpen, isFalse);
    parts.shortcut.resolve(null).press();
    expect(api.isOpen, isTrue);
  });

  test('a controlled snap point waits for its owner', () {
    SdkDrawerOptions options(DrawerSnap snap) => SdkDrawerOptions.declarative(
      id: 'sheet',
      defaultOpen: true,
      snapPoints: const [half, full],
      snapPoint: snap,
      modalAbove: half,
    );
    final instance = drawerPrimitive.create(options(half));
    addTearDown(instance.dispose);
    final api = instance.api;
    expect(api.modal, isFalse, reason: 'Modal only above half.');
    expect(api.setSnap(full), isTrue);
    expect(api.drawer.snap, half);
    instance.updateOptions(options(full));
    expect(api.drawer.snap, full);
    expect(instance.parts.content.resolve(null).modal, isTrue);
  });
}
