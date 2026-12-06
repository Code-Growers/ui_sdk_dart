import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream agent-*.test.ts files with a case or two
/// each: agent-look-open, agent-changed-nothing, agent-toggle-value,
/// agent-file-input, agent-late-take, agent-field-errors and
/// agent-command-run. An [ObservationRegistry] is the page, and what a
/// renderer reads from the DOM, like rendered options or error text, comes
/// through the placement hooks or `attach`.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
    String label,
  ) {
    final instance = definition.create(
      options,
      observer: registry,
      label: label,
    );
    addTearDown(() {
      if (instance.context.mounted) instance.dispose();
    });
    return instance;
  }

  group('agent-look-open', () {
    // A picker with a value, and an open state when [open] isn't null that
    // its setOpen never changes.
    PrimitiveInstance<void, String, ({void Function(String) set}), void>
    mountPicker(bool? open, List<bool> opens) {
      final picker =
          PrimitiveDefinition<
            void,
            String,
            ({void Function(String) set}),
            void
          >(
            name: 'picker',
            observedKey: 'value',
            initial: (_) => '',
            api: (context) => (set: (value) => context.setState(value)),
            agentState: open == null ? null : (_, _) => {'open': open},
            agentActions: (_, api) => {
              'setValue': (args) {
                if (args case [final String value]) api.set(value);
                return true;
              },
              'setOpen': (args) {
                opens.add(args.single == true);
                return true;
              },
            },
            parts: (_, _) {},
          );
      return mount(picker, null, 'Picker');
    }

    test("a component without an open state isn't opened to look", () async {
      final opens = <bool>[];
      final instance = mountPicker(null, opens);
      final outcome = await registry.act([
        AgentStep('Picker', 'setValue', ['two']),
      ]);
      expect(outcome.ok, isTrue, reason: outcome.message);
      expect(instance.context.state, 'two');
      expect(opens, isEmpty);
    });

    test(
      "a list that stays closed isn't waited on, and is asked once",
      () async {
        final opens = <bool>[];
        mountPicker(false, opens);
        final started = DateTime.now();
        await registry.act([
          AgentStep('Picker', 'setValue', ['two']),
        ]);
        expect(
          DateTime.now().difference(started),
          lessThan(const Duration(milliseconds: 800)),
        );
        expect(opens.where((open) => open), hasLength(1));
      },
    );

    // A select whose options a framework renders a moment after it opens.
    PrimitiveInstance<SdkSelectOptions, List<String>, SelectApi, SelectParts>
    mountSelect({bool modal = false}) {
      const regions = ['Europe', 'North America', 'Asia'];
      var rendered = false;
      final instance = mount(
        selectPrimitive,
        SdkSelectOptions.declarative(
          id: 'region',
          items: [for (final region in regions) SelectOption(region, region)],
          defaultValue: const ['Europe'],
          onOpenChange: (change) {
            rendered = false;
            if (change.value) scheduleMicrotask(() => rendered = true);
          },
        ),
        'Region',
      );
      instance.renderedItemMarks = () => [
        if (rendered)
          for (final region in regions) AgentItem(region, region),
      ];
      return instance;
    }

    // Focus and `inert` are the renderer's: core moves no focus and marks
    // nothing inert, so the port checks the look and the value it took.
    for (final modal in [false, true]) {
      test(
        "looking at a closed list's items moves no focus${modal ? ', modal' : ''}",
        () async {
          final instance = mountSelect(modal: modal);
          final outcome = await registry.act([
            AgentStep('Region', 'setValue', ['North America']),
          ]);
          expect(outcome.message, isNull);
          expect(instance.api.controller.selectedValues, ['North America']);
          expect(instance.api.controller.isOpen, isFalse);
        },
      );
    }

    test("looking at a closed list's items leaves focus on the page", () async {
      final instance = mountSelect();
      final outcome = await registry.act([
        AgentStep('Region', 'setValue', ['North America']),
      ]);
      expect(outcome.message, isNull);
      expect(instance.api.controller.selectedValues, ['North America']);
    });
  });

  group('agent-changed-nothing', () {
    test('a clear of an empty field passes', () async {
      mount(inputPrimitive, const SdkInputOptions.declarative(), 'Note');
      final outcome = await registry.act([AgentStep('Note', 'clear')]);
      expect(outcome.ok, isTrue, reason: outcome.message);
    });

    test('a clear of files the app cancels fails', () async {
      final view = mount(
        fileInputPrimitive,
        SdkFileInputOptions<Object?>.declarative(
          id: 'resume',
          defaultValue: const [SdkFile(handle: 'a', name: 'a.pdf', size: 1)],
          onValueChange: (change) {
            if (currentChangeSource == ChangeSource.agent) change.cancel();
          },
        ),
        'Resume',
      );
      final outcome = await registry.act([AgentStep('Resume', 'clear')]);
      expect(
        outcome.message,
        matches(RegExp(r"clear on Resume \(c\d+\) didn't take\.")),
      );
      expect(view.api.controller.value, hasLength(1));
    });

    test(
      'an increment the app turns down and makes itself a moment later passes',
      () async {
        late final PrimitiveInstance<
          SdkNumberInputOptions,
          double?,
          NumberInputApi,
          NumberInputParts
        >
        price;
        price = mount(
          numberInputPrimitive,
          SdkNumberInputOptions.declarative(
            defaultValue: 5,
            onValueChange: (change) {
              if (currentChangeSource == ChangeSource.agent) {
                change.cancel();
                final value = change.value;
                // The app's own write, which a Dart zone would otherwise
                // still count as the agent's.
                Timer(
                  const Duration(milliseconds: 50),
                  () => withChangeSource(
                    ChangeSource.programmatic,
                    () => price.api.setValue(value),
                  ),
                );
              }
            },
          ),
          'Price',
        );
        final outcome = await registry.act([AgentStep('Price', 'increment')]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(price.api.value, 6);
      },
    );

    test(
      'an increment at the max fails and says what the field holds',
      () async {
        final price = mount(
          numberInputPrimitive,
          const SdkNumberInputOptions.declarative(defaultValue: 10, max: 10),
          'Price',
        );
        final stuck = await registry.act([AgentStep('Price', 'increment')]);
        expect(
          stuck.message,
          matches(
            RegExp(
              r'increment on Price \(c\d+\) changed nothing: it is still 10\.',
            ),
          ),
        );
        final moved = await registry.act([AgentStep('Price', 'decrement')]);
        expect(moved.ok, isTrue, reason: moved.message);
        expect(price.api.value, 9);
      },
    );

    test(
      'a set to the value a field already holds passes and says so',
      () async {
        mount(
          numberInputPrimitive,
          const SdkNumberInputOptions.declarative(defaultValue: 50),
          'Volume',
        );
        final outcome = await registry.act([
          AgentStep('Volume', 'setValue', [50]),
        ]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(
          outcome.steps.single.result,
          matches(
            RegExp(r'^Volume \(c\d+\) is already 50, so nothing changed\.$'),
          ),
        );
      },
    );

    test(
      'a zoom to the level a cropper already shows passes and says so',
      () async {
        mount(
          imageCropperPrimitive,
          const SdkImageCropperOptions.declarative(
            id: 'avatar',
            src: 'photo.png',
            width: 400,
            height: 300,
          ),
          'Avatar',
        );
        final zoomed = await registry.act([
          AgentStep('Avatar', 'setZoom', [1.5]),
        ]);
        expect(zoomed.ok, isTrue, reason: zoomed.message);
        final again = await registry.act([
          AgentStep('Avatar', 'setZoom', [1.5]),
        ]);
        expect(again.ok, isTrue, reason: again.message);
        expect(
          again.steps.single.result,
          matches(
            RegExp(
              r'^Avatar \(c\d+\) is already zoom 1\.5, so nothing changed\.$',
            ),
          ),
        );
      },
    );

    test(
      "an app's own action that answers false and changes nothing fails",
      () async {
        final counter =
            PrimitiveDefinition<void, int, void Function(int), void>(
              name: 'counter',
              observedKey: 'count',
              initial: (_) => 0,
              api: (context) =>
                  (count) => context.setState(count),
              agentActions: (_, api) => {
                'bump': (args) {
                  if (args.firstOrNull != 1) return false;
                  api(1);
                  return true;
                },
              },
              parts: (_, _) {},
            );
        mount(counter, null, 'Counter');
        final stuck = await registry.act([
          AgentStep('Counter', 'bump', [99]),
        ]);
        expect(
          stuck.message,
          matches(
            RegExp(
              r'^bump on Counter \(c\d+\) changed nothing: it is still 0\.',
            ),
          ),
        );
        final moved = await registry.act([
          AgentStep('Counter', 'bump', [1]),
        ]);
        expect(moved.ok, isTrue, reason: moved.message);
      },
    );

    PrimitiveInstance<AccordionOptions, List<String>, AccordionApi, Object?>
    mountAccordion(AccordionOptions options) {
      final instance = accordionPrimitive.create(options, observer: registry);
      instance.api.registerItem(const AccordionItemProps('refunds'));
      addTearDown(() {
        if (instance.context.mounted) instance.dispose();
      });
      return instance;
    }

    test(
      'an open the app cancels fails and says what the accordion holds',
      () async {
        final faq = mountAccordion(
          AccordionOptions.declarative(
            choices: () => const [AgentItem('refunds', 'Refunds')],
            onValueChange: (change) {
              if (currentChangeSource == ChangeSource.agent) change.cancel();
            },
          ),
        );
        final outcome = await registry.act([
          AgentStep('accordion', 'open', ['refunds']),
        ]);
        expect(
          outcome.message,
          matches(
            RegExp(r'open on .+ \(c\d+\) changed nothing: it is still \[\]\.'),
          ),
        );
        expect(faq.context.state, isEmpty);
      },
    );

    test('an open of a section that is open already passes', () async {
      mountAccordion(
        AccordionOptions.declarative(
          defaultValue: const ['refunds'],
          choices: () => const [AgentItem('refunds', 'Refunds')],
        ),
      );
      final outcome = await registry.act([
        AgentStep('accordion', 'open', ['refunds']),
      ]);
      expect(outcome.ok, isTrue, reason: outcome.message);
    });
  });

  group('agent-toggle-value', () {
    test('a switch or checkbox lists no value when it submits the default', () {
      mount(
        switchPrimitive,
        const SdkSwitchOptions.declarative(defaultChecked: true),
        'Banner',
      );
      mount(checkboxPrimitive, const SdkCheckboxOptions.declarative(), 'Terms');
      final [banner, terms] = registry.snapshot();
      expect(banner.label, 'Banner');
      expect(banner.state, {'checked': true});
      expect(terms.label, 'Terms');
      expect(terms.state, {'checked': false});
    });

    test('a checkbox the page gives a value keeps it', () {
      mount(
        checkboxPrimitive,
        const SdkCheckboxOptions.declarative(value: 'beta'),
        'Beta',
      );
      expect(registry.snapshot().single.state, {
        'checked': false,
        'value': 'beta',
      });
    });
  });

  group('agent-file-input', () {
    const a = SdkFile<Object?>(handle: 'a', name: 'a.pdf', size: 1);
    const b = SdkFile<Object?>(handle: 'b', name: 'b.pdf', size: 1);
    PrimitiveInstance<
      SdkFileInputOptions<Object?>,
      List<String>,
      FileInputApi,
      FileInputParts
    >
    attachments() => mount(
      fileInputPrimitive,
      const SdkFileInputOptions<Object?>.declarative(
        id: 'attachments',
        multiple: true,
        defaultValue: [a, b],
      ),
      'Attachments',
    );

    // A file's item value in Dart is its relative path, which is its name
    // unless it came from a folder.
    test("an agent removes one file by its name or its item's value", () async {
      final view = attachments();
      final [entry] = registry.snapshot();
      final first = await registry.act([
        AgentStep(entry.ref, 'removeFile', ['a.pdf']),
      ]);
      expect(first.ok, isTrue, reason: first.message);
      expect(view.api.controller.value, [b]);
      await registry.act([
        AgentStep(entry.ref, 'removeFile', [b.relativePath]),
      ]);
      expect(view.api.controller.value, isEmpty);
    });

    test('naming no file fails the step and lists the files', () async {
      final view = attachments();
      final [entry] = registry.snapshot();
      final result = await registry.act([
        AgentStep(entry.ref, 'removeFile', ['c.pdf']),
      ]);
      expect(result.ok, isFalse);
      expect(result.message, contains('a.pdf, b.pdf'));
      expect(view.api.controller.value, [a, b]);
    });
  });

  group('agent-late-take', () {
    test(
      'a step after a change its parent takes late waits for the page to render it',
      () async {
        // A renderer's settle waits two frames, as upstream's does.
        registry = ObservationRegistry(
          settle: () => Future<void>.delayed(const Duration(milliseconds: 32)),
        );
        // Like a parent that opens a modal after a request, which then
        // renders a moment after its state, making the page behind it inert.
        var inert = false;
        final terms = mount(
          checkboxPrimitive,
          const SdkCheckboxOptions.declarative(),
          'Accept the terms',
        )..surroundingInert = () => inert;
        late final PrimitiveInstance<
          SdkCheckboxOptions,
          Object,
          CheckApi<CheckState>,
          CheckboxParts
        >
        panel;
        SdkCheckboxOptions options(CheckState checked) =>
            SdkCheckboxOptions.declarative(
              checked: checked,
              onCheckedChange: (change) =>
                  Timer(const Duration(milliseconds: 100), () {
                    panel.updateOptions(options(change.value));
                    Timer(const Duration(milliseconds: 30), () => inert = true);
                  }),
            );
        panel = mount(
          checkboxPrimitive,
          options(CheckState.unchecked),
          'Show the panel',
        );
        final outcome = await registry.act([
          AgentStep('Show the panel', 'setChecked', [true]),
          AgentStep('Accept the terms', 'setChecked', [true]),
        ]);
        expect(outcome.message, matches(RegExp('is behind what is open')));
        expect(terms.api.checked, CheckState.unchecked);
      },
    );
  });

  group('agent-field-errors', () {
    test("a field's errors reach the agent as their text", () {
      // A field as a renderer attaches it, with its error part's text.
      registry.attach(
        'field',
        label: 'Email',
        read: () => {'invalid': true},
        errors: () => ['This email is already taken.'],
      );
      final entry = registry.snapshot().firstWhere(
        (component) => component.component == 'field',
      );
      expect(entry.state['errors'], ['This email is already taken.']);
    });
  });

  group('agent-command-run', () {
    test(
      "a run names one command, so a list can't reach a marked one",
      () async {
        // A command with no items data, whose list the page renders.
        final ran = <String>[];
        final command = CommandController(const [], onAction: ran.add);
        final binding = ValueObservationBinding<String?>()
          ..renderedItemMarks = () => const [
            AgentItem('calendar', 'Calendar'),
            AgentItem('delete', 'Delete', confirm: 'Deletes the workspace.'),
          ];
        command.bindObservation(binding, registry, label: 'Search commands');
        addTearDown(() {
          binding.dispose();
          command.dispose();
        });
        final asked = <AgentStep>[];
        final [entry] = registry.snapshot();
        for (final argument in <Object?>[
          'delete',
          ['delete'],
          'calendar',
          {'value': 'delete'},
        ]) {
          final outcome = await registry.act(
            [
              AgentStep(entry.ref, 'run', [argument]),
            ],
            allow: (_, step) {
              asked.add(step);
              return true;
            },
          );
          expect(outcome.ok, isFalse, reason: '$argument');
        }
        expect(ran, isEmpty);
        expect(asked, isEmpty);
      },
    );
  });
}
