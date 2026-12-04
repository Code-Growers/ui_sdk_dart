import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'meter and progress expose raw unit readings and range percentages',
    (tester) async {
      const key = ValueKey('gauge');
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SdkMeter(
            key: key,
            label: 'Disk',
            value: 128,
            max: 100,
            locale: 'en',
            showValue: true,
            formatOptions: NumberInputFormat(
              style: NumberInputStyle.unit,
              unit: 'gigabyte',
            ),
          ),
        ),
      );
      expect(tester.getSemantics(find.byKey(key)).value, '128 GB');
      expect(find.text('128 GB'), findsOneWidget);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SdkProgress(
            key: key,
            label: 'Files',
            value: 2,
            min: 1,
            max: 4,
            locale: 'en',
            showValue: true,
            formatOptions: NumberInputFormat(
              style: NumberInputStyle.percent,
              maximumFractionDigits: 1,
            ),
          ),
        ),
      );
      expect(find.text('33.3%'), findsOneWidget);
      expect(tester.getSemantics(find.byKey(key)).hint, '33.3%');
    },
  );

  testWidgets(
    'meter exposes its combined name, custom formatted unit and raw value',
    (tester) async {
      const key = ValueKey('meter');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkMeter(
            key: key,
            label: 'Space',
            value: 128,
            max: 512,
            showValue: true,
            labels: const [
              GaugeLabel('disk', 'Disk'),
              GaugeLabel('used', 'used'),
            ],
            format: (r, locale) => '${r.value!.toInt()} GB',
            formattedValueLabel: (r, text) => '$text of ${r.max.toInt()} GB',
          ),
        ),
      );
      final meter = tester.getSemantics(find.byKey(key));
      expect(meter.label, 'Disk used');
      expect(meter.value, '128 GB of 512 GB');
      expect(find.text('128 GB'), findsOneWidget);
    },
  );

  testWidgets(
    'progress exposes one spoken value and updates the visible label',
    (tester) async {
      const key = ValueKey('gauge');
      Future<void> show(double? value) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkProgress(
            key: key,
            label: 'Files',
            value: value,
            max: 12,
            showLabel: true,
            showValue: true,
          ),
        ),
      );
      await show(3);
      final a = tester.getSemantics(find.byKey(key));
      expect(a.getSemanticsData().role, SemanticsRole.progressBar);
      expect(a.label, 'Files');
      expect(a.value, '25%');
      await show(null);
      expect(tester.getSemantics(find.byKey(key)).value, isEmpty);
    },
  );
}
