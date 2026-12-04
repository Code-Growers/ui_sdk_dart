import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  final items = treeFromPaths(['src/a.dart', 'src/b.dart', 'README.md']);

  test('a tree places items, roves focus, expands, selects and checks', () {
    final focused = <String>[];
    final selections = <List<String>>[];
    final instance = treePrimitive.create(
      SdkTreeOptions.declarative(
        id: 'files',
        items: items,
        checkable: true,
        onValueChange: (change) => selections.add(change.value),
      ),
    );
    addTearDown(instance.dispose);
    instance.api.bindFocusHandler(focused.add);
    final parts = instance.parts;
    final src = parts.item.resolve('src');
    expect(src.expanded, isFalse);
    expect(src.tabbable, isTrue);
    expect((src.level, src.position, src.siblings), (1, 1, 2));
    expect(src.id, 'files-src');
    expect(parts.item.resolve('src/b.dart').level, 2);

    expect(parts.root.resolve(null).key('ArrowRight'), isTrue);
    expect(parts.item.resolve('src').expanded, isTrue);
    expect(parts.group.resolve('src').open, isTrue);
    expect(parts.root.resolve(null).key('ArrowDown'), isTrue);
    expect(focused.last, 'src/a.dart');
    expect(parts.item.resolve('src/a.dart').tabbable, isTrue);

    parts.item.resolve('README.md').press();
    expect(selections.last, ['README.md']);
    expect(instance.context.state, ['README.md']);

    parts.checkbox.resolve('src').press();
    expect(parts.item.resolve('src/a.dart').checked, CheckState.checked);
    parts.checkbox.resolve('src/a.dart').press();
    expect(parts.item.resolve('src').checked, CheckState.mixed);

    parts.indicator.resolve('src').press();
    expect(parts.item.resolve('src').expanded, isFalse);
    expect(focused.last, 'src');
  });

  test('agents select and expand tree items', () {
    final instance = treePrimitive.create(
      SdkTreeOptions.declarative(id: 't', items: items),
    );
    addTearDown(instance.dispose);
    final actions = treePrimitive.agentActions!(
      instance.context.options,
      instance.api,
    );
    expect(actions['expand']!(['src']), isTrue);
    expect(instance.parts.item.resolve('src').expanded, isTrue);
    expect(actions.keys, contains('setValue'));
  });
}
