import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('rating previewOnHover disables hover previews when false', () {
    final controller = RatingController(previewOnHover: false);
    controller.preview(4);
    expect(controller.highlighted, isNull);
    expect(controller.fill(4), 0);

    final primitive = ratingPrimitive.create(
      const SdkRatingOptions.declarative(previewOnHover: false),
    );
    primitive.parts.radio.resolve(3).hover();
    expect(primitive.api.controller.highlighted, isNull);

    primitive.updateOptions(
      const SdkRatingOptions.declarative(previewOnHover: true),
    );
    primitive.parts.radio.resolve(3).hover();
    expect(primitive.api.controller.highlighted, 3);
    primitive.dispose();
  });

  test('toggle supports mixed pressed state and schema parsing', () {
    final schema = primitiveSchemas['toggle']!;
    expect(schema.readAttributes({'pressed': 'mixed'})['pressed'], 'mixed');
    expect(schema.readAttributes({'pressed': 'true'})['pressed'], true);
    expect(schema.readAttributes({'pressed': 'false'})['pressed'], false);

    final changes = <ToggleChange>[];
    final uncontrolled = togglePrimitive.create(
      ToggleOptions(defaultMixed: true, onChange: changes.add),
    );
    expect(uncontrolled.api.isMixed, isTrue);
    expect(uncontrolled.api.isPressed, isFalse);
    expect(uncontrolled.parts.root.resolve(null).mixed, isTrue);
    expect(uncontrolled.parts.root.resolve(null).pressed, isFalse);

    expect(uncontrolled.api.press(), isTrue);
    expect(changes.single.value, isTrue);
    expect(uncontrolled.api.isMixed, isFalse);
    expect(uncontrolled.api.isPressed, isTrue);
    uncontrolled.dispose();

    final controlled = togglePrimitive.create(
      ToggleOptions(mixed: true, onChange: changes.add),
    );
    expect(controlled.api.isMixed, isTrue);
    expect(controlled.api.setPressed(false), isTrue);
    expect(changes.last.value, isFalse);
    expect(controlled.api.isMixed, isTrue);
    controlled.updateOptions(const ToggleOptions(mixed: false, pressed: false));
    expect(controlled.api.isMixed, isFalse);
    expect(controlled.api.isPressed, isFalse);
    controlled.dispose();
  });

  test('resizable handle toggle resets non-collapsible handle to start', () {
    final reasons = <ResizeReason>[];
    final c = ResizableController(
      const [ResizablePanel('a'), ResizablePanel('b'), ResizablePanel('c')],
      initial: const [20, 30, 50],
      onChange: (change) => reasons.add(change.reason),
    );
    c.setLayout(const [35, 35, 30]);
    expect(c.layout, [35, 35, 30]);

    // Enter only toggles collapsible panels and leaves non-collapsible alone.
    c.key(1, 'Enter');
    expect(c.layout, [35, 35, 30]);

    // Double-click (toggle) resets handle 1 back to 20 + 30 = 50% cumulative.
    expect(c.toggle(1), isTrue);
    expect(reasons.last, ResizeReason.handleReset);
    expect(c.layout[0] + c.layout[1], closeTo(50, 1e-4));
    expect(c.layout[2], closeTo(50, 1e-4));
  });

  test('trigger menu maxVisible caps filtered items', () {
    final editor = TokenInputController();
    final menu = TriggerMenuController(
      editor,
      const [
        TriggerDefinition(
          '@',
          maxVisible: 2,
          items: [
            SelectOption('1', 'Alice'),
            SelectOption('2', 'Alex'),
            SelectOption('3', 'Alina'),
            SelectOption('4', 'Bob'),
          ],
        ),
      ],
    );
    editor.replace(0, 0, const [TokenText('@al')]);
    expect(menu.open, isTrue);
    expect(menu.items.map((o) => o.value), ['1', '2']);
    menu.dispose();
  });

  test('history undoSource restores keys newest first', () {
    final registry = ObservationRegistry();
    final order = <String>[];
    var tab = 'a', field = 'initial';
    final tabControl = registry.attach(
      'tabs',
      label: 'Tab',
      read: () => {'value': tab},
      restore: (key, expected, next) {
        order.add('tab');
        tab = next as String;
        return true;
      },
    );
    final fieldControl = registry.attach(
      'input',
      label: 'Field',
      read: () => {'value': field},
      restore: (key, expected, next) {
        order.add('field');
        field = next as String;
        return true;
      },
    );
    final history = SdkHistory(registry, coalesce: false);

    withChangeSource(ChangeSource.agent, () {
      tab = 'b';
      tabControl.change('value', 'a', 'b', 'imperative');
      field = 'edited';
      fieldControl.change('value', 'initial', 'edited', 'imperative');
    });

    expect(history.undoSource(ChangeSource.agent), isEmpty);
    expect(order, ['field', 'tab']);
    history.dispose();
    tabControl.detach();
    fieldControl.detach();
  });

  test('agent look-behind leaves peeked tabs out of history', () async {
    final registry = ObservationRegistry();
    final history = SdkHistory(registry, coalesce: false);
    var tab = 'first';
    ObservedControl? hiddenButton;
    late ObservedControl tabsControl;
    tabsControl = registry.attach(
      'tabs',
      label: 'Sections',
      read: () => {'value': tab},
      places: () => AgentPlaces(
        action: 'setValue',
        read: () => tab,
        open: (value) {
          final previous = tab;
          tab = value as String;
          tabsControl.change('value', previous, tab, 'imperative');
          if (tab == 'second') {
            hiddenButton ??= registry.attach(
              'button',
              label: 'Save',
              actions: () => {'press': (_) => true},
            );
          } else {
            hiddenButton?.detach();
            hiddenButton = null;
          }
          return true;
        },
        restore: (value) {
          final previous = tab;
          tab = value as String;
          tabsControl.change('value', previous, tab, 'imperative');
          hiddenButton?.detach();
          hiddenButton = null;
          return true;
        },
        closed: [
          if (tab != 'second')
            const AgentPlace('second', label: 'Second', swaps: true),
        ],
      ),
    );

    // Asking for a nonexistent target peeks behind 'second' and restores 'first',
    // leaving no history entry for the peeked tab.
    final result = await registry.act([AgentStep('Missing', 'press', const [])]);
    expect(result.status, AgentStatus.unavailable);
    expect(tab, 'first');
    expect(history.entries, isEmpty);

    history.dispose();
    hiddenButton?.detach();
    tabsControl.detach();
  });

  test(
    'single-select toggle group checks outgoing toggle confirmation',
    () async {
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<List<String>>();
      final group = ToggleGroupController(
        const [ToggleItem('a', 'Alpha'), ToggleItem('b', 'Beta')],
        initial: const ['a'],
        multiple: false,
      );
      group.bindObservation(binding, registry, label: 'Alignment');
      binding.renderedItemMarks = () => const [
        AgentItem('a', 'Alpha', confirm: 'Switch off Alpha'),
        AgentItem('b', 'Beta'),
      ];

      final result = await registry.act([
        AgentStep('Alignment', 'toggle', const ['b']),
      ]);
      expect(result.status, AgentStatus.confirmationRequired);
      expect(result.message, contains('Switch off Alpha'));
      expect(group.value, ['a']);
      binding.dispose();
    },
  );

  test(
    'range date picker reports [start, end] note and validates setValue',
    () async {
      final registry = ObservationRegistry();
      final binding = ValueObservationBinding<List<String>>();
      final picker = DatePickerController(range: true);
      picker.bindObservation(binding, registry, label: 'Trip dates');

      final found = registry.query(within: 'Trip dates');
      expect(found.single.note, contains('[start, end]'));

      final bad = await registry.act([
        AgentStep('Trip dates', 'setValue', const ['2030-03-12']),
      ]);
      expect(bad.status, AgentStatus.invalidArgument);
      expect(bad.message, contains('[start, end]'));

      final good = await registry.act([
        AgentStep('Trip dates', 'setValue', const [
          ['2030-03-12', '2030-03-14'],
        ]),
      ]);
      expect(good.status, AgentStatus.completed);
      expect(picker.value.map(isoDay), ['2030-03-12', '2030-03-14']);
      binding.dispose();
    },
  );
}
