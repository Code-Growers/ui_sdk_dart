@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:test/test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
import 'package:universal_web/web.dart' as web;

void main() {
  test('registerTools registers and unregisters act, query, and snapshot with WebMCP', () async {
    final registered = <String, JSObject>{};
    final signals = <String, web.AbortSignal>{};
    final doc = web.document as JSObject;
    final previous = doc.has('modelContext') ? doc['modelContext'] : null;

    final mockContext = JSObject();
    mockContext['registerTool'] = ((JSObject tool, JSObject options) {
      final name = (tool['name']?.dartify() ?? '') as String;
      registered[name] = tool;
      signals[name] = options['signal']! as web.AbortSignal;
      return Future<JSAny?>.value().toJS;
    }).toJS;
    doc['modelContext'] = mockContext;

    addTearDown(() {
      if (previous == null) {
        doc.delete('modelContext'.toJS);
      } else {
        doc['modelContext'] = previous;
      }
    });

    final registry = ObservationRegistry();
    var value = 'hello';
    final control = registry.attach(
      'input',
      label: 'Greeting',
      read: () => {'value': value},
      actions: () => {
        'setValue': (args) {
          value = args.single as String;
          return true;
        },
      },
    );
    addTearDown(control.detach);

    final unregister = registerTools(registry, allow: (_, _) => true);
    expect(registered.keys, containsAll(['act', 'query', 'snapshot']));

    final snapFn = registered['snapshot']!['execute']! as JSFunction;
    final snapPromise =
        snapFn.callAsFunction(null, JSObject())! as JSPromise<JSAny?>;
    final snapResult = (await snapPromise.toDart)?.dartify() as List<Object?>;
    expect(snapResult, hasLength(1));
    expect((snapResult.single! as Map)['label'], 'Greeting');

    final actFn = registered['act']!['execute']! as JSFunction;
    final actPromise =
        actFn.callAsFunction(
              null,
              {
                'steps': [
                  {
                    'ref': 'Greeting',
                    'action': 'setValue',
                    'args': ['hi there'],
                  },
                ],
              }.jsify(),
            )!
            as JSPromise<JSAny?>;
    final actResult =
        (await actPromise.toDart)?.dartify() as Map<Object?, Object?>;
    expect(actResult['ok'], isTrue);
    expect(value, 'hi there');

    expect(signals.values.every((s) => !s.aborted), isTrue);
    unregister();
    expect(signals.values.every((s) => s.aborted), isTrue);
  });
}
