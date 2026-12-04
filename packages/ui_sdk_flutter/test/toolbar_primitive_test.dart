import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

/// An authored toolbar control wired through its typed slot.
class _Item extends StatelessWidget {
  const _Item(this.slot, this.id, {super.key, this.properties = const {}});
  final String slot;
  final String? id;
  final Map<String, Object?> properties;
  static final _keys = {
    LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
    LogicalKeyboardKey.arrowRight: 'ArrowRight',
    LogicalKeyboardKey.arrowUp: 'ArrowUp',
    LogicalKeyboardKey.arrowDown: 'ArrowDown',
    LogicalKeyboardKey.home: 'Home',
    LogicalKeyboardKey.end: 'End',
  };

  @override
  Widget build(BuildContext context) {
    final parts = toolbarPrimitive.of(context).parts;
    return SdkPrimitivePart(
      slot: slot,
      properties: {if (id != null) 'id': id, ...properties},
      builder: (props) {
        final view = (slot == 'link' ? parts.link : parts.button).resolve(
          props['id'] as String,
        );
        return Focus(
          skipTraversal: !view.tabStop,
          canRequestFocus: view.focusable,
          onFocusChange: (focused) {
            if (focused) view.didFocus();
          },
          onKeyEvent: (_, event) {
            final key = _keys[event.logicalKey];
            if (event is KeyUpEvent || key == null) {
              return KeyEventResult.ignored;
            }
            return view.navigate(
                  key,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                )
                ? KeyEventResult.handled
                : KeyEventResult.ignored;
          },
          child: Text(
            '${id ?? 'unnamed'}${view.disabled ? ' (disabled)' : ''}',
          ),
        );
      },
    );
  }
}

void main() {
  testWidgets(
    'authored toolbar parts rove in tree order and respect groups and fieldsets',
    (tester) async {
      late ToolbarApi api;
      final order = ValueNotifier(['bold', 'group', 'unnamed']);
      final disabled = ValueNotifier(false);
      final children = <String, Widget>{
        'bold': const _Item('button', 'bold', key: ValueKey('bold')),
        'group': SdkPrimitivePart(
          key: const ValueKey('group'),
          slot: 'group',
          properties: const {'disabled': true},
          builder: (_) => const Wrap(
            children: [
              _Item('link', 'docs'),
              _Item(
                'button',
                'clear',
                properties: {'focusableWhenDisabled': false},
              ),
            ],
          ),
        ),
        'unnamed': const _Item('button', null, key: ValueKey('unnamed')),
      };
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder<bool>(
            valueListenable: disabled,
            builder: (_, off, _) => SdkFieldSet(
              legend: 'Edit',
              disabled: off,
              children: [
                SdkPrimitive(
                  definition: toolbarPrimitive,
                  options: const SdkToolbarOptions.declarative(),
                  builder: (instance) {
                    api = instance.api;
                    return ValueListenableBuilder<List<String>>(
                      valueListenable: order,
                      builder: (_, keys, _) =>
                          Wrap(children: [for (final k in keys) children[k]!]),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FocusNode node(String prefix) =>
          Focus.of(tester.element(find.textContaining(prefix)));
      String? focused() => [
        'bold',
        'docs',
        'clear',
        'unnamed',
      ].where((id) => node(id).hasPrimaryFocus).firstOrNull;

      expect(find.text('docs (disabled)'), findsOneWidget);
      expect(node('clear').canRequestFocus, isFalse);
      expect(node('bold').skipTraversal, isFalse);
      expect(node('docs').skipTraversal, isTrue);
      api.focus();
      await tester.pump();
      expect(focused(), 'bold');
      final visited = <String?>[];
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        visited.add(focused());
      }
      expect(visited, ['docs', 'unnamed', 'bold']);
      api.focus('docs');
      await tester.pump();
      expect(focused(), 'docs');
      expect(node('docs').skipTraversal, isFalse);

      order.value = ['unnamed', 'bold', 'group'];
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(focused(), 'unnamed');

      disabled.value = true;
      await tester.pumpAndSettle();
      expect(find.text('bold (disabled)'), findsOneWidget);
      expect(find.text('unnamed (disabled)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      order.dispose();
      disabled.dispose();
    },
  );
}
