// Checks a rendered widget against its WAI-ARIA pattern, the way a keyboard
// and screen reader user would meet it: roles, states and references first,
// then the pattern's keys, pressed from the focused element. Every problem
// is collected and thrown in one error.
import 'package:universal_web/web.dart' as web;

import 'pattern_context.dart';
import 'pattern_controls.dart' as controls;
import 'pattern_lists.dart' as lists;
import 'pattern_popups.dart' as popups;

/// The WAI-ARIA Authoring Practices patterns [checkPattern] checks, by their
/// APG names, in the order its error lists them.
const checkPatternNames = [
  'listbox',
  'menu',
  'menubar',
  'tabs',
  'radio-group',
  'toolbar',
  'tree',
  'dialog',
  'alertdialog',
  'disclosure',
  'accordion',
  'combobox',
  'slider',
  'switch',
  'checkbox',
];

const _checks = <String, Future<void> Function(PatternContext)>{
  'listbox': lists.listbox,
  'menu': popups.menu,
  'menubar': lists.menubar,
  'tabs': lists.tabs,
  'radio-group': lists.radioGroup,
  'toolbar': lists.toolbar,
  'tree': lists.tree,
  'dialog': popups.dialog,
  'alertdialog': popups.alertdialog,
  'disclosure': controls.disclosure,
  'accordion': controls.accordion,
  'combobox': popups.combobox,
  'slider': controls.slider,
  'switch': controls.switchPattern,
  'checkbox': controls.checkbox,
};

/// What [checkPattern] throws: every problem it found, or a pattern it
/// doesn't support.
class CheckPatternError extends Error {
  CheckPatternError(this.message);

  /// The whole message, like upstream's error message.
  final String message;

  @override
  String toString() => message;
}

/// Checks a rendered widget against its WAI-ARIA pattern, and throws one
/// [CheckPatternError] that lists every problem, each with its element and
/// rule, or completes when there are none. `root` is the widget's element or
/// one around it; a popup's trigger finds a popup rendered elsewhere. Open a
/// menu or a dialog before checking it.
///
/// It checks roles, required states, names and id references, one tab stop
/// per composite, then drives the pattern's keys from the focused element:
/// arrows (by `aria-orientation`, swapped right to left), Home and End,
/// typeahead, Escape, Enter and Space. After every key, focus must not fall
/// to the body or land in `aria-hidden` or `inert` content. It puts focus and
/// state back where it can; a menu check presses Enter on an item, which runs
/// its action.
///
/// Keys are real `KeyboardEvent`s dispatched on the focused element. Since
/// a browser gives events sent from script no default action, it also does
/// what a browser would: Tab moves focus in tab order, Enter and Space click
/// buttons, and arrows move native radios and range inputs.
///
/// `pattern` is one of [checkPatternNames].
Future<void> checkPattern(web.Element root, String pattern) async {
  final check = _checks[pattern];
  if (check == null) {
    throw CheckPatternError(
      'checkPattern doesn\'t support "$pattern" yet. It supports ${checkPatternNames.join(', ')}.',
    );
  }
  final context = PatternContext(root);
  context.checkReferences();
  try {
    await check(context);
  } on Stopped {
    // Stopped pressing keys; the problems say why.
  }
  final problems = context.problems.toList();
  if (problems.isEmpty) return;
  final count = '${problems.length} problem${problems.length == 1 ? '' : 's'}';
  throw CheckPatternError(
    'checkPattern found $count with the $pattern pattern:\n'
    '${problems.map((problem) => '- $problem').join('\n')}',
  );
}
