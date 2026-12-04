import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('individual requests precede a single controlled transaction', () {
    var refuse = true;
    final seen = <String>[];
    late final AccordionController c;
    c = AccordionController(
      ['a', 'b'],
      initial: ['a'],
      controlled: true,
      onItemChange: (key, e) {
        seen.add('$key=${e.value}');
        c.syncValue(['b']);
        expect(c.value, ['a']);
        if (key == 'b' && refuse) e.cancel();
      },
      onChange: (e) => seen.add(e.value.join()),
    );
    expect(c.open('b'), false);
    expect(seen, ['a=false', 'b=true']);
    expect(c.value, ['a']);
    seen.clear();
    refuse = false;
    expect(c.open('b'), true);
    expect(seen, ['a=false', 'b=true', 'b']);
    expect(c.value, ['b']);
  });
  test(
    'disabled triggers leave item controllers and find in page available',
    () {
      for (final groupDisabled in [false, true]) {
        final accordion = AccordionController(
          ['item'],
          disabled: groupDisabled,
          disabledItems: groupDisabled ? {} : {'item'},
        );
        expect(accordion.canToggle('item'), isFalse);
        expect(
          accordion.open('item', reason: AccordionReason.findInPage),
          isTrue,
        );
        expect(accordion.toggle('item'), isTrue);
        expect(accordion.open('item'), isTrue);
        expect(accordion.close('item'), isTrue);
        expect(accordion.open('missing'), isFalse);
      }
      final locked = AccordionController(
        ['item'],
        initial: ['item'],
        disabled: true,
        collapsible: false,
      );
      expect(locked.close('item'), isFalse);
      expect(locked.toggle('item'), isFalse);
    },
  );
  test(
    'item and group callbacks receive the same input on direct and bulk changes',
    () {
      final events = <Object?>[];
      final sources = <ChangeSource>[];
      final reasons = <AccordionReason>[];
      final event = Object();
      final c = AccordionController(
        ['a', 'b'],
        multiple: true,
        onItemChange: (_, change) {
          events.add(change.event);
          sources.add(change.source);
          reasons.add(change.reason);
        },
        onChange: (change) {
          expect(change.source, currentChangeSource);
          events.add(change.event);
          sources.add(change.source);
          reasons.add(change.reason);
        },
      );
      withChangeSource(
        ChangeSource.keyboard,
        () => c.openAll(reason: AccordionReason.triggerPress, event: event),
      );
      expect(events, [event, event, event]);
      expect(sources, List.filled(3, ChangeSource.keyboard));
      expect(reasons, List.filled(3, AccordionReason.triggerPress));
      withChangeSource(ChangeSource.keyboard, () => c.close('a', event: event));
      expect(sources.last, ChangeSource.programmatic);
      withChangeSource(ChangeSource.agent, () => c.closeAll());
      expect(sources.last, ChangeSource.agent);
      expect(events.last, isNull);
      expect(c.value, isEmpty);
    },
  );
  test(
    'controlled search opening is per item and expires after an ignored request',
    () async {
      bool veto = false;
      final c = AccordionController(
        ['a', 'b'],
        multiple: true,
        controlled: true,
        onChange: (change) {
          if (veto) change.cancel();
        },
      );
      expect(c.opening('a'), PanelOpening.mount);
      c.open('a', reason: AccordionReason.findInPage);
      c.syncValue([]);
      c.syncValue(['a']);
      expect(c.opening('a'), PanelOpening.instant);
      c.syncValue(['a', 'b']);
      expect(c.opening('b'), PanelOpening.animate);
      expect(c.opening('a'), PanelOpening.instant);
      c.settled('a', true);
      expect(c.opening('a'), PanelOpening.mount);
      c.syncValue([]);
      veto = true;
      expect(c.open('b', reason: AccordionReason.findInPage), isFalse);
      c.syncValue(['b']);
      expect(c.opening('b'), PanelOpening.animate);
      c.syncValue([]);
      veto = false;
      c.open('a', reason: AccordionReason.findInPage);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      c.syncValue(['a']);
      expect(c.opening('a'), PanelOpening.animate);
    },
  );
  test('single expansion can require a section to stay open', () {
    final c = AccordionController(['one', 'two'], collapsible: false);
    expect(c.open('one'), isTrue);
    expect(c.close('one'), isFalse);
    c.toggle('two');
    expect(c.value, ['two']);
    expect(c.openAll(), isFalse);
  });
  test(
    'expand all skips disabled items and cancellations leave state untouched',
    () {
      var veto = false;
      final c = AccordionController(
        ['one', 'two', 'three'],
        disabledItems: {'two'},
        multiple: true,
        onChange: (change) {
          if (veto) change.cancel();
        },
      );
      var renders = 0;
      c.addListener(() => renders++);
      expect(c.openAll(), isTrue);
      expect(c.value, ['one', 'three']);
      veto = true;
      expect(c.closeAll(), isFalse);
      expect(renders, 1);
      veto = false;
      expect(c.closeAll(), isTrue);
      expect(c.value, isEmpty);
    },
  );
}
