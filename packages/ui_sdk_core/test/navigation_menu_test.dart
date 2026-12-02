import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'agent queries expose panel triggers and writes refuse plain links',
    () async {
      final registry = ObservationRegistry();
      const pricing = NavigationItem('pricing', 'Pricing', href: '#pricing');
      final menu = NavigationMenuController(const [
        NavigationItem(
          'products',
          'Products',
          links: [NavigationLink('billing', 'Billing', '#billing')],
        ),
        pricing,
      ]);
      menu.bindObservation(
        ValueObservationBinding<String?>(),
        registry,
        label: 'Main',
      );
      Future<AgentStatus> open(Object? target) async => (await registry.act([
        AgentStep('Main', 'setValue', [target]),
      ])).status;
      expect(registry.query(within: 'Main').single.items.map((i) => i.value), [
        'products',
      ]);
      expect(menu.setValue('pricing'), isFalse);
      for (final invalid in ['Pricing', 'pricing', 'careers', 3]) {
        expect(await open(invalid), AgentStatus.refused);
        expect(menu.value, isNull);
      }
      expect(await open('Products'), AgentStatus.completed);
      expect(await open('pricing'), AgentStatus.refused);
      expect(menu.value, 'products');
      final links = NavigationMenuController(const [pricing]);
      links.bindObservation(
        ValueObservationBinding<String?>(),
        registry,
        label: 'Links',
      );
      expect(registry.query(within: 'Links').single.items, isEmpty);
      expect(links.setValue('pricing'), isFalse);
    },
  );

  const items = [
    NavigationItem(
      'build',
      'Build',
      links: [
        NavigationLink('summary', 'Summary', '#summary'),
        NavigationLink('log', 'Log', '#log'),
      ],
    ),
    NavigationItem('skip', 'Skip', disabled: true),
    NavigationItem('tools', 'Tools'),
  ];
  test('keyboard steps clamp and Escape focuses the original disclosure', () {
    final c = NavigationMenuController(items);
    c.key('build', 'ArrowRight');
    expect(c.focusTarget, 'tools');
    c.key('tools', 'ArrowRight');
    expect(c.focusTarget, 'tools');
    c.key('build', 'ArrowDown');
    expect(c.value, 'build');
    expect(c.focusTarget, 'summary');
    c.key('summary', 'ArrowLeft', rtl: true);
    expect(c.focusTarget, 'log');
    c.key('log', 'Escape');
    expect(c.value, null);
    expect(c.focusTarget, 'build');
  });
  test('modified navigation and cancelled changes keep the panel open', () {
    final c = NavigationMenuController(
      items,
      initial: 'build',
      onChange: (change) {
        if (change.reason == NavigationReason.outside) change.cancel();
      },
    );
    c.selectLink(null, modified: true);
    expect(c.value, 'build');
    expect(c.setValue(null, reason: NavigationReason.outside), false);
    c.setValue('tools');
    expect(c.motion('tools'), 'from-end');
    expect(c.motion('build'), 'to-start');
  });
}
