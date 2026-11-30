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
