import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('an input edits, resets, locks and acts for agents', () async {
    final changes = <(String, InputReason)>[];
    final registry = ObservationRegistry();
    final instance = inputPrimitive.create(
      SdkInputOptions.declarative(
        defaultValue: 'Ada',
        name: 'first',
        onValueChange: (change) => changes.add((change.value, change.reason)),
      ),
      observer: registry,
      label: 'First name',
    );
    addTearDown(instance.dispose);
    final api = instance.api;
    var root = instance.parts.root.resolve(null);
    expect((root.value, root.filled, root.name), ('Ada', true, 'first'));
    expect(root.edit('Grace'), isTrue);
    expect((api.value, instance.context.state), ('Grace', 'Grace'));
    expect(changes.single, ('Grace', InputReason.input));
    expect(api.reset(), isTrue);
    expect(api.value, 'Ada');

    // Agents read a plain input's text.
    expect(registry.snapshot().single.state['value'], 'Ada');
    Future<AgentStatus> act(
      String action, [
      List<Object?> args = const [],
    ]) async =>
        (await registry.act([AgentStep('First name', action, args)])).status;
    expect(await act('setValue', ['Lin']), AgentStatus.completed);
    expect(api.value, 'Lin');
    expect(await act('clear'), AgentStatus.completed);
    expect(instance.parts.root.resolve(null).filled, isFalse);

    instance.context.setFormDisabled(true);
    root = instance.parts.root.resolve(null);
    expect(root.disabled, isTrue);
    expect(root.edit('x'), isFalse);
    expect(await act('setValue', ['y']), isNot(AgentStatus.completed));
  });

  test('a controlled textarea waits for its owner and submits by shortcut', () {
    final submitted = <String>[];
    SdkInputOptions options(String value, {bool handler = true}) =>
        SdkInputOptions.declarative(
          value: value,
          submitShortcut: TextareaSubmitShortcut.enter,
          onSubmit: handler ? submitted.add : null,
        );
    final instance = textareaPrimitive.create(options('a'));
    addTearDown(instance.dispose);
    final root = instance.parts.root.resolve(null);
    expect(root.edit('ab'), isTrue, reason: 'The request is accepted.');
    expect(instance.api.value, 'a');
    instance.updateOptions(options('ab'));
    expect(instance.context.state, 'ab');
    TextSubmitResult key({bool shift = false}) => instance.parts.root
        .resolve(null)
        .submitKey(shift: shift, modifier: false, alt: false, composing: false);
    expect(key(shift: true), TextSubmitResult.none);
    expect(key(), TextSubmitResult.submitted);
    expect(submitted, ['ab']);
    instance.updateOptions(options('ab', handler: false));
    expect(key(), TextSubmitResult.submitForm);
  });

  test(
    'a password toggles its visibility, hides on submit and stays secret',
    () async {
      final registry = ObservationRegistry();
      final instance = passwordInputPrimitive.create(
        const SdkInputOptions.declarative(defaultValue: 'hunter2'),
        observer: registry,
        label: 'Password',
      );
      addTearDown(instance.dispose);
      final parts = instance.parts;
      expect(parts.control.resolve(null).type, 'password');
      parts.toggle.resolve(null).press();
      expect(parts.toggle.resolve(null).visible, isTrue);
      expect(parts.control.resolve(null).type, 'text');
      instance.api.hide(PasswordReason.submit);
      expect(parts.root.resolve(null).visible, isFalse);
      final entry = registry.snapshot().single;
      expect(entry.component, 'password-input');
      expect(entry.state.values, isNot(contains('hunter2')));
    },
  );
}
