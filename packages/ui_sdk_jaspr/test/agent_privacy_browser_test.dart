@TestOn('browser')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

const _secret = {'data-agent-secret': ''};
const _hidden = {'data-agent-hidden': ''};

void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<void> show(ClientTester tester, Component child) async {
    tester.pumpComponent(SdkObservationScope(registry: registry, child: child));
    await pumpEventQueue();
  }

  web.Element byId(String id) => web.document.getElementById(id)!;
  String page() => [
    for (final entry in registry.snapshot())
      [
        entry.component,
        entry.label,
        entry.state,
        entry.row,
        [for (final item in entry.items) '${item.value} ${item.label}'],
      ].join(' '),
  ].join('\n');
  Future<AgentStatus> act(
    String ref,
    String action, [
    List<Object?> args = const [],
  ]) async => (await registry.act([AgentStep(ref, action, args)])).status;

  testClient('a password stays private while its page shows it', (
    tester,
  ) async {
    final finished = InputController(initial: 'finished-secret');
    final authored = InputController(initial: 'authored-secret');
    late void Function(InputType) show_;
    await show(
      tester,
      _Switch<InputType>(
        InputType.password,
        bind: (set) => show_ = set,
        builder: (type) => div([
          SdkDomObservation(
            id: 'native',
            child: input(
              id: 'native-field',
              type: type,
              value: 'native-secret',
              attributes: const {
                'data-agent-native': '',
                'aria-label': 'Native',
              },
            ),
          ),
          SdkInput(
            id: 'finished',
            label: 'Finished',
            controller: finished,
            type: type,
          ),
          SdkPrimitive(
            definition: inputPrimitive,
            options: SdkInputOptions(controller: authored),
            observationLabel: 'Authored',
            builder: (_) => SdkDomPart(
              slot: 'root',
              tag: 'input',
              attributes: {'type': type.value},
            ),
          ),
          SdkInput(
            id: 'plain',
            label: 'Plain',
            controller: InputController(initial: 'plain text'),
          ),
        ]),
      ),
    );
    for (final type in [InputType.password, InputType.text]) {
      show_(type);
      await pumpEventQueue();
      expect(page(), contains('Native'));
      expect(page(), contains('plain text'));
      for (final kind in ['native', 'finished', 'authored']) {
        expect(page(), isNot(contains('$kind-secret')));
      }
    }
    // The element can serve another field later.
    byId('native-field').setAttribute('id', 'other');
    await pumpEventQueue();
    expect(page(), contains('native-secret'));
  });

  testClient('sensitive autofill hints keep fields and selects private', (
    tester,
  ) async {
    SelectController year() => SelectController(const [
      SelectOption('2031', 'Expires 2031'),
      SelectOption('2032', 'Expires 2032'),
    ], initial: '2031');
    await show(
      tester,
      div([
        SdkPrimitive(
          definition: inputPrimitive,
          options: SdkInputOptions(
            controller: InputController(initial: '4242'),
          ),
          observationLabel: 'Card',
          builder: (_) => const SdkDomPart(
            slot: 'root',
            tag: 'input',
            attributes: {'autocomplete': 'section-a cc-number'},
          ),
        ),
        SdkSelect(
          id: 'year',
          label: 'Year',
          placeholder: 'Choose',
          controller: year(),
          autocomplete: 'cc-exp-year',
        ),
        SdkPrimitive(
          definition: selectPrimitive,
          options: SdkSelectOptions(
            id: 'typed-year',
            label: 'Typed year',
            controller: year(),
          ),
          observationLabel: 'Typed year',
          builder: (_) => const SdkSelectPart(autocomplete: 'cc-exp-year'),
        ),
        SdkSelect(
          id: 'open',
          label: 'Open year',
          placeholder: 'Choose',
          controller: year(),
        ),
      ]),
    );
    final [card, select, typed, open] = registry.snapshot();
    expect(card.state, {'value': '[redacted]'});
    expect(select.state['value'], '[redacted]');
    expect(typed.state['value'], '[redacted]');
    expect([...select.items, ...typed.items], isEmpty);
    expect(open.state['value'], ['2031']);
  });

  testClient('portalled content keeps the marks where it is declared', (
    tester,
  ) async {
    final dialog = DialogController<void, void>();
    final popover = PopoverController<void, void>();
    await show(
      tester,
      div([
        div(id: 'area', [
          SdkPortal(
            child: div([
              SdkInput(
                id: 'name',
                label: 'Name',
                controller: InputController(initial: 'private text'),
              ),
              SdkButton(builder: (_) => const Component.text('Save it')),
            ]),
          ),
          SdkDialog<void, void>(
            id: 'dialog',
            title: 'Private title',
            controller: dialog,
            content: (_) => const Component.text('Body'),
          ),
          SdkPopover<void, void>(
            id: 'popover',
            title: 'Private heading',
            label: 'Private label',
            trigger: 'Trigger',
            controller: popover,
            content: (_) => const Component.text('Body'),
          ),
        ]),
      ]),
    );
    dialog.open();
    popover.open();
    await pumpEventQueue();
    expect(page(), contains('private text'));
    expect(page(), contains('Private title'));
    expect(page(), contains('Save it'));
    byId('area').setAttribute('data-agent-secret', '');
    expect(page(), contains('[redacted]'));
    expect(page(), isNot(contains('private text')));
    expect(page(), isNot(contains('Private')));
    expect(page(), isNot(contains('Save it')));
    byId('area')
      ..removeAttribute('data-agent-secret')
      ..setAttribute('data-agent-hidden', '');
    expect(registry.snapshot(), isEmpty);
  });

  testClient('a primitive without an element of its own keeps the marks', (
    tester,
  ) async {
    Component field(String name, String type) => SdkPrimitive(
      definition: inputPrimitive,
      options: SdkInputOptions(controller: InputController(initial: name)),
      observationLabel: 'Field',
      builder: (_) => Component.fragment([
        const Component.text('Before'),
        SdkDomPart(slot: 'root', tag: type),
        const Component.text('After'),
      ]),
    );
    await show(
      tester,
      div([
        div(attributes: _secret, [field('secret-value', 'input')]),
        div(attributes: _hidden, [field('hidden-value', 'textarea')]),
        div([field('open-value', 'input')]),
      ]),
    );
    expect(registry.snapshot().map((entry) => entry.state['value']), [
      '[redacted]',
      'open-value',
    ]);
  });

  testClient('a mark on the part that stands for the whole primitive counts', (
    tester,
  ) async {
    Component wrap(String slot, Map<String, String> marks, [Component? item]) =>
        div([
          SdkDomPart(
            slot: slot,
            tag: 'div',
            attributes: marks,
            children: [?item],
          ),
        ]);
    final slider = SliderController(initial: [40]);
    await show(
      tester,
      div([
        for (final marks in [_secret, _hidden, const <String, String>{}]) ...[
          SdkPrimitive(
            definition: sliderPrimitive,
            options: SdkSliderOptions(controller: slider),
            observationLabel: 'Slider',
            builder: (_) => wrap('root', marks),
          ),
          SdkPrimitive(
            definition: checkboxGroupPrimitive,
            options: const SdkCheckboxGroupOptions.declarative(
              defaultValue: ['a'],
            ),
            observationLabel: 'Checks',
            builder: (_) => wrap('group', marks),
          ),
          SdkPrimitive(
            definition: radioGroupPrimitive,
            options: const SdkRadioGroupOptions.declarative(defaultValue: 'a'),
            observationLabel: 'Radios',
            builder: (_) => wrap('group', marks),
          ),
        ],
      ]),
    );
    final found = registry.snapshot();
    expect(found, hasLength(6));
    expect(
      found.take(3).map((entry) => entry.state['value']),
      everyElement('[redacted]'),
    );
    expect('${found.skip(3).map((entry) => entry.state)}', contains('40'));
    expect(
      '${found.skip(3).map((entry) => entry.state)}',
      isNot(contains('[redacted]')),
    );
  });

  testClient('headless tabs and radios leave out marked items', (tester) async {
    late RadioGroupApi radios;
    late TabsApi tabs;
    Component item(String slot, String value, Map<String, String> marks) =>
        SdkPrimitivePart(
          slot: slot,
          properties: {'value': value},
          builder: (_) => SdkDomPart(
            slot: slot,
            tag: 'button',
            attributes: {'type': 'button', ...marks},
            children: [Component.text('Label $value')],
          ),
        );
    List<Component> items(String slot) => [
      item(slot, 'open', const {}),
      item(slot, 'secret', _secret),
      item(slot, 'hidden', _hidden),
    ];
    await show(
      tester,
      div([
        SdkPrimitive(
          definition: radioGroupPrimitive,
          options: const SdkRadioGroupOptions.declarative(),
          observationLabel: 'Radios',
          builder: (instance) {
            radios = instance.api;
            return div(items('root'));
          },
        ),
        SdkPrimitive(
          definition: tabsPrimitive,
          options: const SdkTabsOptions.declarative(defaultValue: 'open'),
          observationLabel: 'Tabs',
          builder: (instance) {
            tabs = instance.api;
            return div(items('tab'));
          },
        ),
      ]),
    );
    final found = registry.snapshot();
    for (final entry in found.take(2)) {
      expect(entry.items.map((item) => item.value), ['open']);
    }
    expect('${found.expand((entry) => entry.closed)}', isNot(contains('sec')));
    for (final name in ['Radios', 'Tabs']) {
      for (final value in ['secret', 'hidden', 'Label secret']) {
        expect(await act(name, 'setValue', [value]), AgentStatus.refused);
      }
      expect(await act(name, 'setValue', ['open']), AgentStatus.completed);
    }
    expect([radios.value, tabs.value], ['open', 'open']);
    // A person still reaches them.
    expect(radios.setValue('secret'), isTrue);
  });

  testClient('a listbox keeps options its page hides from an agent', (
    tester,
  ) async {
    final list = ListboxController(const [
      SelectOption('a', 'Apple'),
      SelectOption('b', 'Bear'),
      SelectOption('c', 'Cherry'),
      SelectOption('d', 'Date'),
    ], multiple: true);
    await show(
      tester,
      SdkListbox(id: 'list', label: 'Animals', controller: list),
    );
    byId('list-b').setAttribute('style', 'display:none');
    byId('list-c').setAttribute('data-agent-hidden', '');
    byId('list-d').setAttribute('data-agent-secret', '');
    for (final value in ['b', 'c', 'd', 'Bear']) {
      expect(
        await act('Animals', 'setValue', [
          [value],
        ]),
        AgentStatus.refused,
      );
    }
    expect(list.value, isEmpty);
    expect(
      registry
          .query(within: 'Animals')
          .expand((entry) => entry.items)
          .map((item) => item.value),
      ['a'],
    );
    expect(await act('Animals', 'selectAll'), AgentStatus.completed);
    expect(list.value, ['a']);
    expect(list.selectAll(), isTrue);
    expect(list.value, ['a', 'b', 'c', 'd']);
  });

  testClient('the menus of a typed menubar keep its marks', (tester) async {
    final file = SdkMenuController(const [MenuEntry('new', 'Private entry')]);
    addTearDown(file.dispose);
    late void Function(String) mark;
    await show(
      tester,
      _Switch<String>(
        '',
        bind: (set) => mark = set,
        builder: (mark) => SdkPrimitive(
          definition: menubarPrimitive,
          options: SdkMenubarOptions.declarative(
            id: 'bar',
            entries: [MenubarEntry('file', 'File', file)],
          ),
          secret: mark == 'secret',
          offLimits: mark == 'off limits',
          builder: (_) => const SdkMenubarPart(),
        ),
      ),
    );
    AgentComponent menu() => registry.snapshot(component: 'menu').single;
    expect(menu().state, isNot(contains('value')));
    final ref = menu().ref;
    mark('secret');
    await pumpEventQueue();
    expect(menu().state['value'], '[redacted]');
    expect(menu().items, isEmpty);
    expect(
      await act(ref, 'press', ['Private entry']),
      isNot(AgentStatus.completed),
    );
    mark('off limits');
    await pumpEventQueue();
    expect(registry.snapshot(), isEmpty);
    expect(await act(ref, 'setOpen', [true]), AgentStatus.unavailable);
    expect(file.open, isFalse);
  });

  testClient('a private toggle group keeps its toggles from a toolbar', (
    tester,
  ) async {
    ToggleGroupController group(String id, {bool secret = false}) =>
        ToggleGroupController(
          [ToggleItem(id, 'Toggle $id')],
          initial: [id],
          secret: secret,
        );
    await show(
      tester,
      SdkToolbar(
        id: 'tools',
        label: 'Tools',
        controller: ToolbarController([
          group('open').asToolbarGroup('Open'),
          group('private', secret: true).asToolbarGroup('Private'),
        ]),
      ),
    );
    expect(registry.snapshot(component: 'toolbar').single.buttons, [
      'Toggle open',
    ]);
  });

  testClient('row text leaves out a neighbour marked in its options', (
    tester,
  ) async {
    Component neighbour(String text, {bool secret = false, bool off = false}) =>
        SdkPrimitive(
          definition: sliderPrimitive,
          options: SdkSliderOptions(controller: SliderController()),
          secret: secret,
          offLimits: off,
          builder: (_) =>
              SdkDomPart(slot: 'root', tag: 'span', children: [.text(text)]),
        );
    await show(
      tester,
      ul([
        li([
          const Component.text('Invoice 7'),
          neighbour('shown'),
          neighbour('private', secret: true),
          neighbour('kept', off: true),
          SdkButton(builder: (_) => const Component.text('Pay')),
        ]),
      ]),
    );
    expect(
      registry.snapshot(component: 'button').single.row,
      'Invoice 7 shown',
    );
  });

  testClient('row text leaves out a select its autofill hint makes private', (
    tester,
  ) async {
    SelectController years() => SelectController(const [
      SelectOption('2031', 'Expires 2031'),
    ], initial: '2031');
    Component row(String button, Component child) => li([
      const Component.text('Card '),
      child,
      SdkButton(builder: (_) => Component.text(button)),
    ]);
    Component typed(String id, {String? hint}) => SdkPrimitive(
      definition: selectPrimitive,
      options: SdkSelectOptions(id: id, controller: years()),
      builder: (_) => SdkSelectPart(autocomplete: hint),
    );
    await show(
      tester,
      ul([
        row(
          'open',
          SdkSelect(id: 'a', label: '', placeholder: '', controller: years()),
        ),
        row(
          'finished',
          SdkSelect(
            id: 'b',
            label: '',
            placeholder: '',
            controller: years(),
            autocomplete: 'cc-exp-year',
          ),
        ),
        row('open typed', typed('c')),
        row('typed', typed('d', hint: 'cc-exp-year')),
      ]),
    );
    expect(
      {
        for (final button in registry.snapshot(component: 'button'))
          button.label: button.row,
      },
      {
        'open': 'Card Expires 2031',
        'finished': 'Card',
        'open typed': 'Card Select Expires 2031',
        'typed': 'Card',
      },
    );
  });

  testClient('the first change after a mark goes keeps the value before it', (
    tester,
  ) async {
    late void Function(bool) mark;
    final own = InputController(initial: 'private');
    final around = InputController(initial: 'private');
    final open = InputController(initial: 'before');
    await show(
      tester,
      _Switch<bool>(
        true,
        bind: (set) => mark = set,
        builder: (marked) => div([
          SdkInput(id: 'own', label: 'Own', controller: own, secret: marked),
          div(id: 'area', attributes: marked ? _hidden : const {}, [
            SdkInput(id: 'around', label: 'Around', controller: around),
          ]),
          SdkInput(id: 'open', label: 'Open', controller: open),
          SdkPrimitive(
            definition: inputPrimitive,
            options: SdkInputOptions.declarative(
              value: marked ? 'private' : 'public',
            ),
            observationLabel: 'Typed',
            offLimits: marked,
            builder: (_) => const SdkDomPart(slot: 'input', tag: 'input'),
          ),
          SdkDomObservation(
            id: 'native',
            child: input(
              id: 'plain',
              type: InputType.text,
              value: 'private',
              attributes: {
                'data-agent-native': '',
                'aria-label': 'Plain',
                if (marked) ..._secret,
              },
            ),
          ),
        ]),
      ),
    );
    final events = <String?, ObservedChange>{};
    registry.subscribe((event) => events.putIfAbsent(event.label, () => event));
    mark(false);
    await pumpEventQueue();
    own.setValue('public');
    around.setValue('public');
    open.setValue('public');
    (byId('plain') as web.HTMLInputElement)
      ..value = 'public'
      ..dispatchEvent(web.Event('input', web.EventInit(bubbles: true)));
    expect(
      {for (final event in events.values) event.label: event.previous},
      {
        'Own': '[redacted]',
        'Around': '[redacted]',
        'Typed': '[redacted]',
        'Plain': '[redacted]',
        'Open': 'before',
      },
    );
    expect({for (final event in events.values) event.value}, {'public'});
    own.setValue('later');
    expect(registry.snapshot(component: 'input').first.state['value'], 'later');
  });

  testClient('controls that mount later keep only the marks they have', (
    tester,
  ) async {
    late void Function(bool) mount;
    final toggles = <ToggleGroupController>[];
    final checks = <CheckboxGroupController>[];
    final combos = <ComboboxController>[];
    List<Component> controls(String at) {
      toggles.add(
        ToggleGroupController(
          const [ToggleItem('a', 'A'), ToggleItem('b', 'B')],
          initial: ['a'],
        ),
      );
      checks.add(
        CheckboxGroupController(
          const [CheckboxChoice('a', 'A'), CheckboxChoice('b', 'B')],
          initial: ['a'],
        ),
      );
      combos.add(
        ComboboxController(
          const [SelectOption('a', 'A'), SelectOption('b', 'B')],
          initial: ['a'],
        ),
      );
      return [
        SdkToggleGroup(
          id: '$at-toggles',
          label: '$at toggles',
          controller: toggles.last,
        ),
        SdkCheckboxGroup(
          id: '$at-checks',
          label: '$at checks',
          controller: checks.last,
        ),
        SdkCombobox(
          id: '$at-combo',
          label: '$at combo',
          controller: combos.last,
        ),
      ];
    }

    final open = controls('open'), marked = controls('marked');
    await show(
      tester,
      _Switch<bool>(
        false,
        bind: (set) => mount = set,
        builder: (mounted) => div([
          div(id: 'open', [if (mounted) ...open]),
          div(id: 'marked', attributes: _secret, [if (mounted) ...marked]),
        ]),
      ),
    );
    final events = <ObservedChange>[];
    registry.observe(events.add);
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    mount(true);
    await pumpEventQueue();
    // The marks go before anyone looks.
    byId('marked').removeAttribute('data-agent-secret');
    (byId('open-toggles').querySelectorAll('button').item(1) as web.HTMLElement)
        .click();
    expect(toggles.first.value, isNot(['a']));
    expect(events.single.redacted, isFalse);
    expect(history.seek(0), isTrue);
    expect(toggles.first.value, ['a']);
    events.clear();
    for (final group in toggles) {
      group.setValue(['b']);
    }
    for (final group in checks) {
      group.setValue(['b']);
    }
    for (final combo in combos) {
      combo.setValue(['b']);
    }
    final previous = {for (final event in events) event.label: event.previous};
    expect(previous, {
      // The undo above left this one with a value nobody marked.
      'open toggles': ['a'],
      'open checks': ['a'],
      'open combo': 'a',
      'marked toggles': '[redacted]',
      'marked checks': '[redacted]',
      'marked combo': '[redacted]',
    });
  });

  testClient('a mark on the page is not outlived by what it covers', (
    tester,
  ) async {
    late void Function(bool) keep;
    final input = InputController(initial: 'before');
    await show(
      tester,
      _Switch<bool>(
        true,
        bind: (set) => keep = set,
        builder: (kept) => div(id: 'area', [
          if (kept) SdkInput(id: 'field', label: 'Field', controller: input),
        ]),
      ),
    );
    expect(page(), contains('before'));
    keep(false);
    await pumpEventQueue();
    // Nobody marked it, so its value is remembered.
    expect(registry.snapshot().single.offPage, isTrue);
    expect(page(), contains('before'));
    keep(true);
    await pumpEventQueue();
    expect(page(), contains('before'));
    byId('area').setAttribute('data-agent-hidden', '');
    input.setValue('private');
    expect(registry.snapshot(), isEmpty);
    keep(false);
    await pumpEventQueue();
    expect(registry.snapshot(), isEmpty);
  });
}

/// Rebuilds [builder] with the value the test sets.
class _Switch<T> extends StatefulComponent {
  const _Switch(this.initial, {required this.bind, required this.builder});
  final T initial;
  final void Function(void Function(T value)) bind;
  final Component Function(T value) builder;
  @override
  State<_Switch<T>> createState() => _SwitchState<T>();
}

class _SwitchState<T> extends State<_Switch<T>> {
  late T value = component.initial;
  @override
  void initState() {
    super.initState();
    component.bind((next) => setState(() => value = next));
  }

  @override
  Component build(BuildContext context) => component.builder(value);
}
