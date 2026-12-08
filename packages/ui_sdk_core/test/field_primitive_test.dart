import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a field describes its control and shows matching errors', () async {
    final instance = fieldPrimitive.create(
      const SdkFieldOptions(id: 'email', required: true),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    final description = instance.mountPart('description')
      ..update(const {}, const {}, const {});
    final missing = instance.mountPart('error')
      ..update(const {}, const {
        'id': 'missing',
        'match': 'valueMissing',
      }, const {});
    final general = instance.mountPart('error')
      ..update(const {}, const {'id': 'general'}, const {});
    await Future<void>.delayed(Duration.zero);

    var control = parts.control.resolve(null);
    expect(control.describedBy, 'email-description');
    final named = parts.control.resolve(
      const FieldControlProps(
        id: 'editor',
        label: 'Work email',
        describedBy: 'email-description app-hint',
      ),
    );
    expect(named.id, 'editor');
    expect(named.label, 'Work email');
    expect(named.describedBy, 'email-description app-hint');
    expect(named.labelledBy, isNull);
    final mountedControl = instance.mountPart('control')
      ..update(const {}, const {'id': 'editor'}, const {});
    expect(parts.label.resolve(null).controlId, 'editor');
    mountedControl.dispose();
    expect(control.invalid, isFalse);
    expect(parts.label.resolve(null), (id: 'email-label', controlId: 'email'));

    control.update('Fill in this field.', {FieldValidity.valueMissing});
    expect(parts.control.resolve(null).invalid, isFalse, reason: 'Not shown.');
    control.reveal('Fill in this field.', {FieldValidity.valueMissing});
    control = parts.control.resolve(null);
    expect(control.invalid, isTrue);
    expect(control.describedBy, 'email-description missing general');
    final error = parts.error.resolve(
      const FieldPartProps(id: 'missing', match: FieldValidity.valueMissing),
    );
    expect((error.visible, error.message), (true, 'Fill in this field.'));

    control.update('Wrong format.', {FieldValidity.typeMismatch});
    expect(
      parts.control.resolve(null).describedBy,
      'email-description general',
    );
    expect(parts.root.resolve(null).invalid, isTrue);

    control.reset();
    expect(parts.root.resolve(null).invalid, isFalse);
    missing.dispose();
    general.dispose();
    description.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(parts.control.resolve(null).describedBy, isNull);
  });

  test('an external invalid flag shows only unmatched errors', () {
    final instance = fieldPrimitive.create(
      const SdkFieldOptions(id: 'name', invalid: true),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.error.resolve(null).visible, isTrue);
    expect(
      parts.error
          .resolve(const FieldPartProps(match: FieldValidity.tooShort))
          .visible,
      isFalse,
    );
    instance.context.setFormDisabled(true);
    expect(parts.error.resolve(null).visible, isFalse);
    expect(parts.control.resolve(null).disabled, isTrue);
  });

  test('a field set is labelled by its legends and described', () async {
    final instance = fieldSetPrimitive.create(
      const SdkFieldSetOptions(id: 'ship'),
    );
    addTearDown(instance.dispose);
    instance.mountPart('legend').update(const {}, const {}, const {});
    instance.mountPart('legend').update(const {}, const {
      'id': 'extra',
    }, const {});
    instance.mountPart('description').update(const {}, const {}, const {});
    await Future<void>.delayed(Duration.zero);
    final set = instance.parts.set.resolve(null);
    expect(set.labelledBy, 'ship-legend extra');
    expect(set.describedBy, 'ship-description');
  });

  test('an input group clears its input and refocuses it', () {
    final controller = InputController(initial: 'abc');
    var focused = 0;
    final instance = inputGroupPrimitive.create(
      SdkInputGroupOptions(controller: controller),
    );
    addTearDown(instance.dispose);
    instance.api.bindFocusHandler(() => focused++);
    final clear = instance.parts.clear.resolve(null);
    expect(clear.visible, isTrue);
    clear.press();
    expect(controller.value, '');
    expect(focused, 1);
    expect(instance.parts.clear.resolve(null).visible, isFalse);
  });

  test('a label focuses its control', () {
    final focused = <String>[];
    final instance = labelPrimitive.create(
      const SdkLabelOptions(controlId: 'email'),
    );
    addTearDown(instance.dispose);
    instance.api.bindFocusHandler(focused.add);
    instance.api.press();
    expect(focused, ['email']);
  });
}
