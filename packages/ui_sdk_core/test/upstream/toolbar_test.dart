import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of the pinned upstream toolbar.test.ts cases. Upstream checks the
/// attributes its parts render; the typed primitive exposes the state a
/// renderer maps to them.
void main() {
  PrimitiveInstance<SdkToolbarOptions, String?, ToolbarApi, ToolbarParts>
  create([
    SdkToolbarOptions options = const SdkToolbarOptions.declarative(),
  ]) {
    final instance = toolbarPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  void mount(
    PrimitiveInstance<SdkToolbarOptions, String?, ToolbarApi, ToolbarParts>
    instance,
    String slot,
    Map<String, Object?> props,
  ) => instance.mountPart(slot).update(const {}, props, const {});

  test('the root is a horizontal toolbar by default', () {
    expect(create().parts.root.resolve(null), (
      orientation: ToolbarOrientation.horizontal,
      disabled: false,
    ));
  });

  test('a new orientation or disabled option reaches the parts', () {
    final bar = create();
    mount(bar, 'button', {'id': 'a'});
    var renders = 0;
    bar.context.addListener(() => renders++);
    bar.updateOptions(
      const SdkToolbarOptions.declarative(
        orientation: ToolbarOrientation.vertical,
        disabled: true,
      ),
    );
    expect(renders, greaterThan(0));
    expect(bar.parts.root.resolve(null), (
      orientation: ToolbarOrientation.vertical,
      disabled: true,
    ));
    final a = bar.parts.button.resolve('a');
    expect((a.disabled, a.orientation), (true, ToolbarOrientation.vertical));
  });

  test('separators run across the toolbar', () {
    expect(
      create().parts.separator.resolve(null).orientation,
      ToolbarOrientation.vertical,
    );
    expect(
      create(
        const SdkToolbarOptions.declarative(
          orientation: ToolbarOrientation.vertical,
        ),
      ).parts.separator.resolve(null).orientation,
      ToolbarOrientation.horizontal,
    );
  });

  test('a disabled button stays focusable with aria-disabled', () {
    final bar = create();
    mount(bar, 'button', {'id': 'a', 'disabled': true});
    final a = bar.parts.button.resolve('a');
    expect((a.disabled, a.focusable), (true, true));
  });

  test(
    "a disabled field that keeps focus is read only, and one that doesn't is natively disabled",
    () async {
      final bar = create();
      mount(bar, 'input', {'id': 'a', 'disabled': true});
      mount(bar, 'input', {
        'id': 'b',
        'disabled': true,
        'focusableWhenDisabled': false,
      });
      await Future<void>.delayed(Duration.zero);
      final a = bar.parts.input.resolve('a'), b = bar.parts.input.resolve('b');
      expect((a.disabled, a.focusable), (true, true));
      expect((b.disabled, b.focusable, b.tabStop), (true, false, false));
    },
  );

  test(
    'a disabled group, or a disabled toolbar, disables its group and the items in it',
    () {
      expect(create().parts.group.resolve(true).disabled, isTrue);
      expect(
        create(
          const SdkToolbarOptions.declarative(disabled: true),
        ).parts.group.resolve(false).disabled,
        isTrue,
      );
      final bar = create();
      mount(bar, 'button', {'id': 'a', 'groupDisabled': true});
      mount(bar, 'link', {'id': 'l', 'groupDisabled': true});
      expect(bar.parts.button.resolve('a').disabled, isTrue);
      expect(bar.parts.link.resolve('l').disabled, isTrue);
      final off = create(const SdkToolbarOptions.declarative(disabled: true));
      mount(off, 'link', {'id': 'l'});
      expect(off.parts.link.resolve('l').disabled, isTrue);
    },
  );

  test("a link's state says whether its group or the toolbar disables it", () {
    final bar = create();
    mount(bar, 'link', {'id': 'l'});
    mount(bar, 'link', {'id': 'g', 'groupDisabled': true});
    final l = bar.parts.link.resolve('l');
    expect((l.disabled, l.orientation), (false, ToolbarOrientation.horizontal));
    expect(bar.parts.link.resolve('g').disabled, isTrue);
    final off = create(const SdkToolbarOptions.declarative(disabled: true));
    mount(off, 'link', {'id': 'l'});
    expect(off.parts.link.resolve('l').disabled, isTrue);
  });
}
