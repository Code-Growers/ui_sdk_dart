import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a menubar switches open menus and lets agents open and close', () {
    final file = SdkMenuController(const [MenuEntry('new', 'New')]);
    final edit = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    addTearDown(() {
      file.dispose();
      edit.dispose();
    });
    final instance = menubarPrimitive.create(
      SdkMenubarOptions.declarative(
        id: 'bar',
        entries: [
          MenubarEntry('file', 'File', file),
          MenubarEntry('edit', 'Edit', edit),
        ],
      ),
    );
    addTearDown(instance.dispose);
    final root = instance.parts.root;
    expect(root.resolve(null).active, 'file');
    file.setOpen(true);
    expect(instance.context.state, 'file');
    edit.setOpen(true);
    expect(file.open, isFalse, reason: 'One menu is open at a time.');
    expect(root.resolve(null).open, 'edit');

    final agent = menubarPrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(agent['close']!([]), isTrue);
    expect(instance.context.state, isNull);
    expect(agent['open']!(['File']), isTrue);
    expect(file.open, isTrue);
  });
}
