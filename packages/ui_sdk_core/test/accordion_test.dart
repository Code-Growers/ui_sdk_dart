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
