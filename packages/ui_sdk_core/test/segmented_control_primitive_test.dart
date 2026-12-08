import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a typed segmented control shares the toolbar tab stop', () async {
    final toolbar = toolbarPrimitive.create(
      const SdkToolbarOptions.declarative(),
    );
    final segments = segmentedControlPrimitive.create(
      SdkSegmentedControlOptions.declarative(
        defaultValue: 'list',
        toolbar: toolbar.api,
      ),
    );
    addTearDown(toolbar.dispose);
    addTearDown(segments.dispose);
    toolbar.mountPart('button').update(const {}, {'id': 'copy'}, const {});
    for (final value in ['list', 'grid']) {
      segments.mountPart('item').update(const {}, {'value': value}, const {});
    }
    final focused = <String>[];
    segments.api.bindFocusHandler(focused.add);
    await Future<void>.delayed(Duration.zero);
    final copy = toolbar.parts.button.resolve('copy');
    expect(copy.tabStop, isTrue);
    expect(segments.parts.item.resolve('list').tabStop, isFalse);
    expect(copy.navigate('ArrowRight'), isTrue);
    expect(focused, ['list']);
    expect(segments.parts.item.resolve('list').tabStop, isTrue);
    expect(segments.parts.item.resolve('list').navigate('ArrowRight'), isTrue);
    expect(focused, ['list', 'grid']);
    expect(segments.api.value, 'list');
    expect(segments.parts.item.resolve('grid').press(), isTrue);
    expect(segments.api.value, 'grid');
  });

  test(
    'segments register as items, select with both axes and report orientation',
    () async {
      final changes = <String?>[];
      final registry = ObservationRegistry();
      final instance = segmentedControlPrimitive.create(
        SdkSegmentedControlOptions.declarative(
          defaultValue: 'list',
          name: 'view',
          orientation: SegmentedControlOrientation.vertical,
          onValueChange: (change) => changes.add(change.value),
        ),
        observer: registry,
        label: 'View',
      );
      addTearDown(instance.dispose);
      final api = instance.api, parts = instance.parts;
      expect((api.itemSlot, api.groupSlot), ('item', 'root'));
      final focused = <String>[];
      api.bindFocusHandler(focused.add);
      for (final value in ['list', 'grid', 'board']) {
        instance.mountPart('item').update(const {}, {'value': value}, const {});
      }
      await Future<void>.delayed(Duration.zero);
      expect(api.items, ['list', 'grid', 'board']);
      expect(
        parts.root.resolve(null).orientation,
        SegmentedControlOrientation.vertical,
      );
      expect(parts.indicator.resolve(true).followHover, isTrue);
      expect(parts.item.resolve('list').tabStop, isTrue);
      expect(parts.input.resolve('grid').name, 'view');

      expect(parts.item.resolve('list').navigate('ArrowRight'), isTrue);
      expect(parts.item.resolve('grid').navigate('ArrowDown'), isTrue);
      expect((api.value, focused.last), ('board', 'board'));
      expect(changes, ['grid', 'board']);

      expect(
        (await registry.act([
          AgentStep('View', 'setValue', ['grid']),
        ])).status,
        AgentStatus.completed,
      );
      expect(instance.context.state, 'grid');
    },
  );
}
