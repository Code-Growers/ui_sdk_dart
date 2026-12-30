import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream agent.test.ts cases about looking behind
/// closed tabs, sections, collapsibles and pages, with the real tabs,
/// accordion, collapsible and pagination primitives on an
/// [ObservationRegistry]. A panel's fields mount while it's open, the way the
/// renderers mount an open panel, and say their sections the way a renderer's
/// labelled panels do.
void main() {
  final cleanups = <void Function()>[];
  tearDown(() {
    for (final cleanup in cleanups.reversed) {
      cleanup();
    }
    cleanups.clear();
  });

  // A switch bound the way a renderer binds it. Returns how it unmounts.
  void Function() addSwitch(
    ObservationRegistry agent,
    Map<String, bool> saved,
    String id,
    String text, {
    List<String> sections = const [],
    String? row,
    Object? rowKey,
  }) {
    final controller = CheckboxController(
      initial: saved[id] == true ? CheckState.checked : CheckState.unchecked,
      onChange: (change) => saved[id] = change.value == CheckState.checked,
    );
    final binding = ValueObservationBinding<Object?>()
      ..surroundingSections = (() => sections);
    if (row != null) binding.surroundingRow = () => row;
    if (rowKey != null) binding.surroundingRowKey = () => rowKey;
    controller.bindObservation(
      binding,
      agent,
      component: 'checkbox',
      rendererLocked: () => false,
      label: text,
    );
    return binding.dispose;
  }

  AgentStep check(String ref, [bool checked = true]) =>
      AgentStep(ref, 'setChecked', [checked]);

  // A settings page as a renderer shows it: a panel mounts while its tab is
  // selected and a section's switches while it's open, with their state kept
  // above.
  Future<_Settings> mountSettings(
    ObservationRegistry agent, {
    String? disabledTab,
    bool multiple = false,
    bool held = false,
    int members = 0,
    bool removable = false,
  }) async {
    final settings = _Settings();
    final saved = settings.saved, moves = settings.moves;
    void Function() addChannels() {
      final open = <String, void Function()>{};
      const names = {'email': 'Email', 'slack': 'Slack'};
      final instance = accordionPrimitive.create(
        AccordionOptions.declarative(
          multiple: multiple,
          choices: () => [
            for (final MapEntry(key: value, value: label) in names.entries)
              AgentItem(value, label, confirm: settings.sectionConfirms[value]),
          ],
          onValueChange: (change) {
            final value = change.value;
            moves.add('channels ${value.isEmpty ? 'none' : value.join(' ')}');
            for (final section in names.keys) {
              if (value.contains(section) && !open.containsKey(section)) {
                final where = ['Notifications', names[section]!];
                final offs = [
                  addSwitch(
                    agent,
                    saved,
                    '$section-deploys',
                    'Deploy failures',
                    sections: where,
                  ),
                  if (section == 'email')
                    addSwitch(
                      agent,
                      saved,
                      'email-digest',
                      'Weekly digest',
                      sections: where,
                    ),
                ];
                open[section] = () {
                  for (final off in offs) {
                    off();
                  }
                };
              } else if (!value.contains(section)) {
                open.remove(section)?.call();
              }
            }
          },
        ),
        observer: agent,
      );
      for (final value in names.keys) {
        instance.api.registerItem(AccordionItemProps(value));
      }
      settings.channels = instance;
      return () {
        for (final off in open.values) {
          off();
        }
        open.clear();
        instance.dispose();
        settings.channels = null;
      };
    }

    final pages = <String, void Function() Function()>{
      'general': () => addSwitch(
        agent,
        saved,
        'public',
        'Public project',
        sections: ['General'],
      ),
      'members': () {
        final offs = [
          addSwitch(
            agent,
            saved,
            'invite',
            'Invite only',
            sections: ['Members'],
          ),
        ];
        for (var index = 1; index <= members; index++) {
          final row = Object();
          offs.add(
            addSwitch(
              agent,
              saved,
              'member-$index',
              'Select',
              sections: ['Members'],
              row: 'Member $index Admin${removable ? ' Remove' : ''}',
              rowKey: row,
            ),
          );
          if (removable) {
            final remove = ButtonObservationBinding()
              ..surroundingRow = (() => 'Member $index Admin')
              ..surroundingRowKey = (() => row)
              ..surroundingSections = (() => ['Members']);
            remove.bind(
              agent,
              label: 'Remove',
              available: () => true,
              press: () => true,
              read: () => const {},
            );
            offs.add(remove.dispose);
          }
        }
        return () {
          for (final off in offs) {
            off();
          }
        };
      },
      'notifications': addChannels,
    };
    void Function()? leave;
    void show(String value) {
      leave?.call();
      leave = pages[value]!();
    }

    void select(String value) {
      moves.add('settings $value');
      show(value);
    }

    late final PrimitiveInstance<SdkTabsOptions, String?, TabsApi, TabsParts>
    tabs;
    // Held, the tabs are controlled by a parent that takes each change 100ms later.
    void later(ValueChange<String?, TabChangeReason> change) {
      final value = change.value!;
      Timer(const Duration(milliseconds: 100), () {
        if (!tabs.context.mounted) return;
        tabs.updateOptions(
          SdkTabsOptions.declarative(value: value, onValueChange: later),
        );
        select(value);
      });
    }

    tabs = tabsPrimitive.create(
      held
          ? SdkTabsOptions.declarative(value: 'general', onValueChange: later)
          : SdkTabsOptions.declarative(
              defaultValue: 'general',
              onValueChange: (change) => select(change.value!),
            ),
      observer: agent,
      label: 'Settings',
    );
    settings.tabs = tabs;
    const labels = {
      'general': 'General',
      'members': 'Members',
      'notifications': 'Notifications',
    };
    for (final value in labels.keys) {
      final part = tabs.mountPart('tab');
      part.update(const {}, {
        'value': value,
        'disabled': value == disabledTab,
      }, const {});
      settings.tabParts[value] = part;
    }
    tabs.api.bindItemLabels((value) => labels[value]);
    cleanups.add(() {
      leave?.call();
      tabs.dispose();
    });
    await Future<void>.delayed(Duration.zero);
    show('general');
    return settings;
  }

  // An orders list as a renderer shows it: a page's rows mount while it's the
  // current page, and the fields under More options while that is open.
  _Orders mountOrders(ObservationRegistry agent) {
    final orders = _Orders();
    final saved = orders.saved;
    var leave = addSwitch(agent, saved, 'order-1', 'Order 1');
    orders.pages = paginationPrimitive.create(
      SdkPaginationOptions.declarative(
        pageCount: 3,
        onPageChange: (change) {
          leave();
          leave = addSwitch(
            agent,
            saved,
            'order-${change.value}',
            'Order ${change.value}',
          );
        },
      ),
      observer: agent,
      label: 'Pages',
    );
    void Function()? close;
    orders.more = collapsiblePrimitive.create(
      CollapsibleOptions(
        onChange: (change) {
          close?.call();
          close = change.value
              ? addSwitch(agent, saved, 'gift', 'Gift wrap')
              : null;
        },
      ),
      observer: agent,
      label: 'More options',
    );
    cleanups.add(() {
      leave();
      close?.call();
      orders.pages.dispose();
      orders.more.dispose();
    });
    return orders;
  }

  test(
    "a press by row text behind a closed tab opens it, and is refused with the button's ref",
    () async {
      final agent = ObservationRegistry();
      final settings = await mountSettings(agent, members: 1, removable: true);
      final refused = await agent.act([AgentStep('Member 1 Admin', 'press')]);
      expect(refused.status, AgentStatus.refused);
      expect(
        refused.message,
        matches(
          RegExp(
            r'^"Member 1 Admin" is text on the row of (c\d+) Remove '
            r'\(Member 1 Admin\).*, not its name\. '
            r'To press it, use its ref, \1\.',
          ),
        ),
      );
      expect(settings.tabs.api.value, 'members');
    },
  );

  test(
    'a name two closed sections share is refused, with the sections, and opening one first finds it',
    () async {
      final agent = ObservationRegistry();
      final saved = <String, bool>{};
      // Each open section mounts its own Deploy failures switch.
      final mounted = <String, void Function()>{};
      final instance = accordionPrimitive.create(
        AccordionOptions.declarative(
          choices: () => const [
            AgentItem('email', 'Email'),
            AgentItem('slack', 'Slack'),
          ],
          onValueChange: (change) {
            for (final section in mounted.keys.toList()) {
              if (!change.value.contains(section)) {
                mounted.remove(section)!();
              }
            }
            for (final section in change.value) {
              mounted[section] ??= addSwitch(
                agent,
                saved,
                section,
                'Deploy failures',
              );
            }
          },
        ),
        observer: agent,
      );
      instance.api.registerItem(const AccordionItemProps('email'));
      instance.api.registerItem(const AccordionItemProps('slack'));
      cleanups.add(() {
        for (final off in mounted.values) {
          off();
        }
        instance.dispose();
      });
      final step = check('Deploy failures');
      final refused = await agent.act([step]);
      expect(refused.status, AgentStatus.ambiguous);
      expect(
        refused.message,
        '"Deploy failures" is in 2 closed sections: Email, Slack. Put the one '
        'you mean first, like "Email > Deploy failures".',
      );
      expect(instance.context.state, isEmpty);
      final outcome = await agent.act([
        AgentStep('accordion', 'open', ['Slack']),
        step,
      ]);
      expect(outcome.status, AgentStatus.completed);
      expect(saved['slack'], isTrue);
    },
  );

  group('agent act behind a closed tab or section', () {
    test(
      'a step finds its component on another tab, selects the tab and says what came with it',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final changes = <ObservedChange>[];
        cleanups.add(agent.observe(changes.add));
        final outcome = await agent.act([check('Invite only')]);
        expect(outcome.status, AgentStatus.completed);
        // What the step changed, after the looks that went back.
        expect(
          changes
              .skip(changes.length - 2)
              .map((c) => '${c.component} ${c.label} ${c.key} ${c.value}'),
          ['tabs Settings value members', 'checkbox Invite only checked true'],
        );
        expect(settings.tabs.api.value, 'members');
        expect(settings.saved['invite'], isTrue);
        expect(
          outcome.appeared.map((component) => component.label),
          contains('Invite only'),
        );
        expect(outcome.gone.map((component) => component.label), [
          'Public project',
        ]);
      },
    );

    test(
      'a step finds its component in a closed section of another tab',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final outcome = await agent.act([
          check('Public project'),
          check('Weekly digest'),
        ]);
        expect(outcome.status, AgentStatus.completed);
        expect(settings.tabs.api.value, 'notifications');
        expect(settings.channels?.context.state, ['email']);
        expect(settings.saved, {'public': true, 'email-digest': true});
      },
    );

    test(
      'snapshot ends by naming the closed tabs and sections, which act reaches',
      () async {
        final agent = ObservationRegistry();
        await mountSettings(agent);
        final last = agent.snapshot().last;
        expect(last.ref, 'closed');
        expect(last.component, 'closed');
        expect(last.closed, ['Members', 'Notifications']);
        expect(last.actions, isEmpty);
        await agent.act([AgentStep('Notifications', 'press')]);
        expect(agent.snapshot().last.closed, [
          'General',
          'Members',
          'Email',
          'Slack',
        ]);
      },
    );

    test('snapshot has no closed entry on a page with nothing closed', () {
      final agent = ObservationRegistry();
      cleanups.add(addSwitch(agent, {}, 'terms', 'Accept the terms'));
      expect(
        agent.snapshot().map((component) => component.ref),
        isNot(contains('closed')),
      );
    });

    test(
      'a name two sections behind a tab share is refused, and the page goes back',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final outcome = await agent.act([check('Deploy failures')]);
        expect(outcome.status, AgentStatus.ambiguous);
        expect(
          outcome.message,
          '"Deploy failures" is in 2 closed sections: Notifications > Email, '
          'Notifications > Slack. Put the one you mean first, like '
          '"Email > Deploy failures".',
        );
        expect(settings.tabs.api.value, 'general');
        expect(settings.saved, isEmpty);
      },
    );

    test(
      'a place that only half fits is refused, with what each closed place holds',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final outcome = await agent.act([
          check('Slack notifications > Weekly digest'),
        ]);
        expect(
          outcome.message,
          'No "Weekly digest" in a section or tab named like "Slack '
          'notifications". Behind what is closed: Members: Invite only. '
          'Notifications > Email: Deploy failures, Weekly digest. '
          'Notifications > Slack: Deploy failures.',
        );
        expect(settings.saved, isEmpty);
        expect(settings.tabs.api.value, 'general');
      },
    );

    test(
      'a wrong guess says what the closed tabs and sections hold, so the steps after it can be fixed with it',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final outcome = await agent.act([
          AgentStep('Settings', 'setValue', ['Billing']),
          check('Email > Weekly summary'),
        ]);
        expect(outcome.status, AgentStatus.refused);
        expect(
          outcome.message,
          matches(
            RegExp(
              r'^No item "Billing" in Settings \(c\d+\)\. Its items: General, '
              r'Members, Notifications\. Behind what is closed: Members: '
              r'Invite only\. Notifications > Email: Deploy failures, Weekly '
              r'digest\. Notifications > Slack: Deploy failures\. Send it '
              r'again with the step after it, 2 steps in one call\.$',
            ),
          ),
        );
        expect(settings.tabs.api.value, 'general');
        final looks = settings.moves.length;
        final refused = await agent.act([
          check('Public project'),
          AgentStep('Public project', 'press'),
        ]);
        expect(refused.status, isNot(AgentStatus.completed));
        expect(refused.message ?? '', isNot(contains('Behind what is closed')));
        expect(settings.moves, hasLength(looks));
      },
    );

    test(
      'a closed query reads what the other tabs and closed sections hold, and goes back',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        settings.saved['email-digest'] = true;
        List<String> read(AgentQueryResult result) => [
          for (final component in result.components)
            if (component.component == 'checkbox' &&
                (!component.offPage || component.sections.isNotEmpty))
              '${component.offPage ? '${component.sections.join(' > ')} > ' : ''}'
                  '${component.label}: ${component.state['checked']}',
        ];
        expect(read(await agent.queryClosed()), [
          'Public project: false',
          'Members > Invite only: false',
          'Notifications > Email > Deploy failures: false',
          'Notifications > Email > Weekly digest: true',
          'Notifications > Slack > Deploy failures: false',
        ]);
        expect(settings.tabs.api.value, 'general');
        expect(read(await agent.queryClosed(text: 'deploy failures')), [
          'Notifications > Email > Deploy failures: false',
          'Notifications > Slack > Deploy failures: false',
        ]);
        // Without it, a query opens nothing.
        expect(read(AgentQueryResult(agent.query(text: 'Invite only'))), [
          'Members > Invite only: false',
        ]);
        expect(settings.tabs.api.value, 'general');
        final listed = agent.query(text: 'Weekly digest');
        expect(listed, hasLength(1));
        expect(listed.single.offPage, isTrue);
        expect(listed.single.actions, isEmpty);
      },
    );

    // Upstream's second half, registerTools' allow, is the browser's
    // modelContext (N/A).
    test(
      "a closed query asks allow before each look, and a browser agent's asks registerTools' allow too",
      () async {
        final agent = ObservationRegistry();
        await mountSettings(agent);
        final asked = <String>[];
        final result = await agent.queryClosed(
          allow: (control, step) {
            asked.add('${step.action} ${step.arguments.first}');
            return step.arguments.first != 'members';
          },
        );
        expect(
          [
            for (final component in result.components)
              if (component.actions.isNotEmpty && component.label != null)
                component.label,
          ],
          [
            'Settings',
            'Public project',
            'Deploy failures',
            'Weekly digest',
            'Deploy failures',
          ],
        );
        expect(asked, [
          'setValue members',
          'setValue notifications',
          'open email',
          'open slack',
        ]);
      },
    );

    test(
      'a closed query whose look nobody answers says so and leaves the page as it was',
      () async {
        final agent = ObservationRegistry(
          confirmationTimeout: const Duration(milliseconds: 50),
        );
        final settings = await mountSettings(agent);
        final result = await agent.queryClosed(
          allow: (control, step) => Completer<bool>().future,
        );
        expect(result.components, isEmpty);
        expect(
          result.error,
          matches(
            RegExp(
              r"^No answer to setValue on c\d+ in 50 ms, so it didn't run\. "
              r"The page asks before an agent's step and nobody answered: "
              r"tell the person what you could and couldn't do before trying "
              r"again\. What is closed wasn't read\.$",
            ),
          ),
        );
        expect(settings.tabs.api.value, 'general');
        // The next call isn't held up.
        expect(
          agent
              .query(text: 'Public project')
              .map((component) => component.label),
          ['Public project'],
        );
      },
    );

    test(
      "a wrong guess still fails as a step when the look for what is closed isn't answered",
      () async {
        final agent = ObservationRegistry(
          confirmationTimeout: const Duration(milliseconds: 50),
        );
        final settings = await mountSettings(agent);
        FutureOr<bool> allow(AgentComponent control, AgentStep step) {
          if (step.arguments.first == 'members') {
            return Completer<bool>().future;
          }
          return true;
        }

        final outcome = await agent.act([
          AgentStep('Settings', 'setValue', ['Billing']),
        ], allow: allow);
        expect(outcome.status, isNot(AgentStatus.completed));
        expect(
          outcome.message,
          matches(
            RegExp(
              r'^No item "Billing" in Settings \(c\d+\)\. Its items: General, '
              r'Members, Notifications\.',
            ),
          ),
        );
        expect(settings.tabs.api.value, 'general');
      },
    );

    test(
      'a step that names a tab or a section and gives no value means that one',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final outcome = await agent.act([
          AgentStep('Notifications', 'press'),
          AgentStep('Email', 'open'),
        ]);
        expect(outcome.status, AgentStatus.completed);
        expect(settings.tabs.api.value, 'notifications');
        expect(settings.channels?.context.state, ['email']);
        expect(
          (await agent.act([
            AgentStep('accordion', 'press', ['Slack']),
          ])).status,
          AgentStatus.completed,
        );
        expect(settings.channels?.context.state, ['slack']);
        final unnamed = await agent.act([AgentStep('accordion', 'open')]);
        expect(
          unnamed.message,
          matches(
            RegExp(
              r'^open on accordion \(c\d+\) takes one of its items: Email, '
              r'Slack\.$',
            ),
          ),
        );
        expect(settings.channels?.context.state, ['slack']);
      },
    );

    test(
      'allow is asked before each tab or section opens to look, and a no keeps it closed',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final asked = <String>[];
        final outcome = await agent.act(
          [check('Weekly digest')],
          allow: (control, step) {
            asked.add('${step.action} ${step.arguments.first}');
            return step.arguments.first != 'notifications';
          },
        );
        expect(
          outcome.message,
          matches(
            RegExp(
              r'^No component "Weekly digest" on the page\. .* It may be '
              r'behind one of these, which a step can open first: Settings '
              r'\(c\d+\): Members, Notifications\. Behind what is closed: '
              r'Members: Invite only\.$',
            ),
          ),
        );
        expect(asked, ['setValue members', 'setValue notifications']);
        expect(settings.moves, ['settings members', 'settings general']);
        expect(settings.tabs.api.value, 'general');
      },
    );

    test(
      'a tab its parent selects a moment later is still looked behind',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent, held: true);
        final outcome = await agent.act([check('Invite only')]);
        expect(outcome.status, AgentStatus.completed);
        expect(settings.tabs.api.value, 'members');
        expect(settings.saved, {'invite': true});
      },
    );

    test(
      'a tab its parent selects a moment later is back before the next one opens',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent, held: true);
        final outcome = await agent.act([check('Nowhere')]);
        expect(outcome.status, isNot(AgentStatus.completed));
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(settings.moves, [
          'settings members',
          'settings general',
          'settings notifications',
          'channels email',
          'channels none',
          'channels slack',
          'channels none',
          'settings general',
        ]);
        expect(settings.tabs.api.value, 'general');
      },
    );

    test(
      "a tab inside data-agent-confirm isn't opened to look, and a step on it needs a person",
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        // The tab's confirm mark, as a renderer passes data-agent-confirm.
        settings.tabParts['members']!.update(const {}, {
          'value': 'members',
          'confirm': 'Shows who is on the project',
        }, const {});
        final outcome = await agent.act([check('Invite only')]);
        expect(outcome.status, isNot(AgentStatus.completed));
        final asked = <String>[];
        bool allow(AgentComponent control, AgentStep step) {
          asked.add('${step.action} ${step.arguments.firstOrNull}');
          return true;
        }

        await agent.act([check('Invite only')], allow: allow);
        await agent.queryClosed(allow: allow);
        expect(asked, isNot(contains('setValue members')));
        expect(settings.moves, isNot(contains('settings members')));
        final named = await agent.act([
          AgentStep('Settings', 'setValue', ['Members']),
        ]);
        expect(named.status, AgentStatus.confirmationRequired);
        expect(
          named.message,
          startsWith('Needs a person: "Shows who is on the project".'),
        );
        expect(settings.moves, isNot(contains('settings members')));
      },
    );

    // Dart's act passes what allow throws on to its caller; the tab still
    // goes back first.
    test('a look that allow stops part way puts the tab back', () async {
      final agent = ObservationRegistry();
      final settings = await mountSettings(agent);
      await expectLater(
        agent.act(
          [check('Nowhere')],
          allow: (control, step) {
            if (control.component == 'accordion') {
              throw StateError('Nobody answered');
            }
            return true;
          },
        ),
        throwsStateError,
      );
      expect(settings.moves, contains('settings notifications'));
      expect(settings.tabs.api.value, 'general');
    });

    test("a disabled tab isn't opened to look", () async {
      final agent = ObservationRegistry();
      final settings = await mountSettings(agent, disabledTab: 'members');
      final outcome = await agent.act([check('Invite only')]);
      expect(outcome.status, isNot(AgentStatus.completed));
      expect(settings.moves, isNot(contains('settings members')));
    });

    test(
      'sections open to look before tabs do, and tabs stay when a section has it',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        await agent.act([AgentStep('Notifications', 'press')]);
        settings.moves.clear();
        final outcome = await agent.act([check('Weekly digest')]);
        expect(outcome.status, AgentStatus.completed);
        expect(settings.moves, [
          'channels email',
          'channels none',
          'channels slack',
          'channels none',
          'channels email',
        ]);
      },
    );

    test(
      "a section and a collapsible inside data-agent-confirm aren't opened to look, and a step on one needs a person",
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final orders = mountOrders(agent);
        await agent.act([AgentStep('Notifications', 'press')]);
        settings.sectionConfirms['email'] = 'Shows the email settings';
        orders.more.setObserver(
          agent,
          label: 'More options',
          confirm: 'Shows the gift options',
        );
        final section = await agent.act([AgentStep('Email', 'open')]);
        expect(
          section.message,
          startsWith('Needs a person: "Shows the email settings".'),
        );
        final options = await agent.act([
          AgentStep('More options', 'setOpen', [true]),
        ]);
        expect(
          options.message,
          startsWith('Needs a person: "Shows the gift options".'),
        );
        expect(
          (await agent.act([check('Gift wrap')])).status,
          isNot(AgentStatus.completed),
        );
        expect(settings.moves, contains('channels slack'));
        expect(settings.moves, isNot(contains('channels email')));
        expect(orders.more.api.isOpen, isFalse);
      },
    );

    test(
      "what a closed section still holds as it animates out isn't taken for the next one's",
      () async {
        final agent = ObservationRegistry();
        final saved = <String, bool>{};
        final sections = [
          for (final (name, field) in [
            ('Email', 'Weekly summary'),
            ('Slack', 'Mentions'),
          ])
            () {
              // Like a renderer that keeps what's leaving mounted and inert
              // for its exit animation, and brings it back.
              ObservedControl? content;
              Timer? leaving;
              var inert = false;
              final instance = collapsiblePrimitive.create(
                CollapsibleOptions(
                  onChange: (change) {
                    leaving?.cancel();
                    if (!change.value) {
                      inert = true;
                      leaving = Timer(const Duration(milliseconds: 300), () {
                        content?.detach();
                        content = null;
                      });
                      return;
                    }
                    inert = false;
                    content ??= agent.attach(
                      'checkbox',
                      label: field,
                      inert: () => inert,
                      read: () => {'checked': saved[field] ?? false},
                      actions: () => {
                        'setChecked': (args) {
                          saved[field] = args.single == true;
                          return true;
                        },
                      },
                    );
                  },
                ),
                observer: agent,
                label: name,
              );
              cleanups.add(() {
                leaving?.cancel();
                content?.detach();
                instance.dispose();
              });
              return instance;
            }(),
        ];
        final outcome = await agent.act([check('Weekly summary')]);
        expect(outcome.status, AgentStatus.completed);
        expect(outcome.message, isNull);
        expect(saved, {'Weekly summary': true});
        expect(sections.map((section) => section.api.isOpen), [true, false]);
      },
    );

    test(
      'a step finds its component on another page of a pagination and goes there',
      () async {
        final agent = ObservationRegistry();
        final orders = mountOrders(agent);
        final changes = <ObservedChange>[];
        cleanups.add(agent.observe(changes.add));
        final outcome = await agent.act([check('Order 3')]);
        expect(outcome.status, AgentStatus.completed);
        expect(
          changes
              .skip(changes.length - 2)
              .map((c) => '${c.component} ${c.key} ${c.value}'),
          ['pagination page 3', 'checkbox checked true'],
        );
        expect(changes.last.label, 'Order 3');
        expect(orders.pages.api.page, 3);
        expect(orders.saved['order-3'], isTrue);
      },
    );

    test(
      'a step finds its component in a closed collapsible and opens it',
      () async {
        final agent = ObservationRegistry();
        final orders = mountOrders(agent);
        final outcome = await agent.act([check('Gift wrap')]);
        expect(outcome.status, AgentStatus.completed);
        expect(orders.more.api.isOpen, isTrue);
        expect(orders.saved['gift'], isTrue);
      },
    );

    test(
      'a wrong guess says what the other pages and a closed collapsible hold, and the page goes back',
      () async {
        final agent = ObservationRegistry();
        final orders = mountOrders(agent);
        final outcome = await agent.act([check('Order 9')]);
        expect(
          outcome.message,
          'No component "Order 9" on the page. Its labels: Order 1, Pages, '
          'More options. Behind what is closed: More options: Gift wrap. '
          'page 2: Order 2. page 3: Order 3.',
        );
        expect(orders.pages.api.page, 1);
        expect(orders.more.api.isOpen, isFalse);
      },
    );

    test(
      "what one step's look found is not said again by a later step that looks nowhere",
      () async {
        final agent = ObservationRegistry();
        final orders = mountOrders(agent);
        final outcome = await agent.act([
          check('Order 2'),
          AgentStep('Order 2', 'press'),
        ]);
        expect(orders.pages.api.page, 2);
        expect(outcome.completed, 1);
        expect(outcome.message ?? '', isNot(contains('Behind what is closed')));
      },
    );

    test('a cancelled call stops looking behind what is closed', () async {
      final agent = ObservationRegistry();
      final settings = await mountSettings(agent);
      final stop = Completer<void>();
      void listen() {
        if (settings.tabs.api.value != 'general' && !stop.isCompleted) {
          stop.complete();
        }
      }

      settings.tabs.context.addListener(listen);
      cleanups.add(() => settings.tabs.context.removeListener(listen));
      final outcome = await agent.act([
        check('Nothing by this name'),
      ], cancel: stop.future);
      expect(outcome.status, isNot(AgentStatus.completed));
      expect(settings.moves, ['settings members', 'settings general']);
    });

    test(
      'a listing of the whole page shows three rows of each closed place and counts the rest, and text finds them all',
      () async {
        final agent = ObservationRegistry();
        await mountSettings(agent, members: 5);
        List<String> rows(AgentQueryResult result) => [
          for (final component in result.components)
            if (component.sections.join(' > ') == 'Members' &&
                component.row != null)
              component.row!,
        ];
        final listed = await agent.queryClosed();
        expect(rows(listed), [
          'Member 1 Admin',
          'Member 2 Admin',
          'Member 3 Admin',
        ]);
        expect(listed.components.last.ref, 'more');
        expect(listed.components.last.more, 2);
        expect(rows(await agent.queryClosed(text: 'Member')), [
          'Member 1 Admin',
          'Member 2 Admin',
          'Member 3 Admin',
          'Member 4 Admin',
          'Member 5 Admin',
        ]);
      },
    );

    test('a listing of one kind shows every row of a closed place', () async {
      final agent = ObservationRegistry();
      await mountSettings(agent, members: 5);
      final listed = await agent.queryClosed(component: 'checkbox');
      final rows = {
        for (final component in listed.components)
          if (component.sections.join(' > ') == 'Members' &&
              component.row != null)
            component.row,
      };
      expect(rows, hasLength(5));
      expect(listed.components.last.ref, isNot('more'));
    });

    test(
      "two controls on one row count as one of a closed place's three rows",
      () async {
        final agent = ObservationRegistry();
        await mountSettings(agent, members: 5, removable: true);
        final listed = await agent.queryClosed();
        List<String> rows(String label) => [
          for (final component in listed.components)
            if (component.label == label &&
                (component.row?.contains('Member') ?? false))
              component.row!,
        ];
        expect(rows('Remove'), [
          'Member 1 Admin',
          'Member 2 Admin',
          'Member 3 Admin',
        ]);
        expect(rows('Select').where((row) => row.endsWith('Remove')), [
          'Member 1 Admin Remove',
          'Member 2 Admin Remove',
          'Member 3 Admin Remove',
        ]);
        expect(listed.components.last.ref, 'more');
        expect(listed.components.last.more, 2);
      },
    );

    test(
      'a failed step says the steps before it stay done and what to send again',
      () async {
        final agent = ObservationRegistry();
        final settings = await mountSettings(agent);
        final outcome = await agent.act([
          check('Public project'),
          check('Nothing by this name'),
          check('Invite only'),
          check('Weekly digest'),
        ]);
        expect(outcome.completed, 1);
        expect(
          outcome.message,
          matches(
            RegExp(
              r' The steps before this one stay done\. Send it again with the '
              r'2 steps after it, 3 steps in one call\.$',
            ),
          ),
        );
        expect(outcome.message, contains('Behind what is closed: Members'));
        expect(outcome.message, isNot(contains('which a step can open first')));
        expect(settings.saved, {'public': true});
      },
    );

    test(
      'a long list of what left the page stops at ten and counts the rest',
      () async {
        final agent = ObservationRegistry();
        await mountSettings(agent, members: 12);
        await agent.act([AgentStep('Members', 'press')]);
        final outcome = await agent.act([AgentStep('General', 'press')]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(outcome.steps.first.gone, hasLength(11));
        expect(outcome.steps.first.gone.last, 'and 3 more');
      },
    );
  });
}

class _Settings {
  late PrimitiveInstance<SdkTabsOptions, String?, TabsApi, TabsParts> tabs;
  PrimitiveInstance<
    AccordionOptions,
    List<String>,
    AccordionApi,
    AccordionParts
  >?
  channels;
  final saved = <String, bool>{};
  final moves = <String>[];
  final tabParts = <String, MountedPrimitivePart>{};

  /// The sections' confirm marks, as a renderer passes data-agent-confirm.
  final sectionConfirms = <String, String>{};
}

class _Orders {
  late PrimitiveInstance<
    SdkPaginationOptions,
    int,
    PaginationApi,
    PaginationParts
  >
  pages;
  late PrimitiveInstance<
    CollapsibleOptions,
    bool,
    CollapsibleApi,
    CollapsibleParts
  >
  more;
  final saved = <String, bool>{};
}
