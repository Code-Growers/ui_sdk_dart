/// A DOM testing kit for widgets rendered in a browser: [checkPattern]
/// checks one against its WAI-ARIA Authoring Practices pattern,
/// [checkDirection] checks its arrows follow the reading direction,
/// [mountView] mounts one on its own and records what it reports and
/// announces, and [pressKeys], [clickElement], [dragElement] and [settle]
/// drive it the way a person does, with the keyboard or the mouse as the
/// source of what changes.
///
/// Import it from browser tests only; it isn't part of
/// `package:ui_sdk_jaspr/ui_sdk_jaspr.dart`.
library;

export 'src/testing/aria.dart' show DanglingReference, danglingReferences;
export 'src/testing/check_direction.dart';
export 'src/testing/check_pattern.dart';
export 'src/testing/input.dart'
    show clickElement, dragElement, pressKeys, settle;
export 'src/testing/mount.dart';
export 'src/testing/pattern_context.dart' show popupOf, triggerOf;
