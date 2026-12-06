@TestOn('browser')
library;

// Ports of upstream agent-secret-groups.test.ts: a checkbox group, a
// multiple toggle group and a single toggle group, each with a private and a
// public item, inside a region the page may mark secret.
import 'package:jaspr/dom.dart';
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

typedef _Group = ({
  ObservationRegistry registry,
  String ref,
  List<String> Function() value,
  void Function(List<String>) setValue,
});

void main() {
  Future<_Group> mountGroup(
    ClientTester tester,
    String kind,
    List<String> value, {
    bool secret = true,
    bool disabled = true,
  }) async {
    final registry = ObservationRegistry();
    final checks = CheckboxGroupController([
      CheckboxChoice('private-key', 'Private label', disabled: disabled),
      const CheckboxChoice('public-key', 'Public label'),
    ], initial: value);
    final toggles = ToggleGroupController(
      [
        ToggleItem('private-key', 'Private label', disabled: disabled),
        const ToggleItem('public-key', 'Public label'),
      ],
      multiple: kind == 'toggle',
      deselectable: kind != 'single toggle',
      initial: value,
    );
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div(id: 'area', [
          if (kind == 'checkbox')
            SdkCheckboxGroup(
              id: 'choices',
              label: 'Choices',
              controller: checks,
            )
          else
            SdkToggleGroup(
              id: 'choices',
              label: 'Choices',
              controller: toggles,
            ),
        ]),
      ),
    );
    await pumpEventQueue();
    // The ref is read while the name shows; the region turns secret after.
    final ref = registry.query(within: 'Choices').single.ref;
    if (secret) {
      web.document
          .getElementById('area')!
          .setAttribute('data-agent-secret', '');
    }
    return (
      registry: registry,
      ref: ref,
      value: () => kind == 'checkbox' ? checks.value : toggles.value,
      setValue: (next) =>
          kind == 'checkbox' ? checks.setValue(next) : toggles.setValue(next),
    );
  }

  for (final kind in ['checkbox', 'toggle', 'single toggle']) {
    group('$kind group', () {
      testClient('an empty replacement never names a held disabled selection', (
        tester,
      ) async {
        final group = await mountGroup(tester, kind, ['private-key']);
        final outcome = await group.registry.act([
          AgentStep(group.ref, 'setValue', [<String>[]]),
        ]);
        expect(outcome.ok, isFalse);
        expect(outcome.message, isNot(contains('private-key')));
        expect(outcome.message, isNot(contains('Private label')));
        expect(group.value(), ['private-key']);
      });

      testClient(
        'a secret replacement rechecks items disabled during authorization',
        (tester) async {
          final group = await mountGroup(tester, kind, [
            'public-key',
          ], disabled: false);
          final outcome = await group.registry.act(
            [
              AgentStep(group.ref, 'setValue', [
                ['public-key'],
              ]),
            ],
            allow: (_, _) {
              web.document
                  .querySelector('button')!
                  .setAttribute('aria-disabled', 'true');
              return true;
            },
          );
          expect(outcome.ok, isFalse);
          expect(outcome.message, contains('has a disabled item'));
          expect(group.value(), ['public-key']);
        },
      );

      testClient(
        'a non-secret replacement keeps the disabled-release behavior',
        (tester) async {
          final group = await mountGroup(tester, kind, [
            'private-key',
          ], secret: false);
          final outcome = await group.registry.act([
            AgentStep('Choices', 'setValue', [<String>[]]),
          ]);
          expect(outcome.ok, isFalse);
          expect(
            outcome.message,
            contains(
              kind == 'single toggle'
                  ? 'keeps one toggle pressed'
                  : 'is disabled now',
            ),
          );
          expect(group.value(), ['private-key']);
        },
      );

      for (final allowed in [true, false]) {
        testClient(
          'secret replacements reveal no selection when allow returns $allowed',
          (tester) async {
            final group = await mountGroup(tester, kind, []);
            final target = group.ref;
            for (final requested in [
              <String>[],
              ['public-key'],
              ['private-key'],
            ]) {
              final messages = <String?>{};
              for (final held in [
                <String>[],
                ['private-key'],
                ['public-key'],
              ]) {
                group.setValue(held);
                await pumpEventQueue();
                final outcome = await group.registry.act([
                  AgentStep(target, 'setValue', [requested]),
                ], allow: (_, _) => allowed);
                expect(outcome.ok, isFalse, reason: '$requested from $held');
                expect(group.value(), held);
                messages.add(outcome.message);
                expect(outcome.message, isNot(contains('Private label')));
                expect(outcome.message, isNot(contains('private-key')));
              }
              expect(messages, hasLength(1), reason: '$requested: $messages');
            }
          },
        );
      }

      testClient(
        'secret groups with enabled items can still replace their selection',
        (tester) async {
          final group = await mountGroup(tester, kind, [
            'private-key',
          ], disabled: false);
          final outcome = await group.registry.act([
            AgentStep(group.ref, 'setValue', [
              ['public-key'],
            ]),
          ]);
          expect(outcome.ok, isTrue, reason: outcome.message);
          expect(group.value(), ['public-key']);
        },
      );
    });
  }

  testClient(
    "a secret single toggle's empty replacement doesn't reveal whether it holds a value",
    (tester) async {
      final group = await mountGroup(
        tester,
        'single toggle',
        [],
        disabled: false,
      );
      final target = group.ref;
      final messages = <String?>{};
      for (final held in [
        <String>[],
        ['private-key'],
      ]) {
        group.setValue(held);
        await pumpEventQueue();
        final outcome = await group.registry.act([
          AgentStep(target, 'setValue', [<String>[]]),
        ]);
        expect(outcome.ok, isFalse, reason: '$held');
        expect(group.value(), held);
        messages.add(outcome.message);
      }
      expect(messages, hasLength(1), reason: '$messages');
    },
  );
}
