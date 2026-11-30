import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('item hears first and either participant can veto', () {
    final log = <String>[];
    final c = ToggleGroupController(
      [
        ToggleItem(
          'a',
          'A',
          onChange: (e) {
            log.add('a');
            e.cancel();
          },
        ),
        ToggleItem('b', 'B', onChange: (_) => log.add('b')),
      ],
      onChange: (e) {
        log.add('group');
        e.cancel();
      },
    );
    expect(c.press('a'), false);
    expect(c.press('b'), false);
    expect(log, ['a', 'b', 'group']);
    expect(c.value, isEmpty);
    c.dispose();
  });
  test(
    'initial pressed focus, disabled navigation, ordered selection and unmounted values',
    () {
      final c = ToggleGroupController(
        const [
          ToggleItem('a', 'A'),
          ToggleItem('b', 'B', disabled: true),
          ToggleItem('c', 'C'),
        ],
        multiple: true,
        initial: ['missing', 'c'],
      );
      expect(c.active, 'c');
      c.roving.key('c', 'ArrowLeft');
      expect(c.active, 'b');
      expect(c.press('b'), false);
      c.press('a');
      expect(c.value, ['a', 'c', 'missing']);
      c.dispose();
    },
  );
  test(
    'imperative controller follows options, transfers mounts and detaches',
    () {
      final controller = ToggleController(),
          a = togglePrimitive.create(ToggleOptions(controller: controller));
      controller.toggle();
      expect(controller.isPressed, true);
      final b = togglePrimitive.create(ToggleOptions(controller: controller));
      a.dispose();
      expect(controller.toggle(), true);
      expect(b.context.state, true);
      b.updateOptions(ToggleOptions(controller: controller, disabled: true));
      expect(controller.toggle(), false);
      b.dispose();
      expect(controller.setPressed(true), false);
    },
  );
}
