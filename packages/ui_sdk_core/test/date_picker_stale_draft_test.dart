import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('a draft is dropped once the value it was typed over changes', () {
    final c = DatePickerController(
      controlled: true,
      locale: 'en-US',
      initial: [DateTime.utc(2026, 10, 16)],
    );
    c.edit(0, '02/31/2026');
    c.commit(0);
    expect(c.invalid(0), true);
    c.syncValue([DateTime.utc(2026, 10, 22)]);
    expect((c.text(0), c.invalid(0)), ('10/22/2026', false));
    c.syncValue([DateTime.utc(2026, 10, 16)]);
    expect((c.text(0), c.invalid(0)), ('10/16/2026', false));
  });
}
