import 'dart:async';
import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test('pending actions suppress repeats and recover from failure', () async {
    final action = ButtonAction();
    final operation = Completer<void>();
    final states = <bool>[];
    void changed() => states.add(action.pending);
    final run = action.press(() => operation.future, changed: changed);
    expect(action.pending, isTrue);
    await action.press(() => fail('duplicate'), changed: changed);
    operation.completeError(StateError('failed'));
    await run;
    expect(action.error, isStateError);
    expect(states, [true, false]);
    await action.press(() {}, changed: changed);
    expect(action.error, isNull);
    expect(states, [true, false, false]);
  });
}
