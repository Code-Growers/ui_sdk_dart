import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream history.test.ts cases that do not depend on
/// the agent's asynchronous permission step. Dart's [SdkHistory] restores
/// synchronously through the observation registry; `seek` returns whether it
/// reached its target rather than the refused entries.
void main() {
  // A checkbox checked by the agent, whose change callback refuses once
  // `refusing` is set.
  ({
    PrimitiveInstance<
      SdkCheckboxOptions,
      Object,
      CheckApi<CheckState>,
      CheckboxParts
    >
    instance,
    SdkHistory history,
    void Function() refuse,
  })
  checkedByAgent() {
    final registry = ObservationRegistry();
    final history = SdkHistory(registry);
    var refusing = false;
    final instance = checkboxPrimitive.create(
      SdkCheckboxOptions.declarative(
        onCheckedChange: (change) {
          if (refusing) change.cancel();
        },
      ),
      observer: registry,
      label: 'Weekly digest',
    );
    addTearDown(() {
      history.dispose();
      instance.dispose();
    });
    withChangeSource(
      ChangeSource.agent,
      () => instance.api.setChecked(CheckState.checked),
    );
    return (
      instance: instance,
      history: history,
      refuse: () => refusing = true,
    );
  }

  test(
    'history reports the caller source without recording its own restore',
    () {
      final (:history, :instance, refuse: _) = checkedByAgent();
      final sources = <ChangeSource>[];
      final stop = history.registry.observe(
        (change) => sources.add(change.source),
      );
      addTearDown(stop);

      expect(
        withChangeSource(ChangeSource.keyboard, () => history.seek(0)),
        true,
      );
      expect(instance.api.checked, CheckState.unchecked);
      expect(sources, [ChangeSource.keyboard]);
      expect(history.entries, hasLength(1));

      expect(history.seek(1), true);
      expect(sources, [ChangeSource.keyboard, ChangeSource.programmatic]);
      expect(history.entries, hasLength(1));
    },
  );

  test('undo puts back what the agent changed', () {
    final (:instance, :history, refuse: _) = checkedByAgent();
    expect(history.undoSource(ChangeSource.agent), isEmpty);
    expect(instance.api.checked, CheckState.unchecked);
    expect(history.entries.first.reverted, isTrue);
  });

  test(
    'an undo a change callback refuses is reported, and its entry stays applied',
    () {
      final (:instance, :history, :refuse) = checkedByAgent();
      refuse();
      final failed = history.undoSource(ChangeSource.agent);
      expect(failed.single.key, 'checked');
      expect(instance.api.checked, CheckState.checked);
      expect(history.entries.first.reverted, isFalse);
    },
  );

  test(
    'a seek a change callback refuses is reported, and the position stays',
    () {
      final (:instance, :history, :refuse) = checkedByAgent();
      refuse();
      expect(history.seek(0), isFalse);
      expect(instance.api.checked, CheckState.checked);
      expect(history.position, 1);
    },
  );

  test(
    "an undo a controlled owner doesn't take is reported, and its entry stays applied",
    () {
      final registry = ObservationRegistry();
      final history = SdkHistory(registry);
      var accepting = true;
      late final PrimitiveInstance<
        SdkCheckboxOptions,
        Object,
        CheckApi<CheckState>,
        CheckboxParts
      >
      instance;
      SdkCheckboxOptions options(CheckState checked) =>
          SdkCheckboxOptions.declarative(
            checked: checked,
            onCheckedChange: (change) {
              if (accepting) instance.updateOptions(options(change.value));
            },
          );
      instance = checkboxPrimitive.create(
        options(CheckState.unchecked),
        observer: registry,
        label: 'Weekly digest',
      );
      addTearDown(() {
        history.dispose();
        instance.dispose();
      });
      withChangeSource(
        ChangeSource.agent,
        () => instance.api.setChecked(CheckState.checked),
      );
      expect(instance.api.checked, CheckState.checked);
      accepting = false;
      final failed = history.undoSource(ChangeSource.agent);
      expect(failed.single.key, 'checked');
      expect(instance.api.checked, CheckState.checked);
      expect(history.entries.first.reverted, isFalse);
    },
  );

  for (final operation in ['undo', 'seek']) {
    for (final refusing in [false, true]) {
      test(
        '$operation acknowledges decimal restoration with refusal $refusing',
        () {
          var refuse = false;
          final registry = ObservationRegistry();
          final history = SdkHistory(registry, coalesce: false);
          final instance = numberInputPrimitive.create(
            SdkNumberInputOptions.declarative(
              defaultValue: 0.121,
              step: 0.001,
              onValueChange: (change) {
                if (refuse) change.cancel();
              },
            ),
            observer: registry,
            label: 'Precision',
          );
          addTearDown(() {
            history.dispose();
            instance.dispose();
          });
          withChangeSource(
            ChangeSource.agent,
            () => instance.api.setValue(0.124),
          );
          expect(instance.api.value, 0.124);
          refuse = refusing;
          if (operation == 'undo') {
            final failed = history.undoSource(ChangeSource.agent);
            expect(failed, hasLength(refusing ? 1 : 0));
            expect(history.entries.first.reverted, !refusing);
          } else {
            expect(history.seek(0), !refusing);
            expect(history.position, refusing ? 1 : 0);
          }
          expect(instance.api.value, refusing ? 0.124 : 0.121);
        },
      );
    }
  }
}
