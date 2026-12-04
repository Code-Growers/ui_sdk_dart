import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'triggers open the content, close parts run actions, agents toggle it',
    () async {
      final changes = <(bool, PopupReason)>[];
      final registry = ObservationRegistry();
      final instance = dialogPrimitive.create(
        SdkDialogOptions.declarative(
          id: 'settings',
          onOpenChange: (change) => changes.add((change.value, change.reason)),
        ),
        observer: registry,
        label: 'Settings',
      );
      addTearDown(instance.dispose);
      final api = instance.api, parts = instance.parts;
      final opener = Object();
      api.bindTriggerResolver((id) => id == 'open' ? opener : null);

      expect(parts.content.resolve(null).describedBy, isNull);
      final description = instance.mountPart('description')
        ..update(const {}, const {}, const {});
      await Future<void>.delayed(Duration.zero);
      expect(parts.content.resolve(null).describedBy, 'settings-description');
      expect(parts.title.resolve(null).id, 'settings-title');

      parts.trigger
          .resolve(const DialogTriggerProps(id: 'open', payload: 7))
          .press();
      expect((api.isOpen, instance.context.state), (true, true));
      expect(api.controller.openingTrigger, same(opener));
      expect(parts.content.resolve(null).payload, 7);
      expect(parts.content.resolve(null).modal, isTrue);
      expect(changes.single, (true, PopupReason.triggerPress));

      // A pending close action keeps the dialog open; a failure is reported.
      final action = Completer<void>();
      const props = DialogCloseProps(value: 'saved');
      parts.close
          .resolve(DialogCloseProps(action: () => action.future))
          .press();
      expect(parts.close.resolve(props).pending, isTrue);
      action.completeError(StateError('offline'));
      await Future<void>.delayed(Duration.zero);
      expect(api.isOpen, isTrue);
      expect(parts.close.resolve(props).error, isA<StateError>());
        parts.close.resolve(props).press();
      expect(api.isOpen, isFalse);
  
      Future<AgentStatus> set(bool open) async => (await registry.act([
        AgentStep('Settings', 'setOpen', [open]),
      ])).status;
      expect(await set(true), AgentStatus.completed);
      expect(api.isOpen, isTrue);
      expect(await set(false), AgentStatus.completed);
      expect(instance.context.state, isFalse);

      parts.trigger.resolve(const DialogTriggerProps(disabled: true)).press();
      expect(api.isOpen, isFalse);
      description.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(parts.content.resolve(null).describedBy, isNull);
    },
  );

  test(
    'a controlled alert dialog waits for its owner and asks before dismissal',
    () {
      final attempts = <PopupReason>[];
      final requested = <bool>[];
      SdkDialogOptions options(bool open) => SdkDialogOptions.declarative(
        id: 'confirm',
        open: open,
        dismissible: false,
        onDismissAttempt: attempts.add,
        onOpenChange: (change) => requested.add(change.value),
      );
      final instance = alertDialogPrimitive.create(options(false));
      addTearDown(instance.dispose);
      final api = instance.api;
      expect(instance.parts.content.resolve(null).alert, isTrue);
      instance.parts.trigger.resolve(const DialogTriggerProps()).press();
      expect(requested, [true]);
      expect(api.isOpen, isFalse);
      instance.updateOptions(options(true));
      expect(instance.context.state, isTrue);
      api.controller.close(reason: PopupReason.escapeKey);
      expect(attempts, [PopupReason.escapeKey]);
      expect(api.isOpen, isTrue);
    },
  );
}
