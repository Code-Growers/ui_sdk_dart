import 'package:jaspr/jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testComponents(
    'progress exposes a named track, indicator and one accessible value',
    (tester) async {
      tester.pumpComponent(
        const SdkProgress(
          id: 'files',
          label: 'Files',
          value: 3,
          max: 12,
          showLabel: true,
          showValue: true,
        ),
      );
      final elements = find
          .tag('div')
          .evaluate()
          .map((e) => (e as DomElement).renderObject as TestRenderElement)
          .toList();
      final root = elements.first.attributes!;
      expect(root['aria-labelledby'], 'files-label');
      expect(root['aria-valuetext'], '25%');
      expect(
        elements.last.attributes!['style'],
        'inset-inline-start:0;width:25%',
      );
      expect(find.text('25%'), findsOneComponent);
      final value = find.tag('span').evaluate().last as DomElement;
      expect(
        (value.renderObject as TestRenderElement).attributes!['aria-hidden'],
        'true',
      );
      tester.pumpComponent(const SdkProgress(id: 'files', label: 'Files'));
      await tester.pump();
      final attrs =
          ((find.tag('div').evaluate().first as DomElement).renderObject
                  as TestRenderElement)
              .attributes!;
      expect(attrs.containsKey('aria-valuenow'), false);
      expect(attrs.containsKey('data-indeterminate'), true);
      expect(attrs.containsKey('aria-labelledby'), false);
    },
  );
  testComponents('meter formats raw values and clamps accessible readings', (
    tester,
  ) {
    tester.pumpComponent(
      SdkMeter(
        label: 'Storage',
        value: 130,
        max: 100,
        showValue: true,
        format: (r, _) => '${r.value!.round()} GB',
        valueLabel: (r) => '${r.value!.round()} gigabytes used',
      ),
    );
    final root =
        ((find.tag('div').evaluate().first as DomElement).renderObject
                as TestRenderElement)
            .attributes!;
    expect(root['role'], 'meter');
    expect(root['aria-valuenow'], '100');
    expect(root['aria-valuetext'], '130 gigabytes used');
    expect(root.containsKey('data-complete'), false);
    expect(find.text('130 GB'), findsOneComponent);
  });
}
