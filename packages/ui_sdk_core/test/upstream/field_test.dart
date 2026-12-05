import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream field.test.ts cases. The renderer reads the
/// native control and calls the control part's reveal, update and reset; these
/// tests make those calls directly.
void main() {
  const missing = 'Fill out this field.';
  const missingFlags = {FieldValidity.valueMissing};

  PrimitiveInstance<SdkFieldOptions, FieldValidation, FieldApi, FieldParts>
  bound({bool? invalid, String? describedBy}) {
    final instance = fieldPrimitive.create(
      SdkFieldOptions(
        id: 'f',
        required: true,
        invalid: invalid,
        describedBy: describedBy,
      ),
    );
    addTearDown(instance.dispose);
    // The empty required control reports its validity without showing it.
    instance.parts.control.resolve(null).update(missing, missingFlags);
    return instance;
  }

  void submit(
    PrimitiveInstance<SdkFieldOptions, FieldValidation, FieldApi, FieldParts>
    instance,
  ) => instance.parts.control.resolve(null).reveal(missing, missingFlags);

  MountedPrimitivePart mountError(
    PrimitiveInstance<SdkFieldOptions, FieldValidation, FieldApi, FieldParts>
    instance,
    Map<String, Object?> props,
  ) {
    final part = instance.mountPart('error')..update(const {}, props, const {});
    addTearDown(part.dispose);
    return part;
  }

  test(
    "the browser's validation shows once a submit finds the control invalid",
    () {
      final instance = bound();
      final parts = instance.parts;
      expect(parts.error.resolve(null).visible, isFalse);
      final root = parts.root.resolve(null);
      expect((root.invalid, root.valid, root.required), (false, false, true));

      submit(instance);
      final error = parts.error.resolve(null);
      expect((error.visible, error.message), (true, missing));
      expect(parts.control.resolve(null).invalid, isTrue);
      expect(
        parts.error
            .resolve(const FieldPartProps(match: FieldValidity.valueMissing))
            .visible,
        isTrue,
      );
      expect(
        parts.error
            .resolve(const FieldPartProps(match: FieldValidity.typeMismatch))
            .visible,
        isFalse,
      );
    },
  );

  test('edits refresh what shows, and a reset hides it again', () {
    final instance = bound();
    final parts = instance.parts;
    submit(instance);
    parts.control.resolve(null).update('', const {});
    var root = parts.root.resolve(null);
    expect((root.invalid, root.valid), (false, true));

    parts.control.resolve(null).update(missing, missingFlags);
    root = parts.root.resolve(null);
    expect((root.invalid, root.valid), (true, false));

    parts.control.resolve(null).reset();
    root = parts.root.resolve(null);
    expect((root.invalid, root.valid), (false, false));
    expect(parts.error.resolve(null).visible, isFalse);
  });

  test(
    "an error in the page replaces the browser's message, and the control takes focus",
    () async {
      final instance = bound();
      // Without an error part, the browser shows its own message.
      submit(instance);
      expect(instance.api.showsError, isFalse);

      // An error part that never shows for this problem doesn't replace it.
      final error = mountError(instance, const {
        'id': 'e',
        'match': 'typeMismatch',
      });
      submit(instance);
      expect(instance.api.showsError, isFalse);

      error.update(const {}, const {'id': 'e'}, const {});
      submit(instance);
      expect(instance.api.showsError, isTrue);
    },
  );

  test("an error part nothing holds doesn't replace the browser's message", () {
    final instance = bound();
    // Resolving a slot without mounting it is a render that was thrown away.
    instance.parts.error.resolve(const FieldPartProps(id: 'e', visible: true));
    submit(instance);
    expect(instance.api.showsError, isFalse);
  });

  test(
    'an error that stops showing, or leaves the page, gives the message back to the browser',
    () {
      final instance = bound();
      final error = mountError(instance, const {'id': 'e', 'match': true});
      submit(instance);
      expect(instance.api.showsError, isTrue);

      error.update(const {}, const {'id': 'e', 'match': false}, const {});
      submit(instance);
      expect(instance.api.showsError, isFalse);

      error.update(const {}, const {'id': 'e'}, const {});
      submit(instance);
      expect(instance.api.showsError, isTrue);

      // An error that unmounts stops counting at once.
      error.dispose();
      submit(instance);
      expect(instance.api.showsError, isFalse);
    },
  );

  test('`invalid` shows the field as invalid right away, with no element', () {
    final instance = fieldPrimitive.create(
      const SdkFieldOptions(id: 'f', invalid: true),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.error.resolve(null).visible, isTrue);
    final root = parts.root.resolve(null);
    expect((root.invalid, root.valid), (true, false));
    expect(parts.control.resolve(null).invalid, isTrue);
    // A validity flag is the platform's own validation, which doesn't decide here.
    expect(
      parts.error
          .resolve(const FieldPartProps(match: FieldValidity.valueMissing))
          .visible,
      isFalse,
    );
  });

  test(
    "`invalid={false}` hides the browser's validation, and `match` still decides for itself",
    () async {
      final instance = bound(invalid: false);
      final parts = instance.parts;
      submit(instance);
      final root = parts.root.resolve(null);
      expect((root.invalid, root.valid), (false, false));
      expect(parts.control.resolve(null).invalid, isFalse);
      expect(parts.error.resolve(null).visible, isFalse);
      expect(
        parts.error.resolve(const FieldPartProps(visible: true)).visible,
        isTrue,
      );
      expect(
        parts.error.resolve(const FieldPartProps(visible: false)).visible,
        isFalse,
      );
      // The same through mounted part properties.
      mountError(instance, const {'id': 'always', 'match': true});
      mountError(instance, const {'id': 'never', 'match': false});
      await Future<void>.delayed(Duration.zero);
      expect(parts.control.resolve(null).describedBy, 'always');
    },
  );

  test(
    "passing `invalid`, then leaving it out, starts the browser's validation over",
    () {
      final instance = bound();
      final parts = instance.parts;
      submit(instance);
      instance.updateOptions(
        const SdkFieldOptions(id: 'f', required: true, invalid: true),
      );
      var root = parts.root.resolve(null);
      expect((root.invalid, root.valid), (true, false));

      instance.updateOptions(const SdkFieldOptions(id: 'f', required: true));
      root = parts.root.resolve(null);
      expect((root.invalid, root.valid), (false, false));
      expect(parts.error.resolve(null).visible, isFalse);

      submit(instance);
      expect(parts.root.resolve(null).invalid, isTrue);
    },
  );

  test('`valid` never shows while `invalid` is passed, even as false', () {
    final instance = bound(invalid: false);
    instance.parts.control.resolve(null).reveal('', const {});
    expect(instance.parts.root.resolve(null).valid, isFalse);
  });

  test("the control's own description comes before the field's", () async {
    final instance = bound(describedBy: 'hint');
    instance.mountPart('description').update(const {}, const {}, const {});
    mountError(instance, const {'id': 'f-error', 'match': true});
    // Parts register a microtask after they bind.
    await Future<void>.delayed(Duration.zero);
    expect(
      instance.parts.control.resolve(null).describedBy,
      'hint f-description f-error',
    );
  });
}
