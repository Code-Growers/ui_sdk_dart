import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web;
import 'disclosure_panel.dart' show waitForElementMotion;

class ChoiceIndicator extends StatefulComponent {
  const ChoiceIndicator({
    required this.slot,
    required this.checked,
    this.mixed = false,
    this.child,
  });
  final String slot;
  final bool checked, mixed;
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
    if (element.getAnimations().toDart.isEmpty) return;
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
        if (component.checked) 'data-checked': '',
        if (component.mixed) 'data-indeterminate': '',
        if (!component.checked && !component.mixed) 'data-unchecked': '',
      },
      [visual],
    );
  }
}
