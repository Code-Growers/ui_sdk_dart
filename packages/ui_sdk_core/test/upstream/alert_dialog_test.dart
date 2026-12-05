import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream alert-dialog.test.ts cases.
void main() {
  group('confirm with your own alert dialog', () {
    ({
      ConfirmQueue<({String name})> confirm,
      PrimitiveInstance<SdkDialogOptions, bool, DialogApi, DialogParts>
      instance,
    })
    setup() {
      final confirm = ConfirmQueue<({String name})>();
      final instance = alertDialogPrimitive.create(
        SdkDialogOptions(
          controller: confirm.controller as SdkDialogController,
          id: 'a',
        ),
      );
      addTearDown(instance.dispose);
      return (confirm: confirm, instance: instance);
    }

    test(
      'a question asked while another is open waits for it, and gets its own answer',
      () async {
        final (:confirm, :instance) = setup();
        final first = confirm((name: 'Acme'));
        final second = confirm((name: 'Globex'));
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.isOpen, isTrue);
        expect(instance.parts.content.resolve(null).payload, (name: 'Acme'));
        instance.parts.close.resolve(const DialogCloseProps()).press();
        expect(await first, isFalse);
        await Future<void>.delayed(Duration.zero);
        expect(instance.api.isOpen, isTrue);
        expect(instance.parts.content.resolve(null).payload, (name: 'Globex'));
        instance.parts.close
            .resolve(const DialogCloseProps(value: 'confirm'))
            .press();
        expect(await second, isTrue);
      },
    );

    test('an idle alert dialog opens at once', () async {
      final (:confirm, :instance) = setup();
      final first = confirm((name: 'Acme'));
      instance.parts.close
          .resolve(const DialogCloseProps(value: 'confirm'))
          .press();
      expect(await first, isTrue);
      final second = confirm((name: 'Globex'));
      expect(instance.api.isOpen, isTrue);
      expect(instance.parts.content.resolve(null).payload, (name: 'Globex'));
      instance.parts.close.resolve(const DialogCloseProps()).press();
      expect(await second, isFalse);
    });
  });
}
