/// A DOM testing kit for widgets rendered in a browser: [checkPattern]
/// checks one against its WAI-ARIA Authoring Practices pattern, and
/// [pressKeys], [clickElement] and [settle] drive it the way a person does.
///
/// Import it from browser tests only; it isn't part of
/// `package:ui_sdk_jaspr/ui_sdk_jaspr.dart`.
library;

export 'src/testing/aria.dart' show DanglingReference, danglingReferences;
export 'src/testing/check_pattern.dart';
export 'src/testing/input.dart' show clickElement, pressKeys, settle;
export 'src/testing/pattern_context.dart' show popupOf, triggerOf;
