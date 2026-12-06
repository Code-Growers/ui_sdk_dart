import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Ports of upstream token-input-model.test.ts cases once listed as N/A.
void main() {
  test('options given as a getter apply when they change after creation', () {
    UndoStackOptions? options;
    final stack = UndoStack<int>(
      0,
      options: () =>
          options ??
          (limit: 100, groupDelay: const Duration(milliseconds: 500)),
    );
    options = (limit: 1, groupDelay: const Duration(milliseconds: 500));
    stack.record(1);
    stack.record(2);
    expect(stack.undo(), 1);
    expect(stack.canUndo, isFalse);
  });
}
