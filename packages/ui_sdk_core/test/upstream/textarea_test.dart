import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream textarea.test.ts cases. Upstream presses keys
/// on a bound element; the typed root's [TextControlState.submitKey] is what
/// a renderer calls with the key's modifiers, and its result says whether the
/// owner's onSubmit ran or the form should submit. Height fitting, the
/// platform's modifier and Safari's key code 229 are renderer work.
void main() {
  PrimitiveInstance<SdkInputOptions, String, TextInputApi, InputParts> textarea(
    SdkInputOptions options,
  ) {
    final instance = textareaPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  TextSubmitResult press(
    PrimitiveInstance<SdkInputOptions, String, TextInputApi, InputParts> i, {
    bool shift = false,
    bool modifier = false,
    bool alt = false,
    bool composing = false,
  }) => i.parts.root
      .resolve(null)
      .submitKey(
        shift: shift,
        modifier: modifier,
        alt: alt,
        composing: composing,
      );

  group('textarea', () {
    test('marks its state with data attributes', () {
      final i = textarea(
        const SdkInputOptions.declarative(
          defaultValue: 'Hello',
          disabled: true,
          readOnly: true,
          required: true,
        ),
      );
      final marked = i.parts.root.resolve(null);
      expect(
        (marked.filled, marked.disabled, marked.readOnly, marked.required),
        (true, true, true, true),
      );
      i.updateOptions(const SdkInputOptions.declarative(defaultValue: 'Hello'));
      i.api.clear();
      final cleared = i.parts.root.resolve(null);
      expect(
        (cleared.filled, cleared.disabled, cleared.readOnly, cleared.required),
        (false, false, false, false),
      );
    });

    group('submitShortcut', () {
      test('without it, Enter starts a new line and nothing submits', () {
        final i = textarea(
          const SdkInputOptions.declarative(defaultValue: 'Hi Hollis'),
        );
        expect(press(i), TextSubmitResult.none);
        expect(press(i, modifier: true), TextSubmitResult.none);
      });

      test(
        'with enter, Enter submits the form and Shift+Enter starts a new line',
        () {
          final i = textarea(
            const SdkInputOptions.declarative(
              defaultValue: 'Hi Hollis',
              submitShortcut: TextareaSubmitShortcut.enter,
            ),
          );
          expect(press(i, shift: true), TextSubmitResult.none);
          expect(press(i, modifier: true), TextSubmitResult.none);
          expect(press(i), TextSubmitResult.submitForm);
        },
      );

      test(
        'with mod+enter, Ctrl+Enter submits and Enter starts a new line',
        () {
          final i = textarea(
            const SdkInputOptions.declarative(
              defaultValue: 'Hi Hollis',
              submitShortcut: TextareaSubmitShortcut.modEnter,
            ),
          );
          expect(press(i), TextSubmitResult.none);
          expect(press(i, modifier: true, shift: true), TextSubmitResult.none);
          expect(press(i, modifier: true), TextSubmitResult.submitForm);
        },
      );

      test(
        'onSubmit gets the value and the key press instead of the form submitting',
        () {
          final submitted = <String>[];
          final i = textarea(
            SdkInputOptions.declarative(
              defaultValue: 'Hi Hollis',
              submitShortcut: TextareaSubmitShortcut.enter,
              onSubmit: submitted.add,
            ),
          );
          expect(press(i), TextSubmitResult.submitted);
          expect(submitted, ['Hi Hollis']);
        },
      );

      test('outside a form, onSubmit still runs on the shortcut', () {
        var submitted = 0;
        final i = textarea(
          SdkInputOptions.declarative(
            defaultValue: 'Hi Hollis',
            submitShortcut: TextareaSubmitShortcut.modEnter,
            onSubmit: (_) => submitted++,
          ),
        );
        expect(press(i, modifier: true), TextSubmitResult.submitted);
        expect(submitted, 1);
      });

      test('nothing submits while an input method composes', () {
        var submitted = 0;
        final i = textarea(
          SdkInputOptions.declarative(
            defaultValue: 'Hi Hollis',
            submitShortcut: TextareaSubmitShortcut.enter,
            onSubmit: (_) => submitted++,
          ),
        );
        expect(press(i, composing: true), TextSubmitResult.none);
        expect(submitted, 0);
      });

      test('setting it after binding takes effect on the next key press', () {
        final i = textarea(
          const SdkInputOptions.declarative(defaultValue: 'Hi Hollis'),
        );
        expect(press(i), TextSubmitResult.none);
        i.updateOptions(
          const SdkInputOptions.declarative(
            defaultValue: 'Hi Hollis',
            submitShortcut: TextareaSubmitShortcut.enter,
          ),
        );
        expect(press(i), TextSubmitResult.submitForm);
      });
    });
  });
}
