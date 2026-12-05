import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream timeline.test.ts cases that have a core
/// counterpart. Attribute names belong to the renderers.
void main() {
  test('the root is a vertical list by default', () {
    final c = TimelineController(const [TimelineItem('a', 'A')]);
    expect((c.horizontal, c.feed, c.busy), (false, false, false));
    final instance = timelinePrimitive.create(const SdkTimelineOptions());
    addTearDown(instance.dispose);
    final root = instance.parts.root.resolve(null);
    expect((root.horizontal, root.feed, root.busy), (false, false, false));
  });

  test('a feed is busy only while busy is set', () {
    final instance = timelinePrimitive.create(
      const SdkTimelineOptions(feed: true),
    );
    addTearDown(instance.dispose);
    expect(instance.parts.root.resolve(null).busy, isFalse);
    instance.updateOptions(const SdkTimelineOptions(feed: true, busy: true));
    final root = instance.parts.root.resolve(null);
    expect((root.feed, root.busy), (true, true));
  });

  test('the first item holds the tab stop before items bind', () async {
    final c = TimelineController(const [
      TimelineItem('a', 'A'),
      TimelineItem('b', 'B'),
    ]);
    expect(c.active, 'a');

    final instance = timelinePrimitive.create(const SdkTimelineOptions());
    addTearDown(instance.dispose);
    for (final value in ['a', 'b']) {
      instance.mountPart('item').update(const {}, {'value': value}, const {});
    }
    await Future<void>.delayed(Duration.zero);
    expect(
      instance.parts.item.resolve(const TimelineItemProps('a')).active,
      isTrue,
    );
    expect(
      instance.parts.item.resolve(const TimelineItemProps('b')).active,
      isFalse,
    );
  });

  test("the current item says it's the current step", () {
    final instance = timelinePrimitive.create(
      SdkTimelineOptions(
        controller: TimelineController(const [
          TimelineItem('a', 'A', status: TimelineStatus.current),
        ]),
      ),
    );
    addTearDown(instance.dispose);
    final item = instance.parts.item.resolve(const TimelineItemProps('a'));
    expect(item.status, TimelineStatus.current);
    expect(instance.parts.root.resolve(null).horizontal, isFalse);
  });
}
