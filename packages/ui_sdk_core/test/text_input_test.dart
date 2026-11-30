import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('synchronous owner echoes wait for text and visibility vetoes', () {
    late PasswordController c;
    c = PasswordController(
      controlled: true,
      controlledVisibility: true,
      onChange: (change) {
        c.syncValue(change.value);
        change.cancel();
      },
      onVisibility: (change) {
        c.syncVisible(change.value);
        change.cancel();
      },
    );
    expect(c.setValue('draft'), false);
    expect(c.value, isEmpty);
    expect(c.setVisible(true), false);
    expect(c.visible, false);
  });

  test('controlled text and password visibility follow the owner', () {
    final requests = <String>[], visible = <bool>[];
    final c = PasswordController(
      initial: 'old',
      controlled: true,
      controlledVisibility: true,
      onChange: (e) => requests.add(e.value),
      onVisibility: (e) => visible.add(e.value),
    );
    c.setValue('next');
    c.setVisible(true);
    expect(c.value, 'old');
    expect(c.visible, false);
    c.syncValue('next');
    c.syncVisible(true);
    c.reset();
    expect(c.value, 'next');
    expect(c.visible, true);
    expect(requests, ['next', 'old']);
    expect(visible, [true, false]);
  });

  test('cancelled edits preserve the last accepted value', () {
    final c = InputController(
      initial: 'draft',
      onChange: (event) {
        if (event.value.contains('!')) event.cancel();
      },
    );
    expect(c.setValue('new!', reason: InputReason.input), false);
    expect(c.value, 'draft');
    expect(c.clear(), true);
    expect(c.filled, false);
    expect(c.reset(), true);
    expect(c.value, 'draft');
  });
  test('reset conceals passwords even when their value is unchanged', () {
    final c = PasswordController(initial: 'example')..setVisible(true);
    expect(c.reset(), true);
    expect(c.visible, false);
  });
}
