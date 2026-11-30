import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testComponents(
    'custom separator element follows updated orientation and decorative semantics',
    (tester) async {
      Component build(bool vertical, bool decorative) => SdkSeparator(
        vertical: vertical,
        decorative: decorative,
        builder: (attrs, state) => Component.element(
          tag: 'hr',
          attributes: {...attrs, 'title': state.orientation.name},
        ),
      );
      Map<String, String>? attrs() =>
          ((find.tag('hr').evaluate().single as DomElement).renderObject
                  as TestRenderElement)
              .attributes;
      tester.pumpComponent(build(false, false));
      expect(attrs()?['aria-orientation'], 'horizontal');
      tester.pumpComponent(build(true, false));
      await tester.pump();
      expect(attrs(), {
        'role': 'separator',
        'data-slot': 'separator',
        'data-orientation': 'vertical',
        'aria-orientation': 'vertical',
        'title': 'vertical',
      });
      tester.pumpComponent(build(true, true));
      await tester.pump();
      expect(attrs()?['role'], 'none');
      expect(attrs()?.containsKey('aria-orientation'), false);
      expect(attrs()?.containsKey('tabindex'), false);
    },
  );
}
