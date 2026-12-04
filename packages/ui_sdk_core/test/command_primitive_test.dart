import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a command filters, highlights, runs and enters pages', () async {
    final ran = <String>[];
    final instance = commandPrimitive.create(
      SdkCommandOptions.declarative(
        id: 'cmd',
        items: const [
          CommandItem('copy', 'Copy'),
          CommandItem('paste', 'Paste'),
          CommandItem(
            'theme',
            'Theme',
            children: [CommandItem('dark', 'Dark')],
          ),
        ],
        onAction: ran.add,
      ),
    );
    addTearDown(instance.dispose);
    final parts = instance.parts;
    expect(instance.context.state, 'copy');
    parts.input.resolve(null).edit('pas');
    expect(instance.context.state, 'paste');
    expect(parts.input.resolve(null).activeId, 'cmd-command-paste');
    expect(parts.input.resolve(null).key('Enter'), isTrue);
    await pumpEventQueue();
    expect(ran, ['paste']);
    parts.input.resolve(null).edit('');
    parts.item.resolve('theme').press();
    await pumpEventQueue();
    expect(parts.root.resolve(null).pages, ['theme']);
    expect(parts.page.resolve(null).page, 'theme');
    expect(parts.page.resolve(null).back(), isTrue);
    expect(parts.root.resolve(null).pages, isEmpty);
    final agent = commandPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['setValue']!(['theme']), isTrue);
    expect(instance.context.state, 'theme');
  });
}
