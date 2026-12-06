import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream infra cases (agent.test.ts, agent-marks.test.ts,
/// agent-file-input.test.ts, observe.test.ts) once marked N/A. An
/// [ObservationRegistry] is the page and the agent; `act`'s `cancel` future
/// stands in for an AbortSignal.
void main() {
  late ObservationRegistry agent;
  setUp(() => agent = ObservationRegistry());

  PrimitiveInstance<O, S, A, P> mount<O, S, A, P>(
    PrimitiveDefinition<O, S, A, P> definition,
    O options,
    String label,
  ) {
    final instance = definition.create(options, observer: agent, label: label);
    addTearDown(() {
      if (instance.context.mounted) instance.dispose();
    });
    return instance;
  }

  // A button an agent presses, counting its presses.
  List<int> mountButton(String label, {String? confirm}) {
    final presses = [0];
    final button = ButtonObservationBinding();
    addTearDown(button.dispose);
    button.bind(
      agent,
      label: label,
      confirm: confirm,
      available: () => true,
      press: () {
        presses[0]++;
        return true;
      },
      read: () => const {},
    );
    return presses;
  }

  group('agent', () {
    test(
      'a step without a ref or an action fails with a message the model can act on',
      () async {
        mount(
          checkboxPrimitive,
          const SdkCheckboxOptions.declarative(),
          'Accept the terms',
        );
        final noRef = await agent.act([AgentStep('', 'press')]);
        expect(noRef.ok, isFalse);
        expect(
          noRef.message,
          "steps[0] needs a ref: a component's ref from snapshot, or its "
          'label. No step ran.',
        );
        final noAction = await agent.act([AgentStep('Accept the terms', '')]);
        expect(
          noAction.message,
          'steps[0], on "Accept the terms", needs an action, like "press". '
          'No step ran.',
        );
      },
    );

    test('a number is text to a field that holds text', () async {
      final instance = mount(
        inputPrimitive,
        const SdkInputOptions.declarative(defaultValue: ''),
        'Zip code',
      );
      final outcome = await agent.act([
        AgentStep('Zip code', 'setValue', [94107]),
      ]);
      expect(outcome.ok, isTrue, reason: outcome.message);
      expect(instance.api.value, '94107');
    });

    // Dart select values are always text, so only the first half: the list of
    // numbers has no Dart counterpart.
    test(
      'a number is text to a list of text with nothing chosen, and a number to a list of numbers',
      () async {
        final c = SelectController(const [
          SelectOption('1', '1'),
          SelectOption('2', '2'),
          SelectOption('3', '3'),
        ]);
        final binding = ValueObservationBinding<List<String>>();
        binding.bind(
          agent,
          c,
          items: () => c.formOptions.map((option) => option.agentItem),
          component: 'select',
          key: 'value',
          action: 'setValue',
          read: () => c.selectedValues,
          write: c.setValues,
          locked: () => false,
          label: 'Seats',
        );
        addTearDown(() {
          binding.dispose();
          c.dispose();
        });
        final outcome = await agent.act([
          AgentStep('Seats', 'setValue', [2]),
        ]);
        expect(outcome.ok, isTrue, reason: outcome.message);
        expect(c.selectedValues, ['2']);
      },
    );

    test('a slider given text takes the number in it', () async {
      final instance = mount(
        sliderPrimitive,
        SdkSliderOptions.declarative(
          min: 30,
          max: 365,
          defaultValue: const [30],
        ),
        'Data retention',
      );
      await agent.act([
        AgentStep('Data retention', 'setValue', ['90 days']),
      ]);
      expect(instance.context.state, [90]);
      final outcome = await agent.act([
        AgentStep('Data retention', 'setValue', ['a lot']),
      ]);
      expect(outcome.message, matches(RegExp('takes a number')));
    });
  });

  group('agent-file-input', () {
    test(
      "a step's text isn't a file, so setValue and addFiles refuse it",
      () async {
        const a = SdkFile<Object?>(handle: 'a', name: 'a.pdf', size: 1);
        const b = SdkFile<Object?>(handle: 'b', name: 'b.pdf', size: 1);
        final view = mount(
          fileInputPrimitive,
          const SdkFileInputOptions<Object?>.declarative(
            id: 'attachments',
            multiple: true,
            defaultValue: [a, b],
          ),
          'Attachments',
        );
        final entry = agent.snapshot().single;
        for (final action in ['setValue', 'addFiles']) {
          final result = await agent.act([
            AgentStep(entry.ref, action, ['report.pdf']),
          ]);
          expect(result.ok, isFalse);
          expect(result.message, contains('takes files'));
        }
        expect(view.api.controller.value, [a, b]);
      },
    );
  });

  group('agent-marks', () {
    test(
      "aborting act's signal ends a step waiting on allow, skips the rest and frees the next call",
      () async {
        var asked = false;
        final buy = mountButton('Buy credits');
        final save = mountButton('Save');
        final stop = Completer<void>();
        final call = agent.act(
          [AgentStep('Buy credits', 'press'), AgentStep('Save', 'press')],
          allow: (_, _) {
            asked = true;
            return Completer<bool>().future;
          },
          cancel: stop.future,
        );
        while (!asked) {
          await Future<void>.delayed(Duration.zero);
        }
        stop.complete();
        final outcome = await call;
        expect(outcome.status, AgentStatus.cancelled);
        expect(
          outcome.message,
          matches(RegExp(r'^press on c\d+ was cancelled\.$')),
        );
        expect(buy.single, 0);
        expect(save.single, 0);
        expect(agent.query(component: 'button'), isA<List<AgentComponent>>());
        final next = await agent.act([AgentStep('Save', 'press')]);
        expect(next.ok, isTrue, reason: next.message);
      },
    );

    test('act with a signal that already aborted runs no step', () async {
      final buy = mountButton('Buy credits');
      final result = await agent.act([
        AgentStep('Buy credits', 'press'),
      ], cancel: Future<void>.value());
      expect(result.status, AgentStatus.cancelled);
      expect(result.message, 'press on Buy credits was cancelled.');
      expect(buy.single, 0);
    });

    test(
      'aborting a call waiting for its turn settles it at once, and it never runs',
      () async {
        Completer<bool>? answer;
        final buy = mountButton('Buy credits', confirm: r'Charges $20');
        final save = mountButton('Save');
        FutureOr<bool> allow(AgentComponent control, AgentStep step) {
          if (control.confirm == null) return true;
          return (answer = Completer<bool>()).future;
        }

        final first = agent.act([
          AgentStep('Buy credits', 'press'),
        ], allow: allow);
        while (answer == null) {
          await Future<void>.delayed(Duration.zero);
        }
        final stop = Completer<void>();
        final second = agent.act(
          [AgentStep('Save', 'press')],
          allow: allow,
          cancel: stop.future,
        );
        stop.complete();
        final cancelled = await second;
        expect(cancelled.ok, isFalse);
        expect(cancelled.message, 'press on Save was cancelled.');
        expect(cancelled.steps, isEmpty);
        expect(cancelled.values, isEmpty);
        expect(answer!.isCompleted, isFalse);
        answer!.complete(true);
        expect((await first).ok, isTrue);
        expect(buy.single, 1);
        await agent.act([]);
        expect(save.single, 0);
      },
    );
  });

  group('observe', () {
    test('agent.subscribe hears the same changes', () {
      final heard = <ObservedChange>[], changes = <ObservedChange>[];
      addTearDown(agent.subscribe(heard.add));
      addTearDown(agent.observe(changes.add));
      final instance = mount(
        inputPrimitive,
        const SdkInputOptions.declarative(),
        'Digest',
      );
      instance.api.setValue('daily');
      expect(heard, hasLength(1));
      expect(heard.single, same(changes.single));
    });

    test(
      'agent.subscribe leaves out a change to a hidden component, which observe reports',
      () {
        final heard = <ObservedChange>[], changes = <ObservedChange>[];
        addTearDown(agent.subscribe(heard.add));
        addTearDown(agent.observe(changes.add));
        var hidden = false;
        final instance = mount(
          inputPrimitive,
          const SdkInputOptions.declarative(),
          'Digest',
        )..surroundingHidden = () => hidden;
        hidden = true;
        instance.api.setValue('daily');
        expect(heard, isEmpty);
        expect(changes, hasLength(1));
        hidden = false;
        instance.api.setValue('weekly');
        expect(heard, hasLength(1));
        expect(heard.single, same(changes[1]));
      },
    );

    // Dart has no element to bind: a primitive made with the registry is on
    // it from the start.
    test('agent.subscribe hears a component before its element binds', () {
      final heard = <ObservedChange>[];
      addTearDown(agent.subscribe(heard.add));
      final instance = mount(
        inputPrimitive,
        const SdkInputOptions.declarative(),
        'Digest',
      );
      instance.api.setValue('daily');
      expect(heard, hasLength(1));
    });

    test("agent.subscribe hears a panel open and close while it's hidden", () {
      final heard = <List<Object?>>[];
      addTearDown(agent.subscribe((c) => heard.add([c.key, c.value])));
      final instance = mount(
        collapsiblePrimitive,
        const CollapsibleOptions(),
        'Details',
      )..surroundingHidden = () => true;
      instance.api.setOpen(true);
      instance.api.setOpen(false);
      expect(heard, [
        ['open', true],
        ['open', false],
      ]);
    });
  });
}
