import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' as web;

import 'disclosure_panel.dart' show hasElementMotion, waitForElementMotion;

class ChoiceIndicator extends StatefulComponent {
  const ChoiceIndicator({
    required this.slot,
    required this.checked,
    this.mixed = false,
    this.disabled = false,
    this.child,
  });
  final String slot;
  final bool checked, mixed, disabled;
  final Component? child;
  @override
  State<ChoiceIndicator> createState() => _ChoiceIndicatorState();
}

class _ChoiceIndicatorState extends State<ChoiceIndicator> {
  final node = GlobalNodeKey<web.HTMLElement>();
  Component? leaving;
  int revision = 0;
  @override
  void didUpdateComponent(ChoiceIndicator old) {
    super.didUpdateComponent(old);
    if (component.child != null) {
      leaving = null;
      revision++;
      return;
    }
    if (!kIsWeb || old.child == null) return;
    final element = node.currentNode;
    if (element == null) return;
    element
      ..removeAttribute('data-checked')
      ..removeAttribute('data-indeterminate')
      ..setAttribute('data-unchecked', '');
    if (!hasElementMotion(element)) return;
    leaving = old.child;
    final version = ++revision;
    waitForElementMotion(element).then((_) {
      if (mounted && version == revision) setState(() => leaving = null);
    });
  }

  @override
  Component build(BuildContext context) {
    final visual = component.child ?? leaving;
    if (visual == null) return Component.fragment([]);
    return span(
      key: node,
      attributes: {
        'aria-hidden': 'true',
        'data-slot': component.slot,
        if (component.disabled) 'data-disabled': '',
        if (component.checked) 'data-checked': '',
        if (component.mixed) 'data-indeterminate': '',
        if (!component.checked && !component.mixed) 'data-unchecked': '',
      },
      [visual],
    );
  }
}
