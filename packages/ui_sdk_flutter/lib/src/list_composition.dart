import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

bool isDeferredListEdit(TextEditingValue value) {
  final range = value.composing;
  return range.isValid &&
      !range.isCollapsed &&
      range.end <= value.text.length &&
      deferListComposition(
        range.textInside(value.text),
        android: defaultTargetPlatform == TargetPlatform.android,
      );
}
