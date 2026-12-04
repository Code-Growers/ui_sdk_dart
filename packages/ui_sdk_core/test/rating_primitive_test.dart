import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('half-star scores press, preview, rove and deselect', () async {
    final changes = <double?>[];
    final registry = ObservationRegistry();
    final instance = ratingPrimitive.create(
      SdkRatingOptions.declarative(
        defaultValue: 2,
        step: 0.5,
        max: 3,
        deselectable: true,
        name: 'score',
        onValueChange: (change) => changes.add(change.value),
      ),
      observer: registry,
      label: 'Score',
    );
    addTearDown(instance.dispose);
    final api = instance.api, parts = instance.parts;
    final focused = <double>[], pressed = <double>[];
    api.bindFocusHandler(focused.add);
    api.bindPressHandler(pressed.add);

    expect(parts.item.resolve(2).scores, [1.5, 2]);
    expect(parts.item.resolve(2).fill, 1);
    expect(parts.radio.resolve(2).tabStop, isTrue);
    expect(parts.radio.resolve(1.5).label, '1.5 stars');
    expect(parts.input.resolve(2), (
      value: '2',
      checked: true,
      disabled: false,
      required: false,
      name: 'score',
      form: null,
    ));

    // Hovering previews a score without selecting it.
    parts.radio.resolve(2.5).hover();
    expect(parts.item.resolve(3).fill, 0.5);
    expect(parts.item.resolve(3).highlighted, isTrue);
    parts.root.resolve(null).leave();
    expect(parts.item.resolve(3).fill, 0);

    expect(parts.radio.resolve(2).navigate('ArrowRight'), isTrue);
    expect((api.value, focused.last), (2.5, 2.5));
    expect(parts.radio.resolve(2.5).navigate('ArrowLeft', rtl: true), isTrue);
    expect(api.value, 3);
    expect(parts.radio.resolve(3).navigate('Home'), isTrue);
    expect(api.value, 0.5);
    expect(parts.radio.resolve(0.5).press(), isTrue, reason: 'Deselects.');
    expect(api.value, isNull);
    expect(changes, [2.5, 3, 0.5, null]);
    expect(pressed, [2.5, 3, 0.5, 0.5]);

    Future<AgentStatus> set(Object? value) async => (await registry.act([
      AgentStep('Score', 'setValue', [value]),
    ])).status;
    expect(await set(1.5), AgentStatus.completed);
    expect(instance.context.state, 1.5);
    expect(await set(1.25), AgentStatus.refused);
    expect(api.reset(), isTrue);
    expect(api.value, 2);

    instance.context.setFormDisabled(true);
    expect(parts.radio.resolve(1).press(), isFalse);
    expect(parts.radio.resolve(2).tabStop, isFalse);
  });

  test('a read-only rating shows an average between scores', () {
    final instance = ratingPrimitive.create(
      const SdkRatingOptions.declarative(value: 3.7, readOnly: true),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.root.resolve(null).label, '3.7 stars');
    expect(parts.item.resolve(4).fill, closeTo(0.7, 1e-9));
    expect(parts.item.resolve(4).checked, isTrue);
    expect(parts.radio.resolve(2).press(), isFalse);
    instance.updateOptions(
      const SdkRatingOptions.declarative(value: 1.2, readOnly: true),
    );
    expect(instance.context.state, 1.2);
    expect(parts.item.resolve(2).fill, closeTo(0.2, 1e-9));
  });
}
