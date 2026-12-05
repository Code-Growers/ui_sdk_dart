import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream trigger-menu-parts-unbind.test.ts cases.
/// Rows and empty parts the view renders hold the menu open only while
/// they're bound.
void main() {
  Future<void> tick() => Future<void>.delayed(Duration.zero);

  ({
    TokenInputController editor,
    void Function() Function(String slot) part,
    bool Function() open,
  })
  setup() {
    final editor = TokenInputController();
    final instance = triggerMenuPrimitive.create(
      SdkTriggerMenuOptions.declarative(
        id: 'menu',
        editor: editor,
        triggers: const [TriggerDefinition('@'), TriggerDefinition('/')],
      ),
    );
    addTearDown(instance.dispose);
    void Function() part(String slot) {
      final mounted = instance.mountPart(slot)
        ..update(const {}, const {}, const {});
      return mounted.dispose;
    }

    return (
      editor: editor,
      part: part,
      open: () => instance.api.controller.open,
    );
  }

  void type(TokenInputController editor, String text) =>
      editor.insert([TokenText(text)]);

  test('an empty part that unmounts stops holding the menu open', () async {
    final (:editor, :part, :open) = setup();
    final removeEmpty = part('empty');
    await tick();
    type(editor, '@zzz');
    await tick();
    expect(open(), isTrue);
    removeEmpty();
    await tick();
    expect(open(), isFalse);
    type(editor, ' /nomatch');
    await tick();
    expect(open(), isFalse);
  });

  test('the menu closes when its last row unmounts', () async {
    final (:editor, :part, :open) = setup();
    final removeRow = part('item');
    await tick();
    type(editor, '@a');
    await tick();
    expect(open(), isTrue);
    removeRow();
    await tick();
    expect(open(), isFalse);
  });

  test(
    'an empty part that rebinds in the same commit keeps the menu open',
    () async {
      final (:editor, :part, :open) = setup();
      final removeEmpty = part('empty');
      await tick();
      type(editor, '@zzz');
      await tick();
      removeEmpty();
      part('empty');
      await tick();
      expect(open(), isTrue);
    },
  );

  test(
    'an empty part that mounts as the last row unmounts keeps the menu open',
    () async {
      final (:editor, :part, :open) = setup();
      final removeRow = part('item');
      await tick();
      type(editor, '@a');
      await tick();
      removeRow();
      part('empty');
      await tick();
      expect(open(), isTrue);
    },
  );
}
