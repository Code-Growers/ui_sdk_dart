import 'disclosure_panel.dart';
import 'button_element.dart';
import 'fieldset_state.dart';
import 'input_source.dart';
export 'check_controls.dart';
import 'primitive.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'package:universal_web/web.dart' as web;

class SdkToggle extends StatefulComponent {
  const SdkToggle({
    super.key,
    this.pressed,
    this.onChanged,
    required this.child,
    this.id,
    this.tag = 'button',
    this.attributes = const {},
    this.defaultPressed = false,
    this.disabled,
    this.focusableWhenDisabled = false,
    this.controller,
    this.onChange,
  });
  final String? id;
  final String tag;
  final Map<String, String> attributes;
  final bool? pressed, disabled;
  final bool defaultPressed, focusableWhenDisabled;
  final void Function(bool)? onChanged;
  final void Function(ValueChange<bool, PressReason>)? onChange;
  final ToggleController? controller;
  final Component child;
  @override
  State<SdkToggle> createState() => _Toggle();
}

class _Toggle extends State<SdkToggle> with FieldsetState<SdkToggle> {
  @override
  web.HTMLElement? get fieldsetControl => element.node.currentNode;
  final element = ButtonElementBinding();
  @override
  Component build(BuildContext context) {
    final w = component;
    return SdkPrimitive(
      definition: togglePrimitive,
      options: ToggleOptions(
        pressed: w.pressed,
        defaultPressed: w.defaultPressed,
        disabled:
            fieldsetDisabled ||
            (w.disabled ??
                (w.pressed != null &&
                    w.onChanged == null &&
                    w.onChange == null)),
        controller: w.controller,
        onFocus: () => element.node.currentNode?.focus(),
        onChange: (event) {
          w.onChange?.call(event);
          if (!event.cancelled) w.onChanged?.call(event.value);
        },
      ),
      builder: (instance) {
        final root = instance.parts.root.resolve(null);
        return element.render(
          tag: w.tag,
          id: w.id,
          disabled: root.disabled,
          focusableWhenDisabled: w.focusableWhenDisabled,
          activate: root.press,
          child: w.child,
          attributes: {
            ...w.attributes,
            'data-slot': 'toggle',
            'aria-pressed': root.pressed.toString(),
            if (root.pressed) 'data-pressed': '',
          },
        );
      },
    );
  }
}

class SdkCollapsible extends StatefulComponent {
  const SdkCollapsible({
    super.key,
    required this.id,
    this.expanded,
    this.onChanged,
    this.onOpenChangeComplete,
    this.defaultOpen = false,
    this.disabled,
    this.controller,
    this.onChange,
    this.keepMounted = false,
    this.hiddenUntilFound = false,
    required this.trigger,
    required this.content,
  });
  final String id;
  final bool hiddenUntilFound;
  final bool? expanded, disabled;
  final bool defaultOpen, keepMounted;
  final void Function(bool)? onChanged, onOpenChangeComplete;
  final void Function(CollapsibleChange)? onChange;
  final CollapsibleController? controller;
  final Component trigger, content;
  @override
  State<SdkCollapsible> createState() => _Collapsible();
}

class _Collapsible extends State<SdkCollapsible>
    with FieldsetState<SdkCollapsible> {
  @override
  web.HTMLElement? get fieldsetControl => node.currentNode;
  final node = GlobalNodeKey<web.HTMLElement>();
  final input = InputSource();
  @override
  void initState() {
    super.initState();
    if (kIsWeb) input.attach();
  }

  @override
  void dispose() {
    if (kIsWeb) input.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    return SdkPrimitive(
      definition: collapsiblePrimitive,
      options: CollapsibleOptions(
        open: w.expanded,
        defaultOpen: w.defaultOpen,
        disabled: fieldsetDisabled || (w.disabled ?? false),
        controller: w.controller,
        onOpenChangeComplete: w.onOpenChangeComplete,
        onFocus: () => node.currentNode?.focus(),
        onChange: (change) {
          w.onChange?.call(change);
          if (!change.cancelled) w.onChanged?.call(change.value);
        },
      ),
      builder: (instance) {
        final root = instance.parts.root.resolve(null);
        final trigger = instance.parts.trigger.resolve(null);
        final panel = instance.parts.panel.resolve(
          CollapsiblePanelProps(
            keepMounted: w.keepMounted,
            hiddenUntilFound: w.hiddenUntilFound,
          ),
        );
        final attrs = {
          if (root.open) 'data-open': '' else 'data-closed': '',
          if (root.disabled) 'data-disabled': '',
        };
        return div(
          attributes: {...attrs, 'data-slot': 'collapsible'},
          [
            DisclosurePanel(
              id: w.id,
              slot: 'collapsible-panel',
              animateOnToggle: true,
              open: panel.open,
              opening: panel.opening,
              keepMounted: w.keepMounted,
              hiddenUntilFound: w.hiddenUntilFound,
              attributes: {if (root.disabled) 'data-disabled': ''},
              onComplete: instance.api.settled,
              focusTrigger: () => node.currentNode?.focus(
                web.FocusOptions(preventScroll: true),
              ),
              onReveal: (event) =>
                  InputSource.run(event, () => panel.reveal(event)),
              triggerBuilder: (present) => Component.element(
                tag: 'button',
                key: node,
                attributes: {
                  'type': 'button',
                  ...attrs,
                  'data-slot': 'collapsible-trigger',
                  'aria-expanded': '${trigger.open}',
                  if (present) 'aria-controls': w.id,
                  if (root.disabled) 'aria-disabled': 'true',
                },
                events: {
                  'click': (event) {
                    if (trigger.disabled) {
                      event.preventDefault();
                      return;
                    }
                    final el = node.currentNode;
                    if (el != null && el.ownerDocument?.activeElement != el) {
                      el.focus(
                        web.FocusOptions(
                          preventScroll: true,
                          focusVisible: false,
                        ),
                      );
                    }
                    InputSource.run(event, () => trigger.press(event));
                  },
                },
                children: [w.trigger],
              ),
              builder: () => w.content,
            ),
          ],
        );
      },
    );
  }
}
