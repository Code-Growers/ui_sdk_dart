import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream button.test.ts cases once listed as N/A. Upstream's
/// console.debug and development console.warn are debug-build prints in Dart.
List<String> _printed(void Function() body) {
  final lines = <String>[];
  runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      print: (_, _, _, line) => lines.add(line),
    ),
  );
  return lines;
}

Future<List<String>> _printedAsync(Future<void> Function() body) async {
  final lines = <String>[];
  await runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      print: (_, _, _, line) => lines.add(line),
    ),
  );
  return lines;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  PrimitiveInstance<SdkButtonOptions, bool, ButtonApi, ButtonParts> create(
    SdkButtonOptions options,
  ) {
    final instance = buttonPrimitive.create(options);
    addTearDown(instance.dispose);
    return instance;
  }

  test('debug logs the pending and error changes a press makes', () async {
    final lines = await _printedAsync(() async {
      final instance = create(
        SdkButtonOptions(
          id: 'b',
          debug: true,
          action: () => Future<void>.error(Exception('Offline')),
        ),
      );
      unawaited(instance.api.press());
      await _settle();
    });
    expect(lines.where((l) => l.startsWith('[ui-sdk]')), [
      contains('button#b pending: true (action'),
      contains('button#b pending: false (action'),
      contains('button#b error: Exception: Offline (action'),
    ]);
  });

  test('without debug, a press logs nothing', () async {
    final lines = await _printedAsync(() async {
      unawaited(
        create(SdkButtonOptions(id: 'b', action: () async {})).api.press(),
      );
      await _settle();
    });
    expect(lines, isEmpty);
  });

  test(
    'a failed action warns with the error in development, thrown or rejected',
    () async {
      final thrown = StateError('boom');
      final rejected = Exception('Offline');
      final lines = await _printedAsync(() async {
        unawaited(
          create(SdkButtonOptions(action: () => throw thrown)).api.press(),
        );
        unawaited(
          create(
            SdkButtonOptions(action: () => Future<void>.error(rejected)),
          ).api.press(),
        );
        await _settle();
      });
      expect(lines, [
        allOf(contains('an action failed'), contains('$thrown')),
        allOf(contains('an action failed'), contains('$rejected')),
      ]);
    },
  );

  test('a successful action warns nothing', () async {
    final lines = await _printedAsync(() async {
      unawaited(create(SdkButtonOptions(action: () async {})).api.press());
      await _settle();
    });
    expect(lines, isEmpty);
    expect(_printed(() {}), isEmpty);
  });
}
