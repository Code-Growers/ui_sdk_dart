import 'button_element.dart';
import 'dom_observation.dart'
    show nativeAccessibleName, nativeObservationSections;
import 'dom_tree.dart' show composedClosest;
import 'primitive.dart' show SdkObservationScope;
import 'slot_checks.dart';

import 'package:universal_web/web.dart' as web;

import 'fieldset_state.dart';

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

class SdkButton extends StatefulComponent {
  const SdkButton({
    super.key,
    this.action,
    required this.builder,
    this.disabled = false,
    this.focusableWhenDisabled = false,
    this.type = ButtonType.button,
    this.tag = 'button',
    this.attributes = const {},
    this.pendingAnnouncement = 'Loading',
    this.observationLabel,
    this.offLimits = false,
    this.confirm,
    this.svg = false,
  });
  final FutureOr<void> Function()? action;
  final Component Function(ButtonAction) builder;
  final bool disabled, focusableWhenDisabled;
  final ButtonType type;
  final String tag;
  final Map<String, String> attributes;
  final String pendingAnnouncement;
  final String? observationLabel, confirm;
  final bool offLimits;

  /// Renders the button as an SVG element ([tag] like `g`) inside an `<svg>`,
  /// as upstream binds its button part to one: no HTML wrapper and no live
  /// region, which an SVG can't hold, and Enter and Space still press it.
  final bool svg;
  @override
  State<SdkButton> createState() => _ButtonState();
}

class _ButtonState extends State<SdkButton> with FieldsetState<SdkButton> {
  @override
  web.HTMLElement? get fieldsetControl => element.node.currentNode;
  final element = ButtonElementBinding();
  bool get disabled => fieldsetDisabled || component.disabled;
  final action = ButtonAction();
  final observation = ButtonObservationBinding();
  ObservationRegistry? registry;
  Future<void>? activation;
  bool agentActivation = false;
  bool focusChecked = false;

  String? accessibleLabel(web.HTMLElement? control) {
    if (component.observationLabel case final label?) return label;
    if (control == null) return null;
    return nativeAccessibleName(control);
  }

  bool get canPress {
    final control = element.node.currentNode;
    if (control == null ||
        !control.isConnected ||
        disabled ||
        action.running ||
        control.matches(':disabled') ||
        control.closest('[inert], [hidden]') != null ||
        control.getClientRects().length == 0 ||
        web.window.getComputedStyle(control).visibility != 'visible') {
      return false;
    }
    return component.action != null ||
        component.tag == 'button' && component.type != ButtonType.button ||
        component.tag == 'a' && control.hasAttribute('href');
  }

  void bindObservation() {
    if (!mounted) return;
    // Its element, so a tooltip or menu it triggers counts as one button.
    observation.ownButton = () => element.node.currentNode;
    observation.bind(
      registry,
      label: component.observationLabel,
      resolveLabel: () => accessibleLabel(element.node.currentNode),
      resolveSections: () =>
          nativeObservationSections(element.node.currentNode),
      hidden: () {
        final control = element.node.currentNode;
        return control == null ||
            composedClosest(
                  control,
                  '[data-agent-secret], [data-agent-hidden]',
                ) !=
                null ||
            accessibleLabel(control)?.isNotEmpty != true;
      },
      available: () => canPress,
      press: () async {
        final control = element.node.currentNode;
        if (!canPress || control == null) return false;
        activation = null;
        agentActivation = true;
        try {
          clickElement(control);
        } finally {
          agentActivation = false;
        }
        await activation;
        return action.error == null;
      },
      read: () => {'pending': action.pending, 'disabled': disabled},
      confirm: component.confirm,
      offLimits: component.offLimits,
    );
  }

  Timer? announcement;
  bool announced = false;
  void refresh() {
    if (!mounted) return;
    announcement?.cancel();
    announced = false;
    if (action.pending && component.pendingAnnouncement.isNotEmpty) {
      announcement = Timer(const Duration(seconds: 1), () {
        setState(() => announced = true);
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    observation.dispose();
    announcement?.cancel();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final w = component;
    registry = SdkObservationScope.of(
      context,
      placement: observation,
      anchor: () => element.node.currentNode,
    );
    if (kIsWeb && registry != null) {
      context.binding.addPostFrameCallback(bindObservation);
    } else {
      observation.dispose();
    }
    if (SdkDevtools.enabled) {
      final native = w.tag == 'button';
      final custom =
          !native && !(w.tag == 'a' && w.attributes.containsKey('href'));
      checkAppAttributes(
        'button',
        {if (custom) 'role': 'button'},
        w.attributes,
        component: 'button',
        implicitRole: native ? 'button' : null,
      );
      if (kIsWeb && !focusChecked) {
        focusChecked = true;
        context.binding.addPostFrameCallback(() {
          if (element.node.currentNode case final node?) {
            checkElementFocus(
              node,
              native ? 'native' : 'tab-stop',
              'button',
              component: 'button',
            );
          }
        });
      }
    }
    final control = element.render(
      tag: w.tag,
      type: w.type,
      disabled: disabled,
      focusableWhenDisabled: w.focusableWhenDisabled,
      pending: action.pending,
      attributes: {
        ...w.attributes,
        'data-slot': 'button',
        if (action.error != null) 'data-error': '',
      },
      activate: (_) {
        if (w.action case final run?) {
          Future<void> press() => action.press(run, changed: refresh);
          if (agentActivation) {
            activation = withChangeSource(ChangeSource.agent, press);
          } else {
            unawaited(press());
          }
        }
      },
      child: w.builder(action),
    );
    if (w.svg) return control;
    return span([
      control,
      span(
        attributes: {
          'role': 'status',
          'style': 'position:absolute;clip-path:inset(50%);width:1px;height:1px;overflow:hidden',
        },
        [if (announced) Component.text(component.pendingAnnouncement)],
      ),
    ]);
  }
}
