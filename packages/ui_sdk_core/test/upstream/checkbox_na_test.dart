import 'dart:async';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream checkbox.test.ts and forms.test.ts checkbox-group cases
/// once listed as N/A. Upstream's console output is a debug-build print here.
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

void main() {
  test("logs under its own name, not a checkbox's", () {
    final lines = _printed(() {
      final group = checkboxGroupPrimitive.create(
        const SdkCheckboxGroupOptions.declarative(id: 'g', debug: true),
      );
      addTearDown(group.dispose);
      group.api.setValue(['a']);
    });
    expect(
      lines.first,
      contains('[ui-sdk] checkbox-group#g value: a (imperative'),
    );
  });

  test(
    'two checkboxes that share a value, like two without one, warn in development',
    () {
      for (final value in ['on', '']) {
        final group = checkboxGroupPrimitive.create(
          const SdkCheckboxGroupOptions.declarative(),
        );
        addTearDown(group.dispose);
        void join() {
          final box = checkboxPrimitive.create(
            SdkCheckboxOptions.declarative(group: group.api, value: value),
          );
          addTearDown(box.dispose);
        }

        expect(_printed(join), isEmpty);
        final second = _printed(join);
        expect(second, hasLength(1));
        expect(second.single, contains('share the value "$value"'));
      }
    },
  );
}
