import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testComponents('closed menu markup follows the content retention option', (
    tester,
  ) async {
    final c = SdkMenuController(const [MenuEntry('draft', 'Draft')]);
    SdkMenu view(bool keep) =>
        SdkMenu(id: 'tools', label: 'Tools', controller: c, keepMounted: keep);
    tester.pumpComponent(view(false));
    expect(find.text('Draft'), findsNothing);
    tester.pumpComponent(view(true));
    await tester.pump();
    expect(find.text('Draft'), findsOneComponent);
    final panel = find
        .tag('div')
        .evaluate()
        .whereType<DomElement>()
        .map(
          (element) => (element.renderObject as TestRenderElement).attributes,
        )
        .singleWhere((attrs) => attrs?['role'] == 'menu')!;
    expect(panel.keys, containsAll(['hidden', 'inert', 'data-closed']));
    tester.pumpComponent(view(false));
    await tester.pump();
    expect(find.text('Draft'), findsNothing);
  });
}
