import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream toast.test.ts cases once listed as N/A.
void main() {
  test('an action going pending and failing logs, like a change', () async {
    final lines = <String>[];
    await runZoned(
      () async {
        final toaster = Toaster();
        final region = toastRegionPrimitive.create(
          SdkToastRegionOptions(toaster: toaster, id: 'r', debug: true),
        );
        addTearDown(region.dispose);
        final id = toaster.show(
          'Saved',
          persistent: true,
          action: ToastAction(
            'a',
            run: () => Future<void>.error('offline'),
            dismiss: false,
          ),
        );
        await toaster.activate(id);
        await Future<void>.delayed(Duration.zero);
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => lines.add(line),
      ),
    );
    expect(lines.where((l) => l.startsWith('[ui-sdk]')), [
      contains('toast#r pending: true (action'),
      contains('toast#r pending: false (action'),
      contains('toast#r error: offline (action'),
    ]);
  });
}
