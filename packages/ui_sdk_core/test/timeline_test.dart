import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  const items = [
    TimelineItem('a', 'Alpha'),
    TimelineItem('b', 'Beta', status: TimelineStatus.current),
  ];
  test('current step is preferred and reorder preserves focus by value', () {
    final c = TimelineController(items, horizontal: true);
    expect(c.active, 'b');
    expect(c.key('b', 'ArrowLeft', rtl: true), isTrue);
    expect(c.active, 'a');
    c.replaceItems(items.reversed);
    expect(c.active, 'a');
    c.replaceItems([items.last]);
    expect(c.active, 'b');
    expect(c.focus('missing'), isFalse);
  });
  test(
    'feed paging works inside controls, without wrapping or stealing modified keys',
    () {
      final c = TimelineController(items, feed: true);
      expect(c.key('b', 'PageDown', insideControl: true), isFalse);
      expect(c.key('b', 'ArrowUp', insideControl: true), isFalse);
      expect(c.key('b', 'PageUp', modified: true), isFalse);
      expect(c.key('b', 'PageUp', insideControl: true), isTrue);
      expect(c.active, 'a');
    },
  );
}
