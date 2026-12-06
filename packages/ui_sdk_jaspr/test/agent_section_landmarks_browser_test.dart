@TestOn('browser')
library;

// Ports of upstream agent-section-landmarks.test.ts: a labelled section or a
// fieldset's legend names the section an agent reads a control in, and text
// the page marks private never names one.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  final regions = <(String, Component Function(String, List<Component>))>[
    (
      'a labelled section',
      (name, children) => section(attributes: {'aria-label': name}, children),
    ),
    (
      'a fieldset with a legend',
      (name, children) => fieldset([
        legend([.text(name)]),
        ...children,
      ]),
    ),
  ];

  for (final (kind, wrap) in regions) {
    testClient('$kind tells two buttons of one name apart', (tester) async {
      final registry = ObservationRegistry();
      final pressed = <String>[];
      tester.pumpComponent(
        SdkObservationScope(
          registry: registry,
          child: div([
            for (final name in ['Draft', 'Account'])
              wrap(name, [
                SdkButton(
                  builder: (_) => .text('Delete'),
                  action: () => pressed.add(name),
                ),
              ]),
          ]),
        ),
      );
      await pumpEventQueue();
      expect(
        registry
            .snapshot()
            .where((entry) => entry.label == 'Delete')
            .map((entry) => entry.sections),
        [
          ['Draft'],
          ['Account'],
        ],
      );
      final outcome = await registry.act([
        AgentStep('Account > Delete', 'press'),
      ]);
      expect(outcome.ok, isTrue, reason: outcome.message);
      expect(pressed, ['Account']);
    });
  }

  // Two buttons of one name, each in a fieldset: [fieldset] gives the
  // fieldset's attributes, [legend] its legend, and [before] what renders
  // ahead of it, for each of "Draft" and "Card 4242".
  Future<({List<List<String>> sections, String found})> twoFieldsets(
    ClientTester tester, {
    Map<String, String> Function(String name)? fieldsetAttributes,
    required Component Function(String name) legendOf,
    Component Function(String name)? before,
  }) async {
    final registry = ObservationRegistry();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          for (final name in ['Draft', 'Card 4242']) ...[
            ?before?.call(name),
            fieldset(attributes: fieldsetAttributes?.call(name), [
              legendOf(name),
              SdkButton(builder: (_) => .text('Delete'), action: () {}),
            ]),
          ],
        ]),
      ),
    );
    await pumpEventQueue();
    final sections = [
      for (final entry in registry.snapshot())
        if (entry.label == 'Delete') entry.sections,
    ];
    final found = registry
        .query(text: 'Delete')
        .map(
          (entry) =>
              '${entry.label} ${entry.sections} ${entry.qualifiedLabel} '
              '${entry.state} ${entry.items.map((item) => item.label)}',
        )
        .join('\n');
    return (sections: sections, found: found);
  }

  for (final mark in ['data-agent-hidden', 'data-agent-secret']) {
    testClient('a legend inside $mark names no section', (tester) async {
      final (:sections, :found) = await twoFieldsets(
        tester,
        legendOf: (name) =>
            legend(attributes: {if (name != 'Draft') mark: ''}, [.text(name)]),
      );
      expect(sections, [
        ['Draft'],
        <String>[],
      ]);
      expect(found, isNot(contains('4242')));
    });
  }

  for (final mark in ['data-agent-hidden', 'data-agent-secret']) {
    final kind = mark == 'data-agent-hidden' ? 'hidden' : 'secret';
    testClient('a legend names its section without its $kind text', (
      tester,
    ) async {
      final (:sections, :found) = await twoFieldsets(
        tester,
        legendOf: (name) => name == 'Draft'
            ? legend([.text(name)])
            : legend([
                .text('Card '),
                span(attributes: {mark: ''}, [.text('4242')]),
              ]),
      );
      expect(sections, [
        ['Draft'],
        ['Card'],
      ]);
      expect(found, isNot(contains('4242')));
    });
  }

  String namerId(String name) => 'namer-${name.replaceAll(' ', '-')}';

  testClient('a secret element a legend points to names nothing', (
    tester,
  ) async {
    final (:sections, :found) = await twoFieldsets(
      tester,
      before: (name) => span(
        id: namerId(name),
        attributes: {if (name != 'Draft') 'data-agent-secret': ''},
        [.text(name)],
      ),
      fieldsetAttributes: (name) => {'aria-labelledby': namerId(name)},
      legendOf: (_) => legend([.text('Payment')]),
    );
    expect(sections, [
      ['Draft'],
      ['Payment'],
    ]);
    expect(found, isNot(contains('4242')));
  });

  testClient(
    'an element inside a secret region that a fieldset points to names nothing',
    (tester) async {
      final (:sections, :found) = await twoFieldsets(
        tester,
        before: (name) => div(
          attributes: {if (name != 'Draft') 'data-agent-secret': ''},
          [
            h2(id: namerId(name), [.text(name)]),
          ],
        ),
        fieldsetAttributes: (name) => {'aria-labelledby': namerId(name)},
        legendOf: (_) => legend([.text('Payment')]),
      );
      expect(sections, [
        ['Draft'],
        ['Payment'],
      ]);
      expect(found, isNot(contains('4242')));
    },
  );
}
