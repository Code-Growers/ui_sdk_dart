import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream agent-marks.test.ts cases about the marks on
/// a list's items and what the agent hears. An [ObservationRegistry] is the
/// page; the `data-agent-confirm` a renderer reads off a rendered option
/// comes through the placement's `renderedItemMarks`.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
    String label, {
    bool offLimits = false,
  }) {
    final instance = definition.create(
      options,
      observer: registry,
      label: label,
      offLimits: offLimits,
    );
    addTearDown(() {
      if (instance.context.mounted) instance.dispose();
    });
    return instance;
  }

  group('data-agent-confirm on items', () {
    // A listbox whose items the page renders, the last one marked.
    Future<
      PrimitiveInstance<
        SdkListboxOptions,
        List<String>,
        ListboxApi,
        ListboxParts
      >
    >
    mountList(SdkListboxOptions options, List<String> values) async {
      final instance = mount(listboxPrimitive, options, 'Roles');
      for (final value in values) {
        instance.mountPart('item').update(const {}, {
          'value': value,
          'label': value,
        }, const {});
      }
      instance.renderedItemMarks = () => [
        for (final value in values)
          AgentItem(
            value,
            value,
            confirm: value == values.last ? 'Grants $value' : null,
          ),
      ];
      await Future<void>.delayed(Duration.zero);
      return instance;
    }

    test(
      'a listbox step that picks a marked option among others, or every option, needs a person',
      () async {
        final instance = await mountList(
          const SdkListboxOptions.declarative(multiple: true),
          ['viewer', 'admin'],
        );
        for (final step in [
          AgentStep('Roles', 'setValue', [
            ['viewer', 'admin'],
          ]),
          AgentStep('Roles', 'selectAll'),
        ]) {
          final outcome = await registry.act([step]);
          expect(
            outcome.message,
            'Needs a person: "Grants admin". Ask them to make this change '
            'themselves.',
          );
        }
        final unknown = await registry.act([
          AgentStep('Roles', 'setValue', [
            ['owner'],
          ]),
        ]);
        expect(unknown.message, matches(RegExp(r'^No item "owner" in Roles')));
        expect(instance.api.controller.value, isEmpty);
      },
    );

    test(
      'a listbox step that takes a marked option out, by setValue or clear, needs a person',
      () async {
        final instance = await mountList(
          const SdkListboxOptions.declarative(
            multiple: true,
            defaultValue: ['viewer', 'admin'],
          ),
          ['viewer', 'admin'],
        );
        for (final step in [
          AgentStep('Roles', 'setValue', [
            ['viewer'],
          ]),
          AgentStep('Roles', 'clear'),
        ]) {
          final outcome = await registry.act([step]);
          expect(
            outcome.message,
            'Needs a person: "Grants admin". Ask them to make this change '
            'themselves.',
          );
        }
        expect(instance.api.controller.value, ['viewer', 'admin']);
      },
    );

    test(
      'replacing one marked option with another shows both warnings to allow',
      () async {
        final seen = <String?>[];
        final instance = await mountList(
          const SdkListboxOptions.declarative(defaultValue: ['viewer']),
          ['viewer', 'admin'],
        );
        instance.renderedItemMarks = () => [
          for (final value in ['viewer', 'admin'])
            AgentItem(value, value, confirm: 'Grants $value'),
        ];
        final outcome = await registry.act(
          [
            AgentStep('Roles', 'setValue', ['admin']),
          ],
          allow: (control, _) {
            seen.add(control.confirm);
            return control.confirm == 'Grants viewer';
          },
        );
        expect(seen, ['Grants viewer; Grants admin']);
        expect(
          outcome.message,
          'The person said no to "Grants viewer; Grants admin".',
        );
        expect(instance.api.controller.value, ['viewer']);
      },
    );

    test(
      "a tree's setChecked with a marked row needs a person, and refuses a disabled one",
      () async {
        final instance = mount(
          treePrimitive,
          SdkTreeOptions.declarative(
            id: 'permissions',
            checkable: true,
            items: [
              TreeItem('read', 'read'),
              TreeItem('locked', 'locked', disabled: true),
              TreeItem('delete', 'delete'),
            ],
          ),
          'Permissions',
        );
        // The rows the page renders, with the disabled state it shows.
        instance.renderedItemMarks = () => [
          for (final value in ['read', 'locked', 'delete'])
            AgentItem(
              value,
              value,
              disabled: instance.api.controller.isDisabled(value),
              confirm: value == 'delete' ? 'Grants delete' : null,
            ),
        ];
        final marked = await registry.act([
          AgentStep('Permissions', 'setChecked', [
            ['read', 'delete'],
          ]),
        ]);
        expect(marked.message, startsWith('Needs a person: "Grants delete"'));
        final disabled = await registry.act([
          AgentStep('Permissions', 'setChecked', [
            ['locked'],
          ]),
        ]);
        expect(
          disabled.message,
          matches(
            RegExp(r'^"locked" in Permissions \(c\d+\) is disabled now\.$'),
          ),
        );
        expect(instance.api.controller.checked, isEmpty);
      },
    );

    test(
      'a marked option that renders only while its select is open needs a person',
      () async {
        // A select with no items data, attached the way a renderer attaches
        // its trigger, whose options render only while it's open.
        var open = false;
        String? value;
        registry.attach(
          'select',
          label: 'Plan',
          read: () => {'value': value, 'open': open},
          actions: () => {
            'setValue': (args) {
              if (args case [final String next]) value = next;
              return true;
            },
            'setOpen': (args) {
              open = args.single == true;
              return true;
            },
          },
          renderedItems: () => [
            if (open) ...[
              const AgentItem('Free', 'Free'),
              const AgentItem('Pro', 'Pro', confirm: r'Charges $20 a month'),
            ],
          ],
        );
        final outcome = await registry.act([
          AgentStep('Plan', 'setValue', ['Pro']),
        ]);
        expect(
          outcome.message,
          matches(RegExp(r'^Needs a person: "Charges \$20 a month"')),
        );
        expect(value, isNull);
      },
    );

    // The options a framework renders while the list is open, Pro marked.
    List<AgentItem> optionsWhileOpen(bool open) => [
      if (open) ...[
        const AgentItem('Free', 'Free'),
        const AgentItem('Pro', 'Pro', confirm: r'Charges $20 a month'),
      ],
    ];

    Future<AgentResult> choose(String value) => registry.act([
      AgentStep('Plan', 'setValue', [value]),
    ]);

    test(
      "a select with items data still reads the mark on an option that renders while it's open",
      () async {
        final instance = mount(
          selectPrimitive,
          const SdkSelectOptions.declarative(
            id: 'plan',
            items: [SelectOption('Free', 'Free'), SelectOption('Pro', 'Pro')],
          ),
          'Plan',
        );
        instance.renderedItemMarks = () =>
            optionsWhileOpen(instance.api.controller.isOpen);
        final marked = await choose('Pro');
        expect(
          marked.message,
          matches(RegExp(r'^Needs a person: "Charges \$20 a month"')),
        );
        expect(instance.api.controller.selectedValues, isEmpty);
        final free = await choose('Free');
        expect(free.ok, isTrue, reason: free.message);
        expect(instance.api.controller.selectedValues, ['Free']);
        expect(instance.api.controller.isOpen, isFalse);
      },
    );

    test(
      "a combobox's empty-query suggestion still reads the mark on its option, with no items of its own",
      () async {
        final instance = mount(
          comboboxPrimitive,
          const SdkComboboxOptions.declarative(
            id: 'plan',
            items: [],
            emptyItems: [
              SelectOption('Free', 'Free'),
              SelectOption('Pro', 'Pro'),
            ],
          ),
          'Plan',
        );
        instance.renderedItemMarks = () =>
            optionsWhileOpen(instance.api.controller.isOpen);
        final marked = await choose('Pro');
        expect(
          marked.message,
          matches(RegExp(r'^Needs a person: "Charges \$20 a month"')),
        );
        expect(instance.api.controller.selected, isEmpty);
        final free = await choose('Free');
        expect(free.ok, isTrue, reason: free.message);
        expect(instance.api.controller.selected, ['Free']);
        expect(instance.api.controller.isOpen, isFalse);
      },
    );

    // A combobox whose list shows Basic for a query and the suggestions for
    // none, Pro marked, each a moment later when [late].
    PrimitiveInstance<
      SdkComboboxOptions,
      List<String>,
      ComboboxApi,
      ComboboxParts
    >
    plans({bool late = false}) {
      var shown = <AgentItem>[];
      final timers = <Timer>[];
      addTearDown(() {
        for (final timer in timers) {
          timer.cancel();
        }
      });
      late final PrimitiveInstance<
        SdkComboboxOptions,
        List<String>,
        ComboboxApi,
        ComboboxParts
      >
      instance;
      instance = mount(
        comboboxPrimitive,
        SdkComboboxOptions.declarative(
          id: 'plan',
          items: const [SelectOption('Basic', 'Basic')],
          emptyItems: const [
            SelectOption('Free', 'Free'),
            SelectOption('Pro', 'Pro'),
          ],
          onOpenChange: (change) {
            shown = [];
            final query = instance.api.controller.query;
            final values = !change.value
                ? const <String>[]
                : query.isNotEmpty
                ? const ['Basic']
                : const ['Free', 'Pro'];
            for (final (index, value) in values.indexed) {
              void add() => shown = [
                ...shown,
                AgentItem(
                  value,
                  value,
                  confirm: value == 'Pro' ? r'Charges $20 a month' : null,
                ),
              ];
              if (late && index > 0) {
                timers.add(Timer(const Duration(milliseconds: 30), add));
              } else {
                add();
              }
            }
          },
        ),
        'Plan',
      );
      instance.renderedItemMarks = () => shown;
      return instance;
    }

    test(
      "one a query hides isn't chosen, since its marks can't be read",
      () async {
        final instance = plans();
        final outcome = await registry.act([
          AgentStep('Plan', 'setQuery', ['ba']),
          AgentStep('Plan', 'setValue', ['Pro']),
        ]);
        expect(
          outcome.message,
          matches(
            RegExp(
              r'^"Pro" isn'
              "'"
              r't shown in Plan \(\w+\) now\.',
            ),
          ),
        );
        expect(instance.api.controller.selected, isEmpty);
      },
    );

    test(
      'a marked one that mounts after the list opens still needs a person',
      () async {
        final instance = plans(late: true);
        final outcome = await registry.act([
          AgentStep('Plan', 'setValue', ['Pro']),
        ]);
        expect(
          outcome.message,
          matches(RegExp(r'^Needs a person: "Charges \$20 a month"')),
        );
        expect(instance.api.controller.selected, isEmpty);
      },
    );
  });

  group('data-agent-hidden', () {
    test("the agent doesn't hear its changes, and the app's observe does", () {
      final heard = <ObservedChange>[];
      final logged = <ObservedChange>[];
      addTearDown(registry.subscribe(heard.add));
      addTearDown(registry.observe(logged.add));
      // An input inside a data-agent-hidden region is off limits.
      final instance = mount(
        inputPrimitive,
        const SdkInputOptions.declarative(),
        'Recovery email',
        offLimits: true,
      );
      instance.api.setValue('me@example.com');
      expect(heard, isEmpty);
      expect(
        [for (final change in logged) (change.label, change.value)],
        [('Recovery email', 'me@example.com')],
      );
    });
  });
}
