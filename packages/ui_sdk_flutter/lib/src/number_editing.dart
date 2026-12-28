import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart' show NumberInputController;

/// Drops the group separators from a number editor that gains focus, unless
/// it's being edited. The selection and caret stay on the same digits.
void removeNumberGroups(
  TextEditingController editor,
  NumberInputController owner,
) {
  final value = editor.value, grouped = value.text;
  if (owner.editing || grouped != owner.text) return;
  final ungrouped = owner.displayUngrouped(owner.value);
  // Where each offset of the grouped text lands in the ungrouped one.
  final offsets = [0];
  for (final unit in grouped.codeUnits) {
    final kept = offsets.last;
    offsets.add(
      kept < ungrouped.length && unit == ungrouped.codeUnitAt(kept)
          ? kept + 1
          : kept,
    );
  }
  if (grouped == ungrouped || offsets.last != ungrouped.length) return;
  final selection = value.selection;
  editor.value = TextEditingValue(
    text: ungrouped,
    selection: selection.isValid
        ? selection.copyWith(
            baseOffset: offsets[selection.baseOffset],
            extentOffset: offsets[selection.extentOffset],
          )
        : selection,
  );
}
