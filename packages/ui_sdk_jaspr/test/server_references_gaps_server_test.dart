@TestOn('vm')
library;

// Ports of upstream server-references.test.ts and
// server-references-everywhere.test.ts: the HTML a server sends names only
// ids its own elements have, since nothing repairs a reference before the
// page hydrates.
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

const references = [
  'aria-labelledby',
  'aria-describedby',
  'aria-controls',
  'aria-activedescendant',
  'aria-owns',
  'aria-details',
  'aria-errormessage',
  'for',
];

// Each case, with what the author may leave out, like a label or a description.
final cases = <String, Component Function()>{
  'progress': () =>
      const SdkProgress(id: 'p', label: 'Storage', value: 40, showLabel: true),
  'progress without label': () =>
      const SdkProgress(id: 'p', label: 'Storage', value: 40),
  'meter': () =>
      const SdkMeter(id: 'm', label: 'Storage', value: 40, showLabel: true),
  'meter without label': () =>
      const SdkMeter(id: 'm', label: 'Storage', value: 40),
  'timeline': () => SdkTimeline(
    id: 't',
    label: 'Activity',
    controller: TimelineController(const [
      TimelineItem('a', 'Deployed', time: 'Today', description: 'To prod'),
    ]),
  ),
  'timeline without description': () => SdkTimeline(
    id: 't',
    label: 'Activity',
    controller: TimelineController(const [TimelineItem('a', 'Deployed')]),
  ),
  'collapsible': () => SdkCollapsible(
    id: 'c',
    defaultOpen: true,
    trigger: .text('Details'),
    content: .text('Panel'),
  ),
  'closed collapsible': () => SdkCollapsible(
    id: 'c',
    trigger: .text('Details'),
    content: .text('Panel'),
  ),
  'checkbox': () => SdkCheckbox(
    id: 'x',
    controller: CheckboxController(),
    child: .text('Terms'),
  ),
  'listbox': () => SdkListbox(
    id: 'l',
    label: 'Members',
    controller: ListboxController(const [SelectOption('v', 'Member email')]),
  ),
  'input': () => SdkInput(id: 'i', controller: InputController()),
  'slider': () => SdkSlider(
    id: 's',
    controller: SliderController(),
    thumbLabel: (_) => 'Volume',
  ),
};

Future<dynamic> serverDocument(ServerTester tester, Component component) async {
  tester.pumpComponent(div(id: 'server', [component]));
  return (await tester.request('/')).document!;
}

// The references written on parts that name no element in the HTML, and the ids
// written twice.
({List<String> dangling, List<String> twice}) problems(dynamic document) {
  final ids = <String>[
    for (final el in document.querySelectorAll('[id]')) el.attributes['id']!,
  ];
  final dangling = <String>[
    for (final el in document.querySelectorAll('#server *'))
      for (final attribute in references)
        for (final id in (el.attributes[attribute] ?? '').split(RegExp(r'\s+')))
          if (id.isNotEmpty && !ids.contains(id))
            '${el.attributes['data-slot'] ?? el.localName} $attribute=$id',
  ];
  final twice = [
    for (final (index, id) in ids.indexed)
      if (ids.indexOf(id) != index) id,
  ];
  return (dangling: dangling, twice: twice);
}

void main() {
  for (final MapEntry(key: name, value: build) in cases.entries) {
    testServer('$name: every reference names an element', (tester) async {
      final document = await serverDocument(tester, build());
      expect(document.querySelectorAll('#server *'), isNotEmpty);
      final found = problems(document);
      expect(found.dangling, isEmpty);
      expect(found.twice, isEmpty);
    });
  }

  testServer('no part is named or described by a part that was left out', (
    tester,
  ) async {
    for (final name in cases.keys.where(
      (name) => name.contains('without') || name.startsWith('closed'),
    )) {
      expect(
        problems(await serverDocument(tester, cases[name]!())).dangling,
        isEmpty,
        reason: name,
      );
    }
  });

  group('server-references', () {
    testServer("a %s is named by its label in the server's HTML", (
      tester,
    ) async {
      for (final (component, role) in [
        (cases['progress']!, 'progressbar'),
        (cases['meter']!, 'meter'),
      ]) {
        final document = await serverDocument(tester, component());
        final label = document.querySelector('[data-slot\$="-label"]');
        expect(
          document
              .querySelector('[role="$role"]')
              .attributes['aria-labelledby'],
          label.attributes['id'],
        );
      }
    });

    testServer('a %s without a label points at none', (tester) async {
      for (final name in ['progress without label', 'meter without label']) {
        final document = await serverDocument(tester, cases[name]!());
        expect(
          document.querySelector('[data-slot]').attributes['aria-labelledby'],
          isNull,
          reason: name,
        );
        expect(
          document.querySelector('[data-slot]').attributes['aria-label'],
          'Storage',
        );
      }
    });

    testServer("a timeline item is named by its title in the server's HTML", (
      tester,
    ) async {
      final document = await serverDocument(tester, cases['timeline']!());
      final title = document.querySelector('[data-slot="timeline-title"]');
      expect(
        document
            .querySelector('[role="listitem"]')
            .attributes['aria-labelledby'],
        title.attributes['id'],
      );
    });

    testServer(
      "a command's search field controls its list in the server's HTML",
      (tester) async {
        final document = await serverDocument(
          tester,
          SdkCommand(
            id: 'palette',
            label: 'Search commands',
            controller: CommandController(const [
              CommandItem('new', 'New file'),
            ]),
          ),
        );
        final list = document.querySelector('[role="listbox"]');
        expect(list.attributes['id'], isNotNull);
        expect(
          document.querySelector('input').attributes['aria-controls'],
          list.attributes['id'],
        );
      },
    );

    testServer(
      "an open collapsible's trigger controls its panel in the server's HTML",
      (tester) async {
        final document = await serverDocument(tester, cases['collapsible']!());
        final panel = document.querySelector('[data-slot="collapsible-panel"]');
        expect(
          document.querySelector('button').attributes['aria-controls'],
          panel.attributes['id'],
        );
      },
    );
  });
}
