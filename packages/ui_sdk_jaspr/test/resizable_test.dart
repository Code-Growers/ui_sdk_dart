import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testComponents(
    'unmeasured panels keep absolute CSS sizes and named handle associations',
    (tester) async {
      tester.pumpComponent(
        SdkResizable(
          id: 'editor',
          controller: ResizableController(const [
            ResizablePanel('sidebar', initial: PanelSize.rem(15)),
            ResizablePanel('canvas'),
          ]),
          handleId: (_) => 'split',
          panelBuilder: (panel) => Component.text(panel.id),
        ),
      );
      final attrs = [
        for (final el in find.tag('div').evaluate().cast<DomElement>())
          {
            'id': (el.renderObject as TestRenderElement).id,
            ...?(el.renderObject as TestRenderElement).attributes,
          },
      ];
      final panes = attrs
          .where((a) => a['data-slot'] == 'resizable-panel')
          .toList();
      expect(
        panes.first['style'],
        matches(RegExp(r'flex:0 1 15(?:\.0)?rem(?:;|$)')),
      );
      expect(panes.last['style'], contains('1 1 0px'));
      final handle = attrs.singleWhere((a) => a['role'] == 'separator');
      expect(handle['id'], 'split');
      expect(handle['aria-controls'], panes.first['id']);
    },
  );
}
