import 'popup_back.dart';
import 'controller_form_field.dart';
import 'host_privacy.dart';
import 'primitive.dart' show SdkObservationScope;
import 'shortcuts.dart';
import 'popup_layout.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'calendar.dart';
import 'control.dart';

/// A date field that opens a calendar in a popup.
class SdkDatePicker extends StatefulWidget {
  const SdkDatePicker({
    super.key,
    required this.label,
    required this.controller,
    this.observe = true,
    this.labels,
    this.monthSelectLabel,
    this.yearSelectLabel,
    this.presets = const [],
    String? triggerLabel,
    this.endLabel = 'End date',
    this.clearLabel = 'Clear',
    this.invalidMessage = 'Invalid date',
    this.onSaved,
    this.onOpenChangeComplete,
    this.presentation = PopupPresentation.popover,
    this.side = PopupSide.bottom,
    this.gap = 4,
    this.arrow,
    this.arrowPadding = 6,
    this.returnFocus = true,
    this.keepMounted = false,
    this.finalFocus,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.align = PopupAlign.start,
  }) : _triggerLabel = triggerLabel;
  final String label, endLabel, clearLabel, invalidMessage;
  final FormFieldSetter<List<DateTime>>? onSaved;
  final String? _triggerLabel;
  String get triggerLabel => _triggerLabel ?? controller.defaultTriggerLabel;
  final List<DatePickerPreset> presets;
  final String? monthSelectLabel, yearSelectLabel;
  final PopupPresentation presentation;
  final ValueChanged<bool>? onOpenChangeComplete;
  final PopupSide side;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final Widget? arrow;

  /// Whether the SDK restores focus after dismissal.
  final bool returnFocus;

  /// Keep the calendar mounted and hidden between openings.
  final bool keepMounted;
  final FocusNode? finalFocus;
  final PopupAlign align;

  /// Registers the picker for agent observation. A typed primitive that hosts
  /// the picker observes it instead.
  final bool observe;
  final DatePickerController controller;
  final CalendarLabels? labels;
  @override
  State<SdkDatePicker> createState() => _PickerState();
}

class _PickerState extends State<SdkDatePicker> {
  final observation = ValueObservationBinding<List<String>>();
  final anchor = LayerLink(),
      portal = ChoiceOverlayController(),
      trigger = FocusNode(),
      popup = FocusScopeNode(
        traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      );
  double drag = 0;
  bool sheetActive = false;
  final editors = <TextEditingController>[], nodes = <FocusNode>[];
  DatePickerController get c => widget.controller;
  bool resetting = false;
  final returnPath = PopupReturnPath();
  final formKey = GlobalKey<FormFieldState<List<DateTime>>>();
  void attach() {
    c.addListener(refresh);
    for (var i = 0; i < c.fields; i++) {
      editors.add(TextEditingController(text: c.text(i)));
      final node = FocusNode(canRequestFocus: !c.calendar.disabled);
      nodes.add(node);
      node.addListener(() {
        if (!node.hasFocus) c.commit(i);
      });
    }
    syncOverlay();
  }

  void detach(DatePickerController old) {
    old.removeListener(refresh);
    for (final n in nodes) {
      n.dispose();
    }
    nodes.clear();
    for (final e in editors) {
      e.dispose();
    }
    editors.clear();
  }

  int disclosureRevision = 0;
  void completeDisclosure(bool open) {
    final revision = ++disclosureRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && disclosureRevision == revision && c.isOpen == open) {
        widget.onOpenChangeComplete?.call(open);
      }
    });
  }

  void syncOverlay() {
    if (!portal.sync(c.isOpen, keepMounted: widget.keepMounted)) return;
    if (c.isOpen) {
      PopupFocusOrder.opened();
      returnPath.open(
        preferBefore: c.lastOpenReason == DatePopupReason.imperative,
      );
      returnPath.bind(popup);
      returnPath.remember(trigger);
      if (trigger.parent == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && c.isOpen) returnPath.remember(trigger);
        });
      }
      sheetActive = popupPresentsAsSheet(context, widget.presentation);
      if (sheetActive) noteModalOpening();
      completeDisclosure(true);
    } else {
      final hadFocus = popup.hasFocus;
      returnPath.close();
      completeDisclosure(false);
      final reason = c.lastOpenReason;
      if (!hadFocus ||
          (!sheetActive && reason == DatePopupReason.outsidePress) ||
          reason == DatePopupReason.focusOut) {
        return;
      }
      void restore() {
        if (!widget.returnFocus) return;
        returnPopupFocus(
          [widget.finalFocus],
          path: returnPath,
          exclude: popup,
          fallback: trigger,
        );
      }

      if (reason == DatePopupReason.imperative) {
        final owner = c,
            revision = disclosureRevision,
            order = PopupFocusOrder.current;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              owner == c &&
              revision == disclosureRevision &&
              !c.isOpen &&
              order == PopupFocusOrder.current) {
            restore();
          }
        });
      } else {
        restore();
      }
    }
  }

  void refresh() {
    for (var i = 0; i < c.fields; i++) {
      final e = editors[i], text = c.text(i);
      if (e.text != text) {
        e.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
    syncOverlay();
    if (!resetting) formKey.currentState?.didChange(c.value);
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    attach();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    c.calendar.setInheritedLocale(
      Localizations.maybeLocaleOf(context)?.toLanguageTag(),
    );
  }

  @override
  void didUpdateWidget(SdkDatePicker old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      detach(old.controller);
      c.calendar.setInheritedLocale(
        Localizations.maybeLocaleOf(context)?.toLanguageTag(),
      );
      attach();
    } else if (old.keepMounted != widget.keepMounted) {
      syncOverlay();
    }
  }

  @override
  void dispose() {
    if (c.isOpen && widget.returnFocus) {
      returnPath.restoreOnUnmount(widget.finalFocus);
    }
    returnPath.close();
    observation.dispose();
    detach(c);
    trigger.dispose();
    popup.dispose();
    super.dispose();
  }

  void toggle() => c.toggle();
  Widget field(int i) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(i == 0 ? widget.label : widget.endLabel),
      Semantics(
        label: i == 0 ? widget.label : widget.endLabel,
        hint: c.textFormat.placeholder,
        enabled: !c.calendar.disabled,
        child: SizedBox(
          width: 160,
          child: CallbackShortcuts(
            bindings: {
              if (!c.isOpen && !c.calendar.disabled)
                const SingleActivator(
                  LogicalKeyboardKey.arrowDown,
                  alt: true,
                ): () => withChangeSource(
                  ChangeSource.keyboard,
                  () => c.setOpen(true),
                ),
            },
            child: EditableText(
              controller: editors[i],
              focusNode: nodes[i],
              style: DefaultTextStyle.of(context).style,
              cursorColor: const Color(0xff222222),
              backgroundCursorColor: const Color(0xff888888),
              readOnly: c.calendar.readOnly || c.calendar.disabled,
              keyboardType: TextInputType.datetime,
              onChanged: (s) => c.edit(i, s),
              onSubmitted: (_) => c.commit(i),
            ),
          ),
        ),
      ),
      if (c.invalid(i))
        Semantics(liveRegion: true, child: Text(widget.invalidMessage)),
    ],
  );
  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
    );
    final disabled = c.calendar.disabled;
    return ControllerFormField<List<DateTime>>(
      key: formKey,
      readValue: () => c.value,
      enabled: !disabled,
      validator: (_) => c.validDraft ? null : widget.invalidMessage,
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      onSaved: (_) {
        if (c.validDraft) {
          c.commit(0);
          widget.onSaved?.call(c.value);
        }
      },
      builder: (fieldState) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TapRegion(
            groupId: this,
            onTapOutside: (_) {
              if (!c.isOpen || sheetActive) return;
              c.setOpen(false, reason: DatePopupReason.outsidePress);
            },
            child: PopupBackScope(
              open: c.isOpen,
              onBack: () => c.setOpen(false, reason: DatePopupReason.back),
              child: OverlayPortal.overlayChildLayoutBuilder(
                controller: portal,
                overlayChildBuilder: (context, info) {
                  final height = MediaQuery.sizeOf(context).height;
                  final sheet = sheetActive;
                  final panel = PopupSurfaceLayout(
                    key: portal.panelKey,
                    arrow: sheet ? null : widget.arrow,
                    arrowPadding: widget.arrowPadding,
                    layout: PopupLayoutDelegate(
                      MatrixUtils.transformRect(
                        info.childPaintTransform,
                        Offset.zero & info.childSize,
                      ),
                      widget.side,
                      widget.align,
                      widget.gap,
                      widget.alignOffset,
                      widget.collisionPadding,
                      Directionality.of(context) == TextDirection.rtl,
                      sheet,
                    ),
                    child: TapRegion(
                      groupId: this,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: sheet ? double.infinity : 360,
                          maxHeight: sheet ? height * .85 : height,
                        ),
                        child: FocusScope(
                          node: popup,
                          onKeyEvent: (_, e) {
                            if (e is KeyDownEvent &&
                                e.logicalKey == LogicalKeyboardKey.escape &&
                                c.setOpen(
                                  false,
                                  reason: DatePopupReason.escapeKey,
                                )) {
                              return KeyEventResult.handled;
                            }
                            return KeyEventResult.ignored;
                          },
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (sheet)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onVerticalDragStart: (_) => drag = 0,
                                    onVerticalDragUpdate: (e) =>
                                        drag += e.delta.dy,
                                    onVerticalDragEnd: (e) {
                                      if (dismissSheetDrag(
                                        drag,
                                        popup.context?.size?.height ?? height,
                                        velocity: e.primaryVelocity ?? 0,
                                      )) {
                                        c.setOpen(
                                          false,
                                          reason: DatePopupReason.swipe,
                                        );
                                      }
                                    },
                                    child: const SizedBox(
                                      height: 18,
                                      width: double.infinity,
                                    ),
                                  ),
                                for (final preset in widget.presets)
                                  SdkActionControl(
                                    button: true,
                                    activate: c.canApplyPreset(preset)
                                        ? () => c.applyPreset(preset)
                                        : null,
                                    child: Text(preset.label),
                                  ),
                                PopupTapScope(
                                  group: this,
                                  child: PickerPeriods(
                                    observe: widget.observe,
                                    child: SdkCalendar(
                                      autofocus: c.isOpen,
                                      inheritLocale: false,
                                      observe: false,
                                      controller: c.calendar,
                                      labels: widget.labels,
                                      monthSelectLabel: widget.monthSelectLabel,
                                      yearSelectLabel: widget.yearSelectLabel,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                  return Visibility(
                    visible: c.isOpen,
                    maintainState: true,
                    child: !sheet
                        ? panel
                        : ShortcutLayer(
                            owner: this,
                            child: Stack(
                              children: [
                                ModalBarrier(
                                  dismissible: true,
                                  semanticsLabel: widget.label,
                                  onDismiss: () => c.setOpen(
                                    false,
                                    reason: DatePopupReason.outsidePress,
                                  ),
                                ),
                                panel,
                              ],
                            ),
                          ),
                  );
                },
                child: CompositedTransformTarget(
                  link: anchor,
                  child: Wrap(
                    children: [
                      for (var i = 0; i < c.fields; i++) field(i),
                      SdkActionControl(
                        focusNode: trigger,
                        button: true,
                        expanded: c.isOpen,
                        activate: disabled ? null : toggle,
                        child: Text(
                          widget.triggerLabel,
                          semanticsLabel: c.triggerAccessibleName(
                            widget.triggerLabel,
                          ),
                        ),
                      ),
                      SdkActionControl(
                        button: true,
                        activate: disabled || c.calendar.readOnly
                            ? null
                            : c.clear,
                        child: Text(widget.clearLabel),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (fieldState.errorText case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }
}
