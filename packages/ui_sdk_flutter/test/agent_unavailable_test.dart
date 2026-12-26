import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

/// What a person can't use now takes nothing from an agent either. The app's
/// own code still changes it.
void main() {
  const items = [SelectOption('a', 'A'), SelectOption('b', 'B')];
  final tree = [
    TreeItem('src', 'src', children: [TreeItem('lib', 'lib')]),
  ];
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  Future<void> show(WidgetTester tester, Widget child) async {
    // The app keeps its first page, so each one starts over.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => SdkObservationScope(
            registry: registry,
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  // The app's own answer changes the field set around it, which stays mounted.
  Future<void Function(bool)> showInSet(
    WidgetTester tester,
    Widget Function() child,
  ) async {
    late StateSetter update;
    var disabled = false;
    final it = child();
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkFieldSet(legend: 'Set', disabled: disabled, children: [it]);
        },
      ),
    );
    return (next) => update(() => disabled = next);
  }

  Iterable<String> actions(String label) => registry
      .snapshot()
      .where((control) => control.label == label)
      .expand((control) => control.actions);

  Widget headless<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
  ) => SdkPrimitive(
    definition: definition,
    options: options,
    observationLabel: 'It',
    builder: (_) => const Text('It'),
  );

  final image = MemoryImage(kTransparentImage);
  final controls = <String, Widget Function()>{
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
    'headless calendar': () =>
        headless(calendarPrimitive, const SdkCalendarOptions.declarative()),
    'headless tree': () => headless(
      treePrimitive,
      SdkTreeOptions.declarative(id: 'it', items: tree),
    ),
    'headless menu': () => headless(
      menuPrimitive,
      const SdkMenuOptions.declarative(
        id: 'it',
        items: [MenuEntry('copy', 'Copy')],
      ),
    ),
    'headless menubar': () => headless(
      menubarPrimitive,
      SdkMenubarOptions.declarative(
        id: 'it',
        entries: [
          MenubarEntry(
            'file',
            'File',
            SdkMenuController(const [MenuEntry('new', 'New')]),
          ),
        ],
      ),
    ),
    'headless pagination': () => headless(
      paginationPrimitive,
      SdkPaginationOptions(controller: PaginationController(pageCount: 5)),
    ),
    'command': () => SdkCommand(
      label: 'It',
      controller: CommandController([CommandItem('run', 'Run')]),
    ),
    'combobox': () =>
        SdkCombobox(label: 'It', controller: ComboboxController(items)),
    'autocomplete': () =>
        SdkAutocomplete(label: 'It', controller: AutocompleteController(items)),
    'select': () => SdkSelect(
      label: 'It',
      controller: SelectController(items),
      triggerBuilder: (_, _, _) => const Text('Choose'),
      optionBuilder: (option, _, _) => Text(option.label),
    ),
    'date input': () =>
        SdkDateInput(label: 'It', controller: DateInputController()),
    'date picker': () =>
        SdkDatePicker(label: 'It', controller: DatePickerController()),
    'calendar': () => SdkCalendar(
      label: 'It',
      controller: CalendarController(initialMonth: DateTime(2026, 3)),
    ),
    'color picker': () =>
        SdkColorPicker(label: 'It', controller: ColorPickerController()),
    'image cropper': () => SdkImageCropper(
      label: 'It',
      image: image,
      controller: ImageCropperController(width: 40, height: 40),
    ),
    'pagination': () => SdkPagination(
      label: 'It',
      controller: PaginationController(pageCount: 5),
    ),
    'carousel': () => SizedBox(
      height: 400,
      child: SdkCarousel(
        label: 'It',
        controller: CarouselController(slideCount: 3),
        slideBuilder: (index) => Text('$index'),
      ),
    ),
    'token input': () =>
        SdkTokenInput(label: 'It', controller: TokenInputController()),
    'menu': () => SdkMenu(
      label: 'It',
      controller: SdkMenuController(const [MenuEntry('copy', 'Copy')]),
    ),
  };
  for (final MapEntry(key: name, value: build) in controls.entries) {
    testWidgets('a disabled field set locks a $name', (tester) async {
      final disable = await showInSet(tester, build);
      expect(actions('It'), isNotEmpty);
      disable(true);
      await tester.pump();
      expect(actions('It'), isEmpty);
      final result = await registry.act([
        AgentStep('It', 'setOpen', [true]),
      ]);
      expect(result.message, contains('disabled'));
      disable(false);
      await tester.pump();
      expect(actions('It'), isNotEmpty);
    });
  }

  testWidgets('a disabled field set locks a resizable', (tester) async {
    final panels = ResizableController([
      ResizablePanel('a'),
      ResizablePanel('b'),
    ]);
    final disable = await showInSet(
      tester,
      () => SizedBox(
        height: 100,
        child: SdkResizable(
          controller: panels,
          panelBuilder: (panel) => Text(panel.id),
        ),
      ),
    );
    Iterable<String> all() =>
        registry.snapshot().expand((control) => control.actions);
    expect(all(), isNotEmpty);
    disable(true);
    await tester.pump();
    expect(all(), isEmpty);
  });

  testWidgets('a disabled field set stops a command, and the app runs it', (
    tester,
  ) async {
    final ran = <String>[];
    final command = CommandController([
      CommandItem('run', 'Run'),
    ], onAction: ran.add);
    final disable = await showInSet(
      tester,
      () => SdkCommand(label: 'It', controller: command),
    );
    disable(true);
    await tester.pump();
    for (final action in ['run', 'press', 'setValue']) {
      await registry.act([
        AgentStep('It', action, ['run']),
      ]);
    }
    expect(ran, isEmpty);
    unawaited(command.run('run'));
    await tester.pump();
    expect(ran, ['run']);
  });

  testWidgets('suggestions wait for a disabled or read-only editor', (
    tester,
  ) async {
    for (final surrounded in [true, false]) {
      final editor = TokenInputController(), chosen = <String>[];
      final menu = TriggerMenuController(editor, const [
        TriggerDefinition('@', items: items),
      ], onSelect: (selection) => chosen.add(selection.item.value));
      late StateSetter update;
      var locked = false;
      await show(
        tester,
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkFieldSet(
              legend: 'Set',
              disabled: surrounded && locked,
              children: [
                SdkTriggerMenu(
                  label: 'It',
                  controller: menu,
                  editorBuilder: (_) => SdkTokenInput(
                    label: 'Editor',
                    controller: editor,
                    readOnly: !surrounded && locked,
                  ),
                ),
              ],
            );
          },
        ),
      );
      editor.insert([const TokenText('@')]);
      await tester.pump();
      expect(menu.open, isTrue);
      update(() => locked = true);
      await tester.pump();
      final step = AgentStep('It', 'choose', ['A']);
      expect((await registry.act([step])).ok, isFalse);
      expect(menu.choose('a'), isFalse);
      expect(chosen, isEmpty);
      update(() => locked = false);
      await tester.pump();
      expect((await registry.act([step])).ok, isTrue);
      expect(chosen, ['a']);
    }
  });

  testWidgets('a hosted menu goes by its triggers', (tester) async {
    for (final external in [false, true]) {
      final ran = <String>[];
      late StateSetter update;
      var disabled = true;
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
                items: const [MenuEntry('copy', 'Copy')],
                onAction: ran.add,
              ),
              observationLabel: 'It',
              builder: (instance) {
                api = instance.api;
                return Column(
                  children: [
                    SdkMenuPart(disabled: disabled || external),
                    if (external)
                      SdkMenuTriggerPart(
                        disabled: disabled,
                        child: const Text('More'),
                      ),
                  ],
                );
              },
            );
          },
        ),
      );
      final open = AgentStep('It', 'setOpen', [true]);
      final select = AgentStep('It', 'select', ['copy']);
      for (final step in [open, select]) {
        final result = await registry.act([step]);
        expect(result.status, AgentStatus.refused);
        expect(result.message, contains('its trigger is disabled'));
      }
      expect(ran, isEmpty);
      expect(api.setOpen(true), isTrue, reason: 'the app opens it');
      await tester.pumpAndSettle();
      expect(api.setOpen(false), isTrue);
      await tester.pumpAndSettle();
      update(() => disabled = false);
      await tester.pump();
      expect((await registry.act([select])).ok, isTrue);
      expect(ran, ['copy']);
    }
  });

  testWidgets('a dialog and a popover go by their detached trigger', (
    tester,
  ) async {
    final dialog = DialogController<void, void>();
    final popover = PopoverController<void, void>();
    late StateSetter update;
    var disabled = true;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return Column(
            children: [
              SdkDialog<void, void>(
                title: 'Details',
                controller: dialog,
                content: (_) => const Text('Inside'),
              ),
              SdkDialogTrigger(
                controller: dialog,
                label: 'Open details',
                disabled: disabled,
              ),
              SdkPopover<void, void>(
                controller: popover,
                trigger: 'More',
                label: 'More',
                disabled: disabled,
                content: (_) => const Text('Inside'),
              ),
            ],
          );
        },
      ),
    );
    for (final (label, isOpen) in [
      ('Details', () => dialog.isOpen),
      ('More', () => popover.isOpen),
    ]) {
      final open = AgentStep(label, 'setOpen', [true]);
      update(() => disabled = true);
      await tester.pumpAndSettle();
      expect((await registry.act([open])).ok, isFalse);
      expect(isOpen(), isFalse);
      update(() => disabled = false);
      await tester.pumpAndSettle();
      expect((await registry.act([open])).ok, isTrue);
      expect(isOpen(), isTrue);
      await tester.pumpAndSettle();
      await registry.act([
        AgentStep(label, 'setOpen', [false]),
      ]);
      await tester.pumpAndSettle();
      expect(isOpen(), isFalse);
    }
  });

  testWidgets('a hosted popup goes by its own trigger parts', (tester) async {
    for (final definition in [
      popoverPrimitive,
      tooltipPrimitive,
      hoverCardPrimitive,
    ]) {
      late PopoverApi api;
      late StateSetter update;
      var disabled = true;
      await show(
        tester,
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SdkPrimitive(
              definition: definition,
              options: const SdkPopoverOptions.declarative(
                id: 'it',
                delay: Duration.zero,
              ),
              observationLabel: 'It',
              builder: (instance) {
                api = instance.api;
                return Column(
                  children: [
                    SdkPrimitivePart(
                      slot: 'trigger',
                      properties: {'id': 't', 'disabled': disabled},
                      builder: (_) => const Text('Open'),
                    ),
                    const SdkPopoverPart(label: 'It', child: Text('Inside')),
                  ],
                );
              },
            );
          },
        ),
      );
      final name = definition.name;
      final open = AgentStep('It', 'setOpen', [true]);
      final refused = await registry.act([open]);
      expect(refused.ok, isFalse, reason: name);
      expect(refused.message, contains('its trigger is disabled'));
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsNothing, reason: name);
      unawaited(api.open());
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsOneWidget, reason: 'the app opens it');
      api.close();
      await tester.pumpAndSettle();
      update(() => disabled = false);
      await tester.pumpAndSettle();
      expect((await registry.act([open])).ok, isTrue, reason: name);
      await tester.pumpAndSettle();
      expect(find.text('Inside'), findsOneWidget, reason: name);
    }
  });

  testWidgets('one enabled trigger part of a dialog is enough', (tester) async {
    late StateSetter update;
    var off = [false, true];
    var set = false;
    late DialogApi api;
    await show(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return SdkPrimitive(
            definition: dialogPrimitive,
            options: const SdkDialogOptions.declarative(id: 'it'),
            observationLabel: 'It',
            builder: (instance) {
              api = instance.api;
              Widget trigger(bool disabled) => SdkPrimitivePart(
                slot: 'trigger',
                builder: (_) {
                  final view = instance.parts.trigger.resolve(
                    DialogTriggerProps(disabled: disabled),
                  );
                  return Text(view.disabled ? 'Off' : 'Open');
                },
              );
              return Column(
                children: [
                  SdkFieldSet(
                    legend: 'Set',
                    disabled: set,
                    children: [trigger(off.first)],
                  ),
                  trigger(off.last),
                ],
              );
            },
          );
        },
      ),
    );
    Future<bool> opens() async {
      await tester.pump();
      final result = await registry.act([
        AgentStep('It', 'setOpen', [true]),
      ]);
      api.close();
      await tester.pumpAndSettle();
      return result.ok;
    }

    expect(await opens(), isTrue);
    update(() => off = [true, false]);
    expect(await opens(), isTrue);
    update(() => off = [true, true]);
    expect(await opens(), isFalse);
    update(() {
      off = [false, true];
      set = true;
    });
    expect(await opens(), isFalse, reason: 'its field set disables the first');
  });

  testWidgets('a toolbar that was replaced no longer counts', (tester) async {
    final toggles = ToggleGroupController(const [ToggleItem('b', 'Bold')]);
    final parts = [toggles.asToolbarGroup('Format')];
    for (final disabled in [false, true, false]) {
      await show(
        tester,
        SdkToolbar(
          label: 'Tools',
          controller: ToolbarController(parts, disabled: disabled),
        ),
      );
      expect(ToolbarController.disables(toggles), disabled);
    }
  });

  testWidgets('the app sets a list in a disabled field set', (tester) async {
    late SelectApi select;
    late ComboboxApi combobox;
    final history = SdkHistory(registry);
    addTearDown(history.dispose);
    final disable = await showInSet(
      tester,
      () => Column(
        children: [
          SdkPrimitive(
            definition: selectPrimitive,
            options: const SdkSelectOptions.declarative(id: 's', items: items),
            observationLabel: 'Select',
            builder: (it) {
              select = it.api;
              return const Text('Select');
            },
          ),
          SdkPrimitive(
            definition: comboboxPrimitive,
            options: const SdkComboboxOptions.declarative(
              id: 'c',
              items: items,
            ),
            observationLabel: 'Combobox',
            builder: (it) {
              combobox = it.api;
              return const Text('Combobox');
            },
          ),
        ],
      ),
    );
    withChangeSource(ChangeSource.mouse, () {
      select.setValue(['a']);
      combobox.setValue(['a']);
    });
    disable(true);
    await tester.pump();
    expect(select.disabled && combobox.disabled, isTrue);
    expect(history.undoSource(ChangeSource.mouse), isEmpty);
    expect(select.controller.selectedValues, isEmpty);
    expect(combobox.controller.selected, isEmpty);
    expect(select.setValue(['b']), isTrue);
    expect(combobox.setValue(['b']), isTrue);
    await tester.pump();
  });

  testWidgets("the app's own handler sets them when an agent's step runs it", (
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

    Widget it<O, S, A, P>(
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
        return Text(label);
      },
    );
    List<Widget> children() => [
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
      Column(
        children: [
          SdkButton(
            observationLabel: 'Use defaults',
            action: useDefaults,
            builder: (_) => const Text('Use defaults'),
          ),
          SdkFieldSet(legend: 'Set', disabled: true, children: children()),
        ],
      ),
    );
    await tester.pump();
    expect(select.disabled && picker.disabled && cropper.disabled, isTrue);
    expect(actions('Select'), isEmpty);
    final result = await registry.act([
      AgentStep('Use defaults', 'press', const []),
    ]);
    expect(result.ok, isTrue, reason: result.message);
    expect(done, hasLength(7));
    expect(done.values, everyElement(isTrue), reason: '$done');
    expect(select.controller.selectedValues, ['a']);
    expect(combobox.controller.selected, ['a']);
    await tester.pump();
  });

  testWidgets('a disabled toolbar locks the toggle group it joined', (
    tester,
  ) async {
    final toggles = ToggleGroupController(const [ToggleItem('b', 'Bold')]);
    await show(
      tester,
      SdkToolbar(
        label: 'Tools',
        controller: ToolbarController(const [], disabled: true),
        child: SdkToggleGroup(label: 'It', controller: toggles),
      ),
    );
    expect(actions('It'), isEmpty);
    expect(toggles.press('b'), isTrue);
  });

  testWidgets('a picker or cropper that observes nothing hides its sliders', (
    tester,
  ) async {
    for (final observe in [false, true]) {
      await show(
        tester,
        Column(
          children: [
            SdkColorPicker(
              label: 'Color',
              controller: ColorPickerController(),
              observe: observe,
            ),
            SdkImageCropper(
              label: 'Photo',
              image: image,
              controller: ImageCropperController(width: 40, height: 40),
              observe: observe,
            ),
          ],
        ),
      );
      expect(
        registry.snapshot().any((control) => control.component == 'slider'),
        observe,
      );
    }
  });
}

final kTransparentImage = Uri.parse(
  'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
).data!.contentAsBytes();
