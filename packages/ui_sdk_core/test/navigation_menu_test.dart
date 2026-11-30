import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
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
