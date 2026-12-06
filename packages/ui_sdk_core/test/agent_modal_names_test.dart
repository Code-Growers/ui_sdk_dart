import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream react agent-modal-names.test.tsx: while an open modal
/// covers the page, a step's name means what a person can reach. The page
/// behind is a table of Buttons with their rows' text, which the modal makes
/// inert through the placement hook a renderer sets.
void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  List<String> people(int count, [String domain = 'example.com']) => [
    for (var at = 0; at < count; at++) 'person$at@$domain',
  ];

  // A Button the way a renderer binds one, and how often it was pressed.
  List<int> mountButton(
    String text, {
    String? row,
    bool Function()? inert,
    String? confirm,
  }) {
    final presses = <int>[];
    final binding = ButtonObservationBinding()
      ..surroundingInert = inert
      ..surroundingRow = row == null ? null : () => row;
    binding.bind(
      registry,
      label: text,
      available: () => true,
      press: () {
        presses.add(1);
        return true;
      },
      read: () => const {},
      confirm: confirm,
    );
    addTearDown(binding.dispose);
    return presses;
  }

  List<int> mountPeople(
    List<String> emails,
    String action, {
    bool Function()? inert,
  }) => [
    for (final email in emails)
      ...mountButton(action, row: email, inert: inert),
  ];

  // Rows of Delete and Archive under an open confirm dialog with its own
  // Delete, which needs a person.
  ({List<List<int>> rows, List<int> delete}) mountWithDialog() {
    bool inert() => true;
    final rows = [
      for (final email in people(30))
        mountButton('Delete', row: email, inert: inert),
      for (final email in people(3, 'example.org'))
        mountButton('Archive', row: email, inert: inert),
    ];
    final dialog = dialogPrimitive.create(
      const SdkDialogOptions.declarative(id: 'confirm', defaultOpen: true),
      observer: registry,
      label: 'Delete person0@example.com?',
    );
    addTearDown(dialog.dispose);
    mountButton('Cancel');
    final delete = mountButton('Delete', confirm: 'Deletes the user');
    return (rows: rows, delete: delete);
  }

  test("a button's name in an open modal dialog means the dialog's button, not "
      'the ones behind it', () async {
    final (:rows, :delete) = mountWithDialog();
    final outcome = await registry.act([AgentStep('Delete', 'press')]);
    expect(outcome.message, startsWith('Needs a person: "Deletes the user"'));
    expect(delete, isEmpty);
    expect(rows.expand((presses) => presses), isEmpty);
  });

  test('a name only the page behind an open modal dialog holds fails with what '
      'is open, not the rows', () async {
    final (:rows, delete: _) = mountWithDialog();
    final outcome = await registry.act([AgentStep('Archive', 'press')]);
    expect(outcome.status, AgentStatus.covered);
    expect(
      outcome.message,
      matches(
        RegExp(
          r'^"Archive" is behind Delete person0@example\.com\? \(c\d+\), '
          r'which is open\. Finish that or close it first\.',
        ),
      ),
    );
    expect(outcome.message, isNot(contains('person1@example.org')));
    expect(rows.expand((presses) => presses), isEmpty);
  });

  test(
    'a name that fits many components lists 30 of them and counts the rest',
    () async {
      final presses = mountPeople(people(40), 'Archive');
      final outcome = await registry.act([AgentStep('Archive', 'press')]);
      expect(outcome.status, AgentStatus.ambiguous);
      expect(
        outcome.message,
        matches(
          RegExp(
            r'^"Archive" names 40 components: .*person29@example\.com\), '
            r'and 10 more\. Use a ref',
          ),
        ),
      );
      expect(outcome.message, isNot(contains('person30@example.com')));
      expect(presses, isEmpty);
    },
  );

  test("a press whose name fits a Button and the open popup it's in uses the "
      'Button', () async {
    final popover = popoverPrimitive.create(
      const SdkPopoverOptions.declarative(id: 'remove', defaultOpen: true),
      observer: registry,
      label: 'Remove Jane Doe?',
    );
    addTearDown(popover.dispose);
    var listed = 0;
    popover.renderedButtons = () => [
      AgentButton('Remove', press: () => listed++),
    ];
    final presses = mountButton('Remove');
    final outcome = await registry.act([AgentStep('Remove', 'press')]);
    expect(outcome.ok, isTrue, reason: outcome.message);
    expect(presses, [1]);
    expect(listed, 0);
  });
}
