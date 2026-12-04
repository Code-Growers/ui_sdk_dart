import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'authored parts share one tab stop in rendered order and follow their group',
    () async {
      final instance = toolbarPrimitive.create(
        const SdkToolbarOptions.declarative(
          orientation: ToolbarOrientation.vertical,
        ),
      );
      final api = instance.api;
      final focused = <String>[];
      var order = <String>['find', 'bold', 'docs', 'clear'];
      api.bindItemOrder(() => order);
      api.bindFocusHandler(focused.add);
      var stateChanges = 0;
      instance.context.addListener(() => stateChanges++);

      MountedPrimitivePart mount(
        String slot,
        Map<String, Object?> props, {
        bool groupDisabled = false,
      }) => instance.mountPart(slot)
        ..update(const {}, props, {
          if (groupDisabled) 'group': {'disabled': true},
        });
      final bold = mount('button', {'id': 'bold'});
      mount('link', {'id': 'docs'}, groupDisabled: true);
      mount('input', {'id': 'find'});
      mount('button', {
        'id': 'clear',
        'focusableWhenDisabled': false,
      }, groupDisabled: true);
      final unnamed = mount('button', {});

      // Before the parts sync, the first enabled part built holds the stop.
      final parts = instance.parts;
      expect(parts.button.resolve('bold').tabStop, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(api.controller.items.map((item) => item.value).take(4), [
        'find',
        'bold',
        'docs',
        'clear',
      ]);
      expect(api.controller.items.last.value, startsWith('ui-toolbar-button-'));
      expect(parts.input.resolve('find').tabStop, isTrue);
      expect(parts.button.resolve('bold').tabStop, isFalse);
      expect(parts.root.resolve(null), (
        orientation: ToolbarOrientation.vertical,
        disabled: false,
      ));
      expect(
        parts.separator.resolve(null).orientation,
        ToolbarOrientation.horizontal,
      );
      final docs = parts.link.resolve('docs');
      expect((docs.disabled, docs.focusable), (true, true));
      final clear = parts.button.resolve('clear');
      expect((clear.disabled, clear.focusable), (true, false));

      parts.input.resolve('find').didFocus();
      expect(parts.input.resolve('find').navigate('ArrowRight'), isFalse);
      expect(parts.input.resolve('find').navigate('ArrowDown'), isTrue);
      expect(focused, ['bold']);
      expect(parts.button.resolve('bold').tabStop, isTrue);
      expect(stateChanges, greaterThan(0));
      expect(parts.button.resolve('bold').navigate('ArrowDown'), isTrue);
      // The disabled group's link stays reachable. Its opted-out button does not.
      expect(parts.link.resolve('docs').navigate('ArrowDown'), isTrue);
      expect(focused, ['bold', 'docs', unnamedId(api)]);
      expect(parts.button.resolve('bold').navigate('End'), isTrue);

      order = ['bold', 'find', 'docs', 'clear'];
      api.focus('docs');
      expect(focused.last, 'docs');
      expect(parts.link.resolve('docs').navigate('Home'), isTrue);
      expect(focused.last, 'bold');

      bold.dispose();
      unnamed.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(api.controller.items.map((item) => item.value), [
        'find',
        'docs',
        'clear',
      ]);
      expect(parts.input.resolve('find').tabStop, isTrue);
      instance.dispose();
      expect(api.controller.items, isEmpty);
    },
  );

  test(
    'a supplied controller keeps its settings and disables every part',
    () async {
      final controller = ToolbarController([], loop: false);
      var options = SdkToolbarOptions(controller: controller);
      final instance = toolbarPrimitive.create(options);
      instance.mountPart('button').update(const {}, {'id': 'a'}, const {});
      instance.mountPart('button').update(const {}, {'id': 'b'}, const {});
      await Future<void>.delayed(Duration.zero);
      final parts = instance.parts;
      parts.button.resolve('a').didFocus();
      expect(parts.button.resolve('a').navigate('ArrowLeft'), isTrue);
      expect(controller.active, 'a');
      expect(parts.button.resolve('a').navigate('ArrowRight'), isTrue);
      expect(controller.active, 'b');
      expect(parts.button.resolve('b').navigate('ArrowRight'), isTrue);
      expect(controller.active, 'b');
      options = SdkToolbarOptions(controller: controller, disabled: true);
      instance.updateOptions(options);
      expect(parts.root.resolve(null).disabled, isTrue);
      expect(parts.button.resolve('a').disabled, isTrue);
      expect(parts.button.resolve('a').focusable, isTrue);
      expect(parts.group.resolve(false).disabled, isTrue);
      instance.dispose();
      expect(controller.hasListeners, isFalse);
      expect(controller.items, isEmpty);
    },
  );

  test(
    'joined buttons take stops and focus through their own callback',
    () async {
      final instance = toolbarPrimitive.create(
        const SdkToolbarOptions.declarative(),
      );
      final api = instance.api;
      final rendered = <String>[], joined = <String>[];
      var order = <String>['bold', 'toggle', 'clear'];
      api.bindItemOrder(() => order);
      api.bindFocusHandler(rendered.add);
      instance.mountPart('button').update(const {}, {'id': 'bold'}, const {});
      instance.mountPart('button').update(const {}, {'id': 'clear'}, const {});
      api.join('toggle', focus: () => joined.add('toggle'), disabled: true);
      expect(api.joinedIds, ['toggle']);
      expect(
        () => api.join('bold', focus: () {}),
        throwsArgumentError,
        reason: 'An authored part keeps its id.',
      );
      await Future<void>.delayed(Duration.zero);
      expect(api.controller.items.map((item) => item.value), [
        'bold',
        'toggle',
        'clear',
      ]);
      final buttons = instance.parts.button;
      final toggle = buttons.resolve('toggle');
      expect((toggle.disabled, toggle.focusable), (true, true));

      expect(buttons.resolve('bold').navigate('ArrowRight'), isTrue);
      expect(joined, ['toggle']);
      expect(rendered, isEmpty);
      expect(buttons.resolve('toggle').tabStop, isTrue);
      api.join('toggle', focus: () => joined.add('again'));
      await Future<void>.delayed(Duration.zero);
      expect(buttons.resolve('toggle').disabled, isFalse);
      expect(buttons.resolve('toggle').navigate('ArrowRight'), isTrue);
      expect(rendered, ['clear']);
      api.focus('toggle');
      expect(joined, ['toggle', 'again']);

      order = ['bold', 'clear'];
      api.leave('toggle');
      await Future<void>.delayed(Duration.zero);
      expect(api.joinedIds, isEmpty);
      expect(api.controller.items.map((item) => item.value), ['bold', 'clear']);
      instance.dispose();
    },
  );
}

String unnamedId(ToolbarApi api) => api.controller.items
    .map((item) => item.value)
    .firstWhere((id) => id.startsWith('ui-toolbar-button-'));
