import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'timeline items register, rove focus and describe their status',
    () async {
      final instance = timelinePrimitive.create(const SdkTimelineOptions());
      addTearDown(instance.dispose);
      final focused = <String>[];
      instance.api.bindFocusHandler(focused.add);
      final parts = instance.parts;
      for (final (value, status) in [
        ('a', 'complete'),
        ('b', 'current'),
        ('c', 'upcoming'),
      ]) {
        instance.mountPart('item').update(const {}, {
          'value': value,
          'status': status,
        }, const {});
      }
      await Future<void>.delayed(Duration.zero);
      expect(
        instance.context.state,
        'b',
        reason: 'The current item is active.',
      );
      var b = parts.item.resolve(const TimelineItemProps('b'));
      expect(
        (b.position, b.count, b.status, b.active),
        (2, 3, TimelineStatus.current, true),
      );
      expect(parts.connector.resolve('c').last, isTrue);

      expect(b.key('ArrowDown'), isTrue);
      expect(focused, ['c']);
      final c = parts.item.resolve(const TimelineItemProps('c'));
      expect(c.key('ArrowDown'), isTrue, reason: 'It loops.');
      expect(focused.last, 'a');
      expect(c.key('PageDown'), isFalse, reason: 'Only feeds page.');
      parts.item.resolve(const TimelineItemProps('b')).focused();
      expect(instance.context.state, 'b');

      instance.updateOptions(const SdkTimelineOptions(feed: true, loop: false));
      b = parts.item.resolve(const TimelineItemProps('b'));
      expect(b.key('PageDown'), isTrue);
      expect(focused.last, 'c');
    },
  );
}
