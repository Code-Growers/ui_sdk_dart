import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream field-control-name.test.ts cases. The cases
/// that replace the native control element are renderer work.
void main() {
  test("the control the field named follows the field's new name", () {
    final field = fieldPrimitive.create(
      const SdkFieldOptions(id: 'f', name: 'email'),
    );
    addTearDown(field.dispose);
    expect(field.parts.control.resolve(null).name, 'email');
    field.updateOptions(const SdkFieldOptions(id: 'f', name: 'contact'));
    expect(field.parts.control.resolve(null).name, 'contact');
  });
}
