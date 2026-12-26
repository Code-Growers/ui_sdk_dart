@TestOn('browser')
library;

// Ports of upstream agent.security.spec.ts and react
// agent-modal-names.test.tsx cases: while an open modal dialog covers the
// page, a step's name means what a person can reach.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' show Component;
import 'package:jaspr_test/client_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

List<String> _people(int count, [String domain = 'example.com']) => [
  for (var at = 0; at < count; at++) 'person$at@$domain',
];

Component _rows(List<String> emails, String action, void Function() press) =>
    table([
      tbody([
        for (final email in emails)
          tr([
            td([.text(email)]),
            td([SdkButton(action: press, builder: (_) => .text(action))]),
          ]),
      ]),
    ]);

void main() {
  // Rows of Delete and Archive behind an open confirm dialog with its own
  // Delete, which needs a person.
  Future<({ObservationRegistry registry, List<String> pressed})> mount(
    ClientTester tester,
  ) async {
    final registry = ObservationRegistry();
    final pressed = <String>[];
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div([
          _rows(_people(30), 'Delete', () => pressed.add('row')),
          _rows(_people(3, 'example.org'), 'Archive', () => pressed.add('row')),
          SdkDialog<void, void>(
            id: 'confirm',
            title: 'Delete person0@example.com?',
            controller: DialogController<void, void>(initialOpen: true),
            content: (_) => SdkButton(
              confirm: 'Deletes the user',
              action: () => pressed.add('dialog'),
              builder: (_) => .text('Delete'),
            ),
          ),
        ]),
      ),
    );
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return (registry: registry, pressed: pressed);
  }

  // A live status region keeps the page on explicit inert; without one the
  // browser's own modal covers it.
  for (final announces in [false, true]) {
    group(announces ? 'with a live region' : 'without a live region', () {
      setUp(() {
        if (!announces) return;
        final status = web.document.createElement('p')
          ..setAttribute('role', 'status');
        web.document.body!.append(status);
        addTearDown(() => status.remove());
      });

      testClient(
        "a button's name in an open modal dialog means the dialog's button, "
        'not the ones behind it',
        (tester) async {
          final (:registry, :pressed) = await mount(tester);
          final outcome = await registry.act([AgentStep('Delete', 'press')]);
          expect(
            outcome.message,
            startsWith('Needs a person: "Deletes the user"'),
          );
          expect(pressed, isEmpty);
        },
      );

      testClient(
        'a name only the page behind an open modal dialog holds fails with '
        'what is open, not the rows',
        (tester) async {
          final (:registry, :pressed) = await mount(tester);
          final outcome = await registry.act([AgentStep('Archive', 'press')]);
          expect(outcome.status, AgentStatus.covered);
          expect(
            outcome.message,
            matches(
              RegExp(
                r'^"Archive" is behind Delete person0@example\.com\? '
                r'\(c\d+\), which is open\.',
              ),
            ),
          );
          expect(outcome.message, isNot(contains('person1@example.org')));
          expect(pressed, isEmpty);
        },
      );
    });
  }

  testClient("an agent can't use the controls in the title of a dialog that a "
      'modal covers', (tester) async {
    final status = web.document.createElement('p')
      ..setAttribute('role', 'status');
    web.document.body!.append(status);
    addTearDown(() => status.remove());

    final registry = ObservationRegistry();
    final pressed = <String>[];
    final view = ToggleGroupController(
      const [ToggleItem('list', 'List'), ToggleItem('grid', 'Grid')],
      initial: ['list'],
    );
    final confirm = DialogController<void, void>();
    tester.pumpComponent(
      SdkObservationScope(
        registry: registry,
        child: div(
          attributes: {'role': 'dialog', 'aria-labelledby': 'products'},
          [
            header(id: 'products', [
              .text('Products'),
              SdkButton(
                action: () => pressed.add('Refresh'),
                builder: (_) => .text('Refresh'),
              ),
              SdkToggleGroup(id: 'view', label: 'View', controller: view),
            ]),
            SdkDialog<void, void>(
              id: 'confirm',
              title: 'Discard?',
              controller: confirm,
              content: (_) => .text('Your changes are lost.'),
            ),
          ],
        ),
      ),
    );
    await pumpEventQueue();
    Future<List<AgentStatus>> steps() async => [
      (await registry.act([AgentStep('Refresh', 'press')])).status,
      (await registry.act([
        AgentStep('View', 'setValue', [
          ['grid'],
        ]),
      ])).status,
    ];

    confirm.open();
    await pumpEventQueue();
    expect(web.document.getElementById('products')!.closest('[inert]'), isNull);
    expect(await steps(), everyElement(isNot(AgentStatus.completed)));
    expect(pressed, isEmpty);
    expect(view.value, ['list']);

    confirm.close();
    await pumpEventQueue();
    expect(await steps(), everyElement(AgentStatus.completed));
    expect(pressed, ['Refresh']);
  });
}
