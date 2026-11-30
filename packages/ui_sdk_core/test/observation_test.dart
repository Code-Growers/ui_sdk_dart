import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'scoped history folds a continuous key edit and describes its final value',
    () {
      final registry = ObservationRegistry();
      final bound = registry.attach('slider', label: 'Zoom');
      final other = registry.attach('slider', label: 'Volume');
      final history = SdkHistory(
        registry,
        within: (event) => event.ref == bound.ref,
      );
      withChangeSource(ChangeSource.keyboard, () {
        bound.change('value', 0, 1, 'key');
        other.change('value', 0, 10, 'key');
        bound.change('value', 1, 2.125, 'key');
      });
      expect(history.entries.single.previous, 0);
      expect(describeEntry(history.entries.single), 'You set Zoom to 2.13');
      history.dispose();
    },
  );

  test(
    'source undo preserves a later human edit and seek skips reverted entries',
    () {
      final registry = ObservationRegistry(), history = SdkHistory(registry);
      var value = 'initial';
      late final ObservedControl control;
      void set(String next) {
        final old = value;
        value = next;
        control.change('value', old, next, 'input');
      }

      control = registry.attach(
        'input',
        restore: (key, expected, next) {
          if (value != expected) return false;
          set(next as String);
          return true;
        },
      );
      withChangeSource(ChangeSource.agent, () => set('agent'));
      withChangeSource(ChangeSource.keyboard, () => set('human'));
      withChangeSource(ChangeSource.agent, () => set('later agent'));
      final secret = registry.attach('password-input');
      withChangeSource(
        ChangeSource.agent,
        () => secret.change('value', '', 'secret', 'input'),
      );
      expect(history.undoSource(ChangeSource.agent).single.ref, secret.ref);
      expect(value, 'human');
      expect(history.entries.map((e) => e.reverted), [
        true,
        false,
        true,
        false,
      ]);
      expect(history.seek(0), false);
      expect(history.position, 4);
      history.dispose();
      final replay = SdkHistory(registry);
      withChangeSource(ChangeSource.agent, () => set('new agent'));
      withChangeSource(ChangeSource.keyboard, () => set('new human'));
      expect(replay.undoSource(ChangeSource.agent), isEmpty);
      expect(replay.seek(0), true);
      expect(value, 'human');
      expect(replay.seek(2), true);
      expect(value, 'new human');
      replay.dispose();
    },
  );

  test(
    'history respects vetoes, replays through the API and drops the redo branch',
    () {
      final registry = ObservationRegistry();
      final history = SdkHistory(registry);
      final c = ToggleController();
      var veto = false;
      final instance = togglePrimitive.create(
        ToggleOptions(
          controller: c,
          onChange: (e) {
            if (veto) e.cancel();
          },
        ),
        observer: registry,
      );
      c.toggle();
      c.toggle();
      expect(history.position, 2);
      veto = true;
      expect(history.seek(1), false);
      expect(history.position, 2);
      veto = false;
      expect(history.seek(0), true);
      expect(c.isPressed, false);
      expect(history.seek(1), true);
      expect(c.isPressed, true);
      c.toggle();
      expect(history.entries.length, 2);
      instance.dispose();
      expect(history.seek(1), false);
      history.dispose();
    },
  );
  test(
    'staged edits settle once, secrets are redacted, and detach stops reporting',
    () {
      final registry = ObservationRegistry();
      final live = <ObservedChange>[], settled = <ObservedChange>[];
      final stop = registry.observe(live.add, live: true);
      registry.observe(settled.add);
      final field = registry.attach('password-input', label: 'Password');
      withChangeSource(ChangeSource.keyboard, () {
        field.change('value', '', 's', 'input', step: true);
        field.change('value', 's', 'secret', 'input', step: true);
        field.commit('value', 'secret', 'enter');
      });
      expect(live.length, 2);
      expect(settled.single.previous, '[redacted]');
      expect(settled.single.value, '[redacted]');
      expect(settled.single.source, ChangeSource.keyboard);
      stop();
      field.detach();
      field.change('value', 'secret', 'new', 'input');
      expect(settled.length, 1);
      expect(registry.lookup(field.ref), isNull);
    },
  );
  test(
    'replacing an observer retains primitive state and unregisters its old ref',
    () {
      final first = ObservationRegistry(),
          next = ObservationRegistry(),
          events = <ObservedChange>[];
      final controller = ToggleController();
      final instance = togglePrimitive.create(
        ToggleOptions(controller: controller),
        observer: first,
      );
      controller.toggle();
      final ref = first.controls.single.ref;
      next.observe(events.add);
      instance.setObserver(next, label: 'Pinned');
      expect(first.lookup(ref), isNull);
      expect(controller.isPressed, true);
      withChangeSource(ChangeSource.agent, () => controller.toggle());
      expect(events.single.source, ChangeSource.agent);
      expect(events.single.previous, true);
      expect(events.single.value, false);
      instance.dispose();
      expect(next.controls, isEmpty);
    },
  );
}
