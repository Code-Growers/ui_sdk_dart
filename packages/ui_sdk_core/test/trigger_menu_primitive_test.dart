import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a trigger menu suggests while typing and inserts a choice', () {
    final editor = TokenInputController();
    final chosen = <String>[];
    final instance = triggerMenuPrimitive.create(
      SdkTriggerMenuOptions.declarative(
        id: 'mention',
        editor: editor,
        triggers: const [
          TriggerDefinition(
            '@',
            items: [
              SelectOption('ada', 'Ada'),
              SelectOption('alan', 'Alan'),
              SelectOption('bob', 'Bob', disabled: true),
            ],
          ),
        ],
        onSelect: (selection) => chosen.add(selection.item.value),
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(instance.context.state, isFalse);
    editor.insert([const TokenText('@a')]);
    expect(instance.context.state, isTrue);
    expect(parts.content.resolve(null).query, 'a');
    expect(
      [for (final o in parts.list.resolve(null).items) o.value],
      ['ada', 'alan'],
    );
    expect(parts.input.resolve(null).activeId, 'mention-suggestions-ada');
    expect(parts.input.resolve(null).key('ArrowDown'), isTrue);
    expect(parts.item.resolve('alan').active, isTrue);
    expect(parts.input.resolve(null).key('Enter'), isTrue);
    expect(chosen, ['alan']);
    expect(instance.context.state, isFalse);
    expect(parts.input.resolve(null).key('ArrowDown'), isFalse);
  });
}
