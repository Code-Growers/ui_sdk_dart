import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a token input pastes, removes tokens, undoes and submits text', () {
    final instance = tokenInputPrimitive.create(
      const SdkTokenInputOptions.declarative(
        id: 'msg',
        name: 'msg',
        defaultValue: [TokenText('Hi ')],
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(parts.editor.resolve(null).text, 'Hi ');
    expect(instance.context.state, ['Hi ']);
    final agent = tokenInputPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(
      agent['insert']!([
        [
          {'type': 'user', 'value': 'ada', 'label': '@Ada'},
        ],
      ]),
      isTrue,
    );
    final token = instance.api.controller.value.whereType<InputToken>().single;
    expect(parts.token.resolve(token.id!).label, '@Ada');
    expect(parts.formInput.resolve(null).value, isNot('Hi '));
    expect(parts.tokenRemove.resolve(token.id!).press(), isTrue);
    expect(instance.api.controller.value.whereType<InputToken>(), isEmpty);
    expect(parts.editor.resolve(null).canUndo, isTrue);
    expect(parts.editor.resolve(null).history(), isTrue);
    expect(instance.api.controller.value.whereType<InputToken>(), hasLength(1));
    instance.api.reset();
    expect(instance.context.state, ['Hi ']);
  });

  test('a read-only token input refuses edits', () {
    final instance = tokenInputPrimitive.create(
      const SdkTokenInputOptions.declarative(id: 'ro', readOnly: true),
    );
    addTearDown(instance.dispose);
    expect(instance.parts.editor.resolve(null).paste('x'), isFalse);
    expect(
      tokenInputPrimitive.agentActions!(instance.context.options, instance.api),
      isEmpty,
    );
  });
}
