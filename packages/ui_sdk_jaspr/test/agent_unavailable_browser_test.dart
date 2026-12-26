@TestOn('browser')
library;

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

/// What a person can't use now takes nothing from an agent either. The app's
/// own code still changes it.
void main() {
  const items = [SelectOption('a', 'A'), SelectOption('b', 'B')];
  const copy = [MenuEntry('copy', 'Copy')];
  final tree = [
    TreeItem('src', 'src', children: [TreeItem('lib', 'lib')]),
  ];
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<void> show(ClientTester tester, Component child) async {
    tester.pumpComponent(SdkObservationScope(registry: registry, child: child));
    await pumpEventQueue();
  }

  web.HTMLElement el(String id) =>
      web.document.getElementById(id)! as web.HTMLElement;
  void disable(bool value) =>
      (el('set') as web.HTMLFieldSetElement).disabled = value;

  Future<AgentResult> act(String ref, String action, List<Object?> args) =>
      registry.act([AgentStep(ref, action, args)]);

  Iterable<String> actions(String label) => registry
      .snapshot()
      .where((control) => control.label == label)
      .expand((control) => control.actions);

  Component headless<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
  ) => SdkPrimitive(
    definition: definition,
    options: options,
    observationLabel: 'It',
    builder: (_) => div([
      button(const [.text('Use')]),
    ]),
  );

  void press(web.Element node, String type, {double x = 5, double y = 5}) {
    final box = node.getBoundingClientRect();
    node.dispatchEvent(
      web.PointerEvent(
        type,
        web.PointerEventInit(
          bubbles: true,
          pointerId: 1,
          button: 0,
          clientX: (box.left + x).round(),
          clientY: (box.top + y).round(),
        ),
      ),
    );
  }

  final controls = <String, Component Function()>{
    'headless select': () => headless(
      selectPrimitive,
      const SdkSelectOptions.declarative(id: 'it', items: items),
    ),
    'headless combobox': () => headless(
      comboboxPrimitive,
      const SdkComboboxOptions.declarative(id: 'it', items: items),
    ),
    'headless autocomplete': () => headless(
      autocompletePrimitive,
      const SdkAutocompleteOptions.declarative(id: 'it', items: items),
    ),
    'headless date picker': () => headless(
      datePickerPrimitive,
      const SdkDatePickerOptions.declarative(id: 'it'),
    ),
    'headless date input': () => headless(
      dateInputPrimitive,
      const SdkDateInputOptions.declarative(id: 'it'),
    ),
    'headless calendar': () =>
        headless(calendarPrimitive, const SdkCalendarOptions.declarative()),
    'headless color picker': () => headless(
      colorPickerPrimitive,
      const SdkColorPickerOptions.declarative(id: 'it'),
    ),
    'headless image cropper': () => headless(
      imageCropperPrimitive,
      SdkImageCropperOptions(
        id: 'it',
        controller: ImageCropperController(width: 40, height: 40),
      ),
    ),
    'headless token input': () => headless(
      tokenInputPrimitive,
      const SdkTokenInputOptions.declarative(id: 'it'),
    ),
    'headless tree': () => headless(
      treePrimitive,
      SdkTreeOptions.declarative(id: 'it', items: tree),
    ),
    'headless menu': () => headless(
      menuPrimitive,
      const SdkMenuOptions.declarative(id: 'it', items: copy),
    ),
    'headless menubar': () => headless(
      menubarPrimitive,
      SdkMenubarOptions.declarative(
        id: 'it',
        entries: [MenubarEntry('file', 'File', SdkMenuController(copy))],
      ),
    ),
    'calendar': () => SdkCalendar(
      id: 'it',
      label: 'It',
      controller: CalendarController(initialMonth: DateTime(2026, 3)),
    ),
    'date input': () =>
        SdkDateInput(id: 'it', label: 'It', controller: DateInputController()),
    'color picker': () => SdkColorPicker(
      id: 'it',
      label: 'It',
      controller: ColorPickerController(),
    ),
    'image cropper': () => SdkImageCropper(
      id: 'it',
      label: 'It',
      src: '',
      controller: ImageCropperController(width: 40, height: 40),
    ),
    'pagination': () => SdkPagination(
      label: 'It',
      controller: PaginationController(pageCount: 5),
    ),
    'command': () => SdkCommand(
      id: 'it',
      label: 'It',
      controller: CommandController([CommandItem('run', 'Run')]),
    ),
  };
  for (final MapEntry(key: name, value: build) in controls.entries) {
    testClient('a disabled fieldset locks a $name', (tester) async {
      await show(tester, fieldset(id: 'set', [build()]));
      expect(actions('It'), isNotEmpty);
      disable(true);
      await pumpEventQueue();
      expect(actions('It'), isEmpty);
      final result = await act('It', 'setOpen', [true]);
      expect(result.ok, isFalse);
      expect(result.message, contains('disabled'));
      disable(false);
      await pumpEventQueue();
      expect(actions('It'), isNotEmpty);
    });
  }

  testClient("links in a disabled fieldset work, also for an agent", (
    tester,
  ) async {
    await show(
      tester,
      fieldset(id: 'set', disabled: true, [
        SdkPagination(
          label: 'It',
          controller: PaginationController(pageCount: 5),
          getHref: (page) => '?page=$page',
        ),
      ]),
    );
    expect((await act('It', 'setPage', [2])).ok, isTrue);
  });

  testClient('a disabled fieldset stops a hand on the color area and the crop '
      'handles', (tester) async {
    final color = ColorPickerController(initial: '#336699');
    final crop = ImageCropperController();
    final src = Uri.dataFromString(
      '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="60"/>',
      mimeType: 'image/svg+xml',
    ).toString();
    await show(
      tester,
      fieldset(id: 'set', disabled: true, [
        SdkColorPicker(id: 'color', label: 'Color', controller: color),
        SdkImageCropper(
          id: 'photo',
          label: 'Photo',
          src: src,
          controller: crop,
        ),
      ]),
    );
    await pumpEventQueue();
    for (var i = 0; i < 60 && crop.crop == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    await pumpEventQueue();
    final area =
        el('color').querySelector('[data-slot=color-picker-area]')!
            as web.HTMLElement;
    expect(area.getAttribute('aria-disabled'), 'true');
    expect(area.getAttribute('tabindex'), '-1');
    final before = (color.value, '${crop.value}');
    for (final node in [area, el('photo-selection')]) {
      press(node, 'pointerdown');
      press(node, 'pointermove', x: 20, y: 9);
      press(node, 'pointerup', x: 20, y: 9);
      node.dispatchEvent(
        web.KeyboardEvent(
          'keydown',
          web.KeyboardEventInit(key: 'ArrowRight', bubbles: true),
        ),
      );
    }
    expect((color.value, '${crop.value}'), before);
    // The app still changes them.
    expect(color.setText('#ff0000'), isTrue);
    disable(false);
    await pumpEventQueue();
    expect(area.getAttribute('aria-disabled'), 'false');
    press(area, 'pointerdown', x: 20, y: 9);
    press(area, 'pointerup', x: 20, y: 9);
    expect(color.value, isNot('#ff0000'));
  });

  testClient('a hosted menu goes by its triggers', (tester) async {
    final ran = <String>[];
    late StateSetter update;
    var primary = true, other = true;
    late MenuApi api;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkPrimitive(
            definition: menuPrimitive,
            options: SdkMenuOptions.declarative(
              id: 'edit',
              label: 'Edit',
              items: copy,
              onAction: ran.add,
            ),
            observationLabel: 'It',
            builder: (instance) {
              api = instance.api;
              return div([
                SdkMenuPart(disabled: primary),
                SdkMenuTriggerPart(
                  id: 'more',
                  disabled: other,
                  child: const .text('More'),
                ),
              ]);
            },
          );
        },
      ),
    );
    for (final (action, args) in [
      ('setOpen', [true]),
      ('select', ['copy']),
    ]) {
      final result = await act('It', action, args);
      expect(result.status, AgentStatus.refused);
      expect(result.message, contains('its trigger is disabled'));
    }
    expect(ran, isEmpty);
    expect(api.setOpen(true), isTrue, reason: 'the app opens it');
    await pumpEventQueue();
    api.setOpen(false);
    await pumpEventQueue();
    for (final one in [true, false]) {
      ran.clear();
      update(() => (primary, other) = (!one, one));
      await pumpEventQueue();
      expect((await act('It', 'select', ['copy'])).ok, isTrue);
      expect(ran, ['copy']);
      await pumpEventQueue();
    }
  });

  testClient('a disabled menu also disables a trigger the app renders', (
    tester,
  ) async {
    final ran = <String>[];
    final c = SdkMenuController(copy, onAction: ran.add);
    late StateSetter update;
    var disabled = true;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return div([
            button(id: 'own', const [.text('Own')]),
            SdkMenu(
              id: 'edit',
              label: 'It',
              controller: c,
              externalTrigger: 'own',
              triggerShortcut: 'Alt+E',
              disabled: disabled,
            ),
          ]);
        },
      ),
    );
    void shortcut() => web.document.body!.dispatchEvent(
      web.KeyboardEvent(
        'keydown',
        web.KeyboardEventInit(
          key: 'e',
          code: 'KeyE',
          altKey: true,
          bubbles: true,
          cancelable: true,
        ),
      ),
    );
    expect(el('own').getAttribute('aria-disabled'), 'true');
    expect((await act('It', 'press', ['Copy'])).status, AgentStatus.refused);
    shortcut();
    expect(c.open, isFalse);
    expect(ran, isEmpty);
    update(() => disabled = false);
    await pumpEventQueue();
    expect(el('own').hasAttribute('aria-disabled'), isFalse);
    shortcut();
    expect(c.open, isTrue);
    c.setOpen(false);
    await pumpEventQueue();
    expect((await act('It', 'press', ['Copy'])).ok, isTrue);
    expect(ran, ['copy']);
  });

  testClient('the app sets a list in a disabled fieldset', (tester) async {
    late SelectApi select;
    late ComboboxApi combobox;
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    await show(
      tester,
      fieldset(id: 'set', [
        SdkPrimitive(
          definition: selectPrimitive,
          options: const SdkSelectOptions.declarative(id: 's', items: items),
          observationLabel: 'Select',
          builder: (it) {
            select = it.api;
            return div([
              button(const [.text('Select')]),
            ]);
          },
        ),
        SdkPrimitive(
          definition: comboboxPrimitive,
          options: const SdkComboboxOptions.declarative(id: 'c', items: items),
          observationLabel: 'Combobox',
          builder: (it) {
            combobox = it.api;
            return div([
              button(const [.text('Combobox')]),
            ]);
          },
        ),
      ]),
    );
    withChangeSource(ChangeSource.mouse, () {
      select.setValue(['a']);
      combobox.setValue(['a']);
    });
    disable(true);
    await pumpEventQueue();
    expect(select.disabled && combobox.disabled, isTrue);
    expect(history.undoSource(ChangeSource.mouse), isEmpty);
    expect(select.controller.selectedValues, isEmpty);
    expect(combobox.controller.selected, isEmpty);
    expect(select.setValue(['b']), isTrue);
    expect(combobox.setValue(['b']), isTrue);
  });

  testClient("the app's own handler sets them when an agent's step runs it", (
    tester,
  ) async {
    late SelectApi select;
    late ComboboxApi combobox;
    late ColorPickerApi color;
    late DatePickerApi picker;
    late DateInputApi date;
    late ImageCropperApi cropper;
    final crop = ImageCropperController(width: 40, height: 40);
    final done = <String, bool>{};
    void useDefaults() {
      done['select'] = select.setValue(['a']);
      done['combobox'] = combobox.setValue(['a']);
      done['color'] = color.setValue('#ff0000');
      done['picker'] = picker.setOpen(true);
      done['date'] = date.setValue('2026-03-04');
      final it = crop.crop!;
      done['crop'] = cropper.setCrop((
        x: 0,
        y: 0,
        width: 5,
        height: 5,
        rotation: it.rotation,
        flipX: it.flipX,
        flipY: it.flipY,
      ));
      done['crop reset'] = cropper.reset();
    }

    Component it<O, S, A, P>(
      PrimitiveDefinition<O, S, A, P> definition,
      O options,
      String label,
      void Function(A api) read,
    ) => SdkPrimitive(
      definition: definition,
      options: options,
      observationLabel: label,
      builder: (it) {
        read(it.api);
        return div([
          button([.text(label)]),
        ]);
      },
    );
    List<Component> children() => [
      it(
        selectPrimitive,
        const SdkSelectOptions.declarative(id: 's', items: items),
        'Select',
        (api) => select = api,
      ),
      it(
        comboboxPrimitive,
        const SdkComboboxOptions.declarative(id: 'c', items: items),
        'Combobox',
        (api) => combobox = api,
      ),
      it(
        colorPickerPrimitive,
        const SdkColorPickerOptions.declarative(id: 'p'),
        'Color',
        (api) => color = api,
      ),
      it(
        datePickerPrimitive,
        const SdkDatePickerOptions.declarative(id: 'due'),
        'Picker',
        (api) => picker = api,
      ),
      it(
        dateInputPrimitive,
        const SdkDateInputOptions.declarative(id: 'd'),
        'Date',
        (api) => date = api,
      ),
      it(
        imageCropperPrimitive,
        SdkImageCropperOptions(id: 'i', controller: crop),
        'Cropper',
        (api) => cropper = api,
      ),
    ];
    await show(
      tester,
      div([
        SdkPrimitive(
          definition: checkboxPrimitive,
          options: SdkCheckboxOptions.declarative(
            onCheckedChange: (_) => useDefaults(),
          ),
          observationLabel: 'Use defaults',
          builder: (it) => div(const []),
        ),
        fieldset(id: 'set', children()),
      ]),
    );
    disable(true);
    await pumpEventQueue();
    expect(select.disabled && picker.disabled && cropper.disabled, isTrue);
    expect(actions('Select'), isEmpty);
    final result = await act('Use defaults', 'setChecked', [true]);
    expect(result.ok, isTrue, reason: result.message);
    expect(done, hasLength(7));
    expect(done.values, everyElement(isTrue), reason: '$done');
    expect(select.controller.selectedValues, ['a']);
    expect(combobox.controller.selected, ['a']);
  });

  for (final (name, definition) in [
    ('popover', popoverPrimitive),
    ('tooltip', tooltipPrimitive),
    ('hover card', hoverCardPrimitive),
    ('dialog', null),
  ]) {
    for (final (off, opens) in [
      ([true], false),
      ([false, true], true),
      ([true, false], true),
      ([true, true], false),
    ]) {
      testClient('a $name goes by its trigger parts, disabled: $off', (
        tester,
      ) async {
        Component page(bool Function(bool disabled) reads, Component panel) =>
            div([
              for (final disabled in off)
                SdkPrimitivePart(
                  slot: 'trigger',
                  // The mark of the disabled part is in its state only.
                  builder: (_) =>
                      div([.text(reads(disabled) ? 'Closed off' : 'Open')]),
                ),
              panel,
            ]);
        await show(
          tester,
          definition == null
              ? SdkPrimitive(
                  definition: dialogPrimitive,
                  options: const SdkDialogOptions.declarative(id: 'it'),
                  observationLabel: 'It',
                  builder: (it) => page(
                    (disabled) => it.parts.trigger
                        .resolve(DialogTriggerProps(disabled: disabled))
                        .disabled,
                    SdkDialogPart(children: const [.text('Inside')]),
                  ),
                )
              : SdkPrimitive(
                  definition: definition,
                  options: const SdkPopoverOptions.declarative(id: 'it'),
                  observationLabel: 'It',
                  builder: (it) => page(
                    (disabled) => it.parts.trigger
                        .resolve(PopoverTriggerProps('t', disabled: disabled))
                        .disabled,
                    SdkPopoverPart(
                      label: 'It',
                      children: const [.text('Inside')],
                    ),
                  ),
                ),
        );
        final result = await act('It', 'setOpen', [true]);
        expect(result.ok, opens, reason: result.message);
      });
    }
  }

  testClient('a toolbar that was replaced no longer counts', (tester) async {
    final toggles = ToggleGroupController(const [ToggleItem('b', 'Bold')]);
    final parts = [toggles.asToolbarGroup('Format')];
    late StateSetter update;
    var disabled = false;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkToolbar(
            id: 'tools',
            label: 'Tools',
            controller: ToolbarController(parts, disabled: disabled),
          );
        },
      ),
    );
    for (final next in [false, true, false]) {
      update(() => disabled = next);
      await pumpEventQueue();
      expect(ToolbarController.disables(toggles), next);
    }
  });

  testClient('a disabled toolbar locks the toggle group it joined', (
    tester,
  ) async {
    final toggles = ToggleGroupController(const [ToggleItem('b', 'Bold')]);
    await show(
      tester,
      SdkToolbar(
        id: 'tools',
        label: 'Tools',
        controller: ToolbarController(const [], disabled: true),
        child: SdkToggleGroup(id: 'it', label: 'It', controller: toggles),
      ),
    );
    expect(actions('It'), isEmpty);
    expect(toggles.press('b'), isTrue);
  });
}
