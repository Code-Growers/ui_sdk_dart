import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('restoring all slider thumbs is atomic, snapped and cancellable', () {
    final requests = <SliderChange>[], commits = <SliderChange>[];
    final c = SliderController(
      initial: [10, 20],
      step: .5,
      onChange: (e) {
        requests.add(e);
        if (e.value.length != 2) e.cancel();
      },
      onCommit: commits.add,
    );
    expect(c.restoreFormValue('55.4/2.1'), true);
    expect(c.formValue, '2/55.5');
    expect(requests.single.reason, SliderReason.restore);
    for (final invalid in ['', '8/', '/8', '8/x', '8/NaN', 'Infinity/1']) {
      expect(c.restoreFormValue(invalid), false);
    }
    expect(requests.length, 1);
    expect(c.restoreFormValue('5'), false);
    expect(c.values, [2, 55.5]);
    expect(commits, isEmpty);
  });

  test('a new reset default is copied and leaves the current thumbs alone', () {
    final writes = <SliderChange>[];
    late SliderController c;
    c = SliderController(
      initial: [20, 40],
      controlled: true,
      onChange: (event) {
        writes.add(event);
        c.syncValues(event.value);
      },
    );
    final next = [130.0, 12.25];
    c.setDefault(next);
    next[0] = 45;
    expect(c.values, [20, 40]);
    expect(c.defaultValues, [12.25, 100]);
    expect(() => c.setDefault([]), throwsArgumentError);
    expect(() => c.setDefault([double.nan]), throwsArgumentError);
    expect(writes, isEmpty);
    expect(c.reset(), true);
    expect(c.values, [12.25, 100]);
    expect(writes.single.reason, SliderReason.reset);
  });

  test(
    'slider number formats honor currency, locale and explicit precision',
    () {
      final c = SliderController(step: .0001);
      const dollars = NumberInputFormat(
        style: NumberInputStyle.currency,
        currency: 'USD',
        useGrouping: false,
      );
      const percent = NumberInputFormat(style: NumberInputStyle.percent);
      const rounded = NumberInputFormat(
        style: NumberInputStyle.percent,
        maximumFractionDigits: 0,
      );
      expect(
        c.formatValue(1234.5, locale: 'en', formatOptions: dollars),
        r'$1234.50',
      );
      expect(
        c.formatValue(.1234, locale: 'en', formatOptions: percent),
        '12.34%',
      );
      expect(
        c.formatValue(.1234, locale: 'de', formatOptions: percent),
        contains('12,34'),
      );
      expect(c.formatValue(.1234, locale: 'en', formatOptions: rounded), '12%');
      expect(c.formatValue(.1234, locale: 'en'), '0.1234');
      expect(c.formatValue(double.nan), '');
    },
  );

  test('only an accepted thumb change takes stacking priority', () {
    var veto = true;
    final c = SliderController(
      controlled: true,
      initial: [40, 50],
      onChange: (event) {
        if (veto) event.cancel();
      },
    );
    var notifications = 0;
    c.addListener(() => notifications++);
    c.key(1, SliderKey.right);
    expect(c.lastChangedThumb, isNull);
    veto = false;
    c.key(1, SliderKey.right);
    expect(c.lastChangedThumb, 1);
    expect(c.values, [40, 50]);
    expect(notifications, 1);
    c.syncValues([40]);
    expect(c.lastChangedThumb, isNull);
  });

  test('a deferred drag commit captures the value at the end of the drag', () {
    final commits = <SliderChange>[];
    final c = SliderController(initial: [20], onCommit: commits.add);
    final drag = SliderDrag(c, 60);
    late void Function() deliver;
    drag.finish(scheduleCommit: (notify) => deliver = notify);
    c.syncValues([80]);
    drag.update(90);
    drag.finish();
    expect(commits, isEmpty);
    deliver();
    expect(commits.single.value, [60]);
    expect(c.values, [80]);
  });

  test('setValues snaps and spaces the proposed range in one change', () {
    final changes = <SliderChange>[];
    final c = SliderController(
      initial: [13, 37],
      step: 5,
      max: 98,
      minStepsBetweenThumbs: 2,
      onChange: changes.add,
    );
    expect(c.setValues([120, 20, 20]), isTrue);
    expect(c.values, [10, 20, 95]);
    expect(changes.single.value, [10, 20, 95]);
    expect(changes.single.reason, SliderReason.imperative);
    expect(changes.single.thumb, isNull);
    expect(c.setValues([120, 20, 20]), isFalse);
    expect(changes, hasLength(1));
    expect(c.reset(), isTrue);
    expect(c.values, [13, 37]);
    expect(changes.last.reason, SliderReason.reset);
  });

  test(
    'grabbing the edge of a thumb preserves its value and pointer offset',
    () {
      final c = SliderController(initial: [40, 50]);
      final drag = SliderDrag(c, 47, thumb: 0);
      expect(drag.focusedIndex, 0);
      expect(c.values, [40, 50]);
      drag.update(51);
      expect(c.values, [44, 50]);
      drag.cancel();
      expect(c.values, [40, 50]);
      final stacked = SliderController(initial: [50, 50]);
      final left = SliderDrag(stacked, 56, thumb: 1)..update(54);
      expect((left.focusedIndex, stacked.valueAt(0)), (0, 48));
      left.finish();
    },
  );

  test(
    'cancel restores the controlled thumb with the drag reason and no commit',
    () {
      final writes = <SliderChange>[], commits = <SliderChange>[];
      late SliderController c;
      c = SliderController(
        initial: [40, 40],
        controlled: true,
        onChange: (event) {
          writes.add(event);
          c.syncValues(event.value);
        },
        onCommit: commits.add,
      );
      final drag = SliderDrag(c, 40);
      expect(drag.focusedIndex, 0);
      drag.update(60);
      drag.cancel();
      drag.update(80);
      drag.finish();
      expect(c.values, [40, 40]);
      expect(writes.map((e) => (e.reason, e.thumb)), [
        (SliderReason.drag, 1),
        (SliderReason.drag, 1),
      ]);
      expect(commits, isEmpty);
    },
  );

  test('owner acknowledgements wait for the request to be accepted', () {
    var veto = true;
    late final SliderController c;
    c = SliderController(
      initial: [10],
      controlled: true,
      onChange: (event) {
        c.syncValues(event.value);
        expect(c.values, [10]);
        if (veto) event.cancel();
      },
    );
    var notifications = 0;
    c.addListener(() => notifications++);
    expect(c.key(0, SliderKey.right), isFalse);
    expect(c.values, [10]);
    expect(notifications, 0);
    veto = false;
    expect(c.key(0, SliderKey.right), isTrue);
    expect(c.values, [11]);
    expect(notifications, 1);
  });
  test(
    'controlled values retain external precision, step directionally and commit net movement',
    () {
      final proposals = <SliderChange>[], commits = <SliderChange>[];
      final c = SliderController(
        controlled: true,
        step: 5,
        initial: [13],
        onChange: proposals.add,
        onCommit: commits.add,
      );
      expect(c.valueAt(0), 13);
      c.key(0, SliderKey.left);
      expect(proposals.last.value, [10]);
      c.key(0, SliderKey.right);
      expect(proposals.last.value, [15]);
      expect(c.values, [13]);
      // A commit reports the value just asked for, which renders later.
      SliderDrag(c, 25).finish();
      expect(commits.single.value, [25]);
      commits.clear();
      c.syncValues([90, 32]);
      expect(c.values, [32, 90]);
      expect(c.formatValue(1500, locale: 'en'), '1,500');
      expect(c.formatValue(1500, locale: 'zz-ZZ'), '1,500');
      final u = SliderController(initial: [10], onCommit: commits.add);
      final drag = SliderDrag(u, 20);
      drag.update(10);
      drag.finish();
      expect(commits, isEmpty);
    },
  );
  test('fractional steps, nonaligned end, constraints and veto', () {
    final c = SliderController(
      min: 0.1,
      max: 1.15,
      step: 0.1,
      minStepsBetweenThumbs: 2,
      initial: [0.9, 0.3],
      onChange: (e) {
        if (e.value.first == 0.4) e.cancel();
      },
    );
    expect(c.values, [0.3, 0.9]);
    expect(c.key(0, SliderKey.right), isFalse);
    c.key(0, SliderKey.end);
    expect(c.values, [0.7, 0.9]);
    c.key(1, SliderKey.end);
    expect(c.values, [0.7, 1.1]);
    c.key(1, SliderKey.right, rtl: true);
    expect(c.values, [0.7, 1.0]);
    c.reset();
    expect(c.values, [0.3, 0.9]);
  });
  test('overlapping thumbs choose by first movement and commit only once', () {
    final events = <SliderChange>[];
    final c = SliderController(initial: [50, 50], onCommit: events.add);
    final drag = SliderDrag(c, 50);
    expect(drag.index, isNull);
    drag.update(65);
    drag.update(70);
    drag.finish();
    drag.finish();
    expect(c.values, [50, 70]);
    expect(events.single.thumb, 1);
    expect(events.single.reason, SliderReason.drag);
  });
}
