import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testComponents(
    'composed toolbar renders the first enabled tab stop before DOM binding',
    (tester) async {
      tester.pumpComponent(
        SdkToolbar(
          id: 'tools',
          label: 'Tools',
          controller: ToolbarController([]),
          child: div([
            const SdkToolbarMember(
              item: ToolbarItem.button('x', 'Locked', disabled: true),
            ),
            const SdkToolbarMember(item: ToolbarItem.button('a', 'First')),
            span([
              const SdkToolbarMember(item: ToolbarItem.button('b', 'Second')),
            ]),
          ]),
        ),
      );
      final stops = find
          .tag('button')
          .evaluate()
          .map(
            (el) => ((el as DomElement).renderObject as TestRenderElement)
                .attributes?['tabindex'],
          );
      expect(stops, ['-1', '0', '-1']);
    },
  );
}
