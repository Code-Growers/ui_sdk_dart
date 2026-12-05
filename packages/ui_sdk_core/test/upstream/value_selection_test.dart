import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream value-selection.test.ts cases: a caller that
/// edits its selected list in place and hands the same list over again.
void main() {
  Future<
    (
      PrimitiveInstance<
        SdkListboxOptions,
        List<String>,
        ListboxApi,
        ListboxParts
      >,
      void Function(),
    )
  >
  selectedList(List<String> value) async {
    SdkListboxOptions options() =>
        SdkListboxOptions.declarative(multiple: true, value: value);
    final instance = listboxPrimitive.create(options());
    addTearDown(instance.dispose);
    for (final key in ['basil', 'cheese', 'olive']) {
      instance.mountPart('item').update(const {}, {
        'value': key,
        'label': key,
      }, const {});
    }
    await Future<void>.delayed(Duration.zero);
    return (instance, () => instance.updateOptions(options()));
  }

  bool selected(
    PrimitiveInstance<SdkListboxOptions, List<String>, ListboxApi, ListboxParts>
    instance,
    String key,
  ) => instance.parts.item.resolve(ListboxItemProps(key)).selected;

  test('an item pushed into the selected list is selected', () async {
    final value = ['basil'];
    final (instance, handOver) = await selectedList(value);
    expect(selected(instance, 'cheese'), isFalse);
    value.add('cheese');
    handOver();
    expect(selected(instance, 'cheese'), isTrue);
    expect(instance.api.controller.value, ['basil', 'cheese']);
  });

  test('an item spliced out of the selected list is unselected', () async {
    final value = ['basil', 'cheese'];
    final (instance, handOver) = await selectedList(value);
    expect(selected(instance, 'basil'), isTrue);
    value.removeAt(0);
    handOver();
    expect(selected(instance, 'basil'), isFalse);
    expect(instance.api.controller.value, ['cheese']);
  });

  test('a selected list reordered in place submits in its new order', () {
    // The Dart listbox submits in option order unless it preserves selection
    // order, so the reorder is checked through the multiple select primitive.
    const items = [
      SelectOption('basil', 'basil'),
      SelectOption('cheese', 'cheese'),
      SelectOption('olive', 'olive'),
    ];
    final value = ['basil', 'cheese', 'olive'];
    SdkSelectOptions options() => SdkSelectOptions.declarative(
      id: 'l',
      items: items,
      multiple: true,
      value: value,
      name: 'toppings',
    );
    final instance = selectPrimitive.create(options());
    addTearDown(instance.dispose);
    expect(instance.parts.formInput.resolve(null).values, value);
    final reversed = value.reversed.toList();
    value
      ..clear()
      ..addAll(reversed);
    instance.updateOptions(options());
    expect(instance.parts.formInput.resolve(null).values, [
      'olive',
      'cheese',
      'basil',
    ]);
  });
}
