import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'pause settings re-evaluate active reasons without restarting a countdown',
    () {
      fakeAsync((clock) {
        final queue = Toaster();
        final region = ToastRegionController(
          queue,
          now: () => clock.elapsed,
          pauseOnHover: false,
          pauseOnWindowBlur: false,
        )..attach();
        final id = queue.show('Saved', duration: const Duration(seconds: 3));
        region.pause('hover');
        region.pause('window');
        clock.elapse(const Duration(seconds: 2));
        region.updatePauses(hover: false, windowBlur: true);
        clock.elapse(const Duration(seconds: 5));
        expect(queue.entry(id), isNotNull);
        region.pause('page');
        region.updatePauses(hover: false, windowBlur: false);
        clock.elapse(const Duration(seconds: 5));
        expect(queue.entry(id), isNotNull);
        region.resume('page');
        clock.elapse(const Duration(seconds: 1));
        expect(queue.entry(id), isNull);
        region.dispose();
      });
    },
  );
  test(
    'an explicit close part dismisses a toast protected from swipe and Escape',
    () {
      final queue = Toaster();
      final id = queue.show('Saved', dismissible: false);
      final instance = toastRegionPrimitive.create(
        SdkToastRegionOptions(toaster: queue),
      );
      addTearDown(instance.dispose);
      expect(queue.dismiss(id, reason: ToastDismissReason.escapeKey), false);
      expect(queue.dismiss(id, reason: ToastDismissReason.swipe), false);
      instance.parts.close.resolve(id).press();
      expect(queue.entries, isEmpty);
    },
  );
  test('a closed select re-reads the label for a saved value', () {
    var label = 'Loading';
    final options = SdkSelectOptions.declarative(
      id: 'team',
      items: const [],
      value: const ['a'],
      valueToLabel: (_) => label,
    );
    final instance = selectPrimitive.create(options);
    addTearDown(instance.dispose);
    expect(instance.api.controller.selectedOptions.single.label, 'Loading');
    label = 'Accounting';
    instance.updateOptions(options);
    expect(instance.api.controller.selectedOptions.single.label, 'Accounting');
  });
  test('pinned select-all actions do not shift visible item indices', () {
    final indices = <int>[];
    final c = SelectController(
      const [SelectOption('a', 'A'), SelectOption('b', 'B')],
      multiple: true,
      selectAllLabel: 'All',
      onHighlight: (_, index) => indices.add(index),
    )..open();
    c.highlight('b');
    c.highlight(c.listRows.first.value);
    expect(indices.reversed.take(2), [-1, 1]);
  });
  test(
    'carousel snap margins expand individual slides, leaving groups alone',
    () {
      List<CarouselPage> layout(CarouselAlign align, int perPage) =>
          carouselPages(
            [(start: 100.0, size: 100.0), (start: 200.0, size: 100.0)],
            viewport: 160,
            maxScroll: 300,
            perPage: perPage,
            align: align,
            margins: [(start: 12.0, end: 4.0), (start: 0.0, end: 0.0)],
          );
      expect(layout(CarouselAlign.start, 1).first.position, 88);
      expect(layout(CarouselAlign.center, 1).first.position, 66);
      expect(layout(CarouselAlign.end, 1).first.position, 44);
      expect(layout(CarouselAlign.start, 2).first.position, 100);
    },
  );

  test(
    'hover expansion and window blur can be independent of timer pauses',
    () {
      final region = ToastRegionController(
        Toaster(),
        pauseOnHover: false,
        pauseOnWindowBlur: false,
      );
      addTearDown(region.dispose);
      region.pause('hover');
      region.pause('window');
      expect(region.expanded, true);
      expect(region.paused, false);
      region.updatePauses(hover: true, windowBlur: false);
      expect(region.paused, true);
      region.resume('hover');
      expect(region.paused, false);
      region.pause('focus');
      expect(region.paused, true);
    },
  );
  test('a default plain text trigger insertion consumes one space', () {
    final editor = TokenInputController();
    final c = TriggerMenuController(editor, const [
      TriggerDefinition('@', items: [SelectOption('ada', 'Ada')]),
    ], plainText: true);
    addTearDown(c.dispose);
    editor.insert([const TokenText('@a text')]);
    editor.select(2, 2);
    expect(c.choose('ada'), true);
    expect(editor.label, '@Ada text');
  });
  test('fuzzy ranges retain the whole supplementary character', () {
    expect(matchRanges('a x😀', 'a😀', TextMatchMode.fuzzy), [
      (start: 0, end: 1),
      (start: 3, end: 5),
    ]);
  });
  test('accordion actions resolve labels and detect refused changes', () async {
    final c = AccordionController(['a'], controlled: true);
    final actions = c.observationActions(
      choices: () => [AgentItem('a', 'Address')],
    );
    expect(await actions['open']!(['Address']), false);
    c.syncValue(['a']);
    expect(await actions['open']!(['Address']), true);
    expect(await actions['close']!(['Address']), false);
  });
  test('black still has a vivid hue spectrum', () {
    final c = ColorPickerController();
    expect(c.channelSpectrum(PickerChannel.hue), contains('hsl(120 100% 50%)'));
    expect(c.channelSpectrum(PickerChannel.alpha), isNull);
  });
  test('a one-pixel reverse scroll at a rounded end keeps following', () {
    final c = ScrollAreaController(stickToEnd: true);
    void scroll(double offset) => c.measure(
      const ScrollAreaMetrics(),
      ScrollAreaMetrics(offset: offset, content: 400, viewport: 100),
      scrolled: true,
    );
    scroll(300);
    scroll(299);
    expect(c.sticking, true);
  });
}
