import 'package:test/test.dart';
import 'package:ui_sdk_core/src/change_request.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

// Commands run in one tick build on the value the last controlled change asked
// for, while the getters keep the owner's value.
void main() {
  test(
    'a latest value lasts until its owner answers or the tick ends',
    () async {
      var rendered = 0;
      final latest = LatestValue<int>(() => rendered);
      latest.ask(1);
      latest.ask(latest.value + 1);
      expect((latest.value, latest.pending), (2, true));
      // An equal answer still settles it.
      latest.clear();
      expect(latest.value, 0);
      latest.ask(5);
      await null;
      expect((latest.value, latest.pending), (0, false));
      rendered = 7;
      expect(latest.value, 7);
    },
  );

  test('grouped checkboxes and their parent chain in one tick', () {
    for (final values in [
      ['a'],
      ['a', 'b'],
    ]) {
      final asked = <List<String>>[];
      final group = checkboxGroupPrimitive.create(
        SdkCheckboxGroupOptions.declarative(
          value: const [],
          allValues: values,
          onValueChange: (e) => asked.add(e.value),
        ),
      );
      addTearDown(group.dispose);
      final children = [
        for (final value in values)
          checkboxPrimitive.create(
            SdkCheckboxOptions.declarative(group: group.api, value: value),
          ),
      ];
      final parent = checkboxPrimitive.create(
        SdkCheckboxOptions.declarative(group: group.api, parent: true),
      );
      for (final instance in [...children, parent]) {
        addTearDown(instance.dispose);
      }
      for (final child in children) {
        child.api.press();
      }
      expect(asked.last, values);
      // Every child was just asked for, so the parent clears them.
      parent.api.press();
      expect(asked.last, isEmpty);
      children.first.api.press();
      expect(asked.last, ['a']);
      expect(parent.api.checked, CheckState.unchecked);
    }
  });

  test('toggles, steps and pages chain', () {
    final checks = <bool>[];
    final check = CheckController<bool>(
      initial: false,
      controlled: true,
      next: (value) => !value,
      onChange: (e) => checks.add(e.value),
    );
    check.toggle();
    check.toggle();
    expect(checks, [true, false]);
    expect(check.value, false);

    final numbers = <double?>[];
    final number = NumberInputController(
      initial: 0,
      controlled: true,
      onChange: (e) => numbers.add(e.value),
    );
    number.stepBy(1);
    number.stepBy(1);
    expect(numbers, [1, 2]);
    expect(number.value, 0);

    final months = <DateTime>[];
    final calendar = CalendarController(
      initialMonth: DateTime.utc(2026, 10),
      controlledMonth: true,
      onMonthChange: (e) => months.add(e.value),
    );
    calendar.page(1);
    calendar.page(1);
    expect(months, [DateTime.utc(2026, 11), DateTime.utc(2026, 12)]);
    expect(calendar.month, DateTime.utc(2026, 10));

    final spreads = <List<double>>[], commits = <List<double>>[];
    final slider = SliderController(
      initial: [50],
      controlled: true,
      onChange: (e) => spreads.add(e.value),
      onCommit: (e) => commits.add(e.value),
    );
    final start = slider.values;
    slider.move(0, 60, SliderReason.accessibilityAdjust);
    expect(slider.changedFrom(start), true);
    slider.commit(0, SliderReason.accessibilityAdjust);
    expect(commits, [
      [60],
    ]);
    expect(slider.values, [50]);
  });

  test('a canceled change keeps the one before it', () {
    final asked = <double?>[];
    final c = NumberInputController(
      initial: 0,
      controlled: true,
      onChange: (e) {
        asked.add(e.value);
        if (asked.length == 2) e.cancel();
      },
    );
    for (var i = 0; i < 3; i++) {
      c.stepBy(1);
    }
    expect(asked, [1, 2, 2]);
  });

  test('lists chain', () {
    const options = [
      SelectOption('onion', 'Onion'),
      SelectOption('basil', 'Basil'),
    ];
    final picks = <List<String>>[];
    final list = ListboxController(
      options,
      multiple: true,
      controlled: true,
      onChange: (e) => picks.add(e.value),
    );
    list.press('onion');
    list.press('basil');
    list.press('onion');
    expect(picks, [
      ['onion'],
      ['onion', 'basil'],
      ['basil'],
    ]);
    expect(list.value, isEmpty);
  });

  test('combobox choices chain within their limit', () {
    final picks = <List<String>>[];
    final c = ComboboxController(
      const [SelectOption('ng', 'Angular'), SelectOption('as', 'Astro')],
      multiple: true,
      controlled: true,
      maxSelected: 1,
      onChange: (e) => picks.add(e.value),
    );
    addTearDown(c.dispose);
    c.choose('ng');
    expect(c.choose('as'), false);
    c.choose('ng');
    expect(picks, [
      ['ng'],
      <String>[],
    ]);
  });

  test('select choices chain', () {
    final picks = <List<String>>[];
    final c = SelectController(
      const [SelectOption('a', 'A'), SelectOption('b', 'B')],
      multiple: true,
      controlled: true,
      onChange: (e) => picks.add(e.value),
    );
    addTearDown(c.dispose);
    c.choose('a');
    c.choose('b');
    c.choose('a');
    expect(picks, [
      ['a'],
      ['a', 'b'],
      ['b'],
    ]);
  });

  test('crop commands build on the crop just asked for', () {
    final asked = <CropValue>[];
    final c = ImageCropperController(
      width: 200,
      height: 200,
      controlled: true,
      onChange: (e) => asked.add(e.value),
    );
    final before = c.value;
    c.flip();
    c.flip(horizontal: false);
    expect(asked.last.flipX && asked.last.flipY, true);
    expect(c.value, before);
  });

  test('tree branches chain', () {
    final expansions = <List<String>>[];
    final tree = TreeController(
      treeFromPaths(['a/one', 'b/two']),
      controlledExpansion: true,
      onExpand: (e) => expansions.add(e.value),
    );
    tree.expand('a');
    tree.expand('b');
    tree.collapse('a');
    expect(expansions, [
      ['a'],
      ['a', 'b'],
      ['b'],
    ]);
    expect(tree.expanded, isEmpty);
  });

  test('a popup asked open then closed settles its opening', () async {
    final asks = <bool>[];
    final c = PopoverController<void, String>(
      controlledOpen: false,
      onOpenChange: (e) => asks.add(e.value),
    );
    final result = c.open();
    expect(c.open(), isNotNull);
    c.toggle();
    expect(asks, [true, false]);
    expect(c.isOpen, false);
    expect((await result!).reason, PopupReason.imperative);
    c.unmount();
  });

  test('a popup asked closed then open again stays open', () {
    final asks = <bool>[];
    final c = PopoverController<void, void>(
      controlledOpen: false,
      onOpenChange: (e) => asks.add(e.value),
    );
    final session = c.open();
    c.syncOpen(true);
    c.close();
    c.toggle();
    expect(asks, [true, false, true]);
    c.syncOpen(true);
    expect(c.isOpen, true);
    expect(session, isNotNull);
    c.unmount();
  });

  test('a date input edits the fields it asked for', () {
    final asked = <String?>[];
    final c = DateInputController(
      initial: '2026-10-16',
      controlled: true,
      onChange: (e) => asked.add(e.value),
    );
    c.step(DatePart.day, 1);
    c.step(DatePart.month, 1);
    expect(asked, ['2026-10-17', '2026-11-17']);
    expect(c.value, '2026-10-16');
  });
}
