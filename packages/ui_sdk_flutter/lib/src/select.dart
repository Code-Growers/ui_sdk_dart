import 'popup_back.dart';
import 'controller_form_field.dart';
import 'control.dart';
import 'select_scroll_viewport.dart';
import 'list_results_status.dart';
import 'list_composition.dart';
import 'list_option_reveal.dart';
import 'option_groups.dart';
import 'observation_choices.dart';

import 'dart:ui' show PointerDeviceKind;

import 'popup_layout.dart';
import 'shortcuts.dart';
import 'primitive.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// Anchored select with optional direct option focus.
class SdkSelect extends StatefulWidget {
  const SdkSelect({
    super.key,
    required this.controller,
    this.observe = true,
    required this.label,
    this.onOpenChangeComplete,
    this.presentation = PopupPresentation.popover,
    this.keepMounted = false,
    this.modality,
    this.side = PopupSide.bottom,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.align = PopupAlign.start,
    this.alignItemWithTrigger = false,
    this.arrow,
    this.scrollUpArrow,
    this.scrollDownArrow,
    this.arrowPadding = 6,
    this.header,
    this.empty,
    this.maxLabels,
    this.getMoreLabel,
    this.formatList,
    this.clearLabel,
    this.keepClearMounted = false,
    this.virtualFocus = true,
    this.initialFocus = PopoverFocus.auto,
    this.initialFocusNode,
    this.finalFocus,
    this.returnFocus = true,
    required this.triggerBuilder,
    required this.optionBuilder,
    this.onChanged,
    this.multiTriggerBuilder,
    this.requiredMessage = "Choose an option.",
    this.validator,
    this.searchLabel,
    this.loadingLabel = 'Loading',
    this.errorLabel = 'Unable to load results',
    this.announcement,
  });

  /// Registers the select for agent observation. A typed primitive that
  /// hosts the select observes it instead.
  final bool observe;
  final SelectController controller;
  final Widget Function(List<SelectOption> selected, bool open, bool focused)?
  multiTriggerBuilder;
  final PopupPresentation presentation;
  final bool keepMounted;
  final PopupModality? modality;
  final ValueChanged<bool>? onOpenChangeComplete;
  final PopupSide side;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final Widget? arrow, header, empty, scrollUpArrow, scrollDownArrow;
  final PopupAlign align;
  final bool alignItemWithTrigger, keepClearMounted;

  /// When false, move focus to the active option in an open popup.
  /// Searchable selects always keep focus on their search input.
  final bool virtualFocus;
  final PopoverFocus initialFocus;
  final FocusNode? initialFocusNode, finalFocus;
  final bool returnFocus;
  final int? maxLabels;
  final String? clearLabel;
  final String Function(int remaining)? getMoreLabel;
  final String Function(List<String> labels)? formatList;
  final String label, requiredMessage;
  final String loadingLabel, errorLabel;
  final String? Function(ListResultsAnnouncement)? announcement;
  final String? searchLabel;
  final FormFieldValidator<List<String>>? validator;
  final Widget Function(SelectOption? selected, bool open, bool focused)
  triggerBuilder;
  final Widget Function(SelectOption option, bool active, bool selected)
  optionBuilder;
  final ValueChanged<String>? onChanged;

  @override
  State<SdkSelect> createState() => _SelectState();
}

class _SelectState extends State<SdkSelect> {
  final observation = ValueObservationBinding<List<String>>();

  final formKey = GlobalKey<FormFieldState<List<String>>>();
  final alignmentPanel = GlobalKey(), alignmentOption = GlobalKey();
  double? alignedCenter;
  bool pointerWasTouch = false, openedByTouch = false;
  late List<String> previousValues;
  bool resetting = false, sheet = false;
  double sheetDrag = 0;
  final returnPath = PopupReturnPath();
  final sheetFocus = FocusNode();
  final optionKeys = <String, GlobalKey>{};
  late final optionScope = FocusScopeNode()..addListener(checkFocus);
  bool get realListFocus => !widget.virtualFocus && widget.searchLabel == null;
  bool get modal =>
      widget.modality == PopupModality.modal ||
      (widget.modality == null && sheet);
  String? focusedOption;

  void scheduleOptionFocus() {
    focusedOption = c.active;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !c.isOpen || !realListFocus) return;
      final activeContext = optionKeys[c.active]?.currentContext;
      if (activeContext == null) {
        optionScope.requestFocus();
      } else {
        Focus.of(activeContext).requestFocus();
      }
    });
  }

  final sheetScope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  void refresh() {
    if (!identical(previousValues, c.selectedValues)) {
      previousValues = c.selectedValues;
      if (!resetting) formKey.currentState?.didChange(previousValues);
    }
    syncOverlay();
    if (optionKeys.isNotEmpty) {
      final visible = c.listRows.map((option) => option.value).toSet();
      optionKeys.removeWhere((value, _) => !visible.contains(value));
    }
    if (c.isOpen && realListFocus && focusedOption != c.active) {
      scheduleOptionFocus();
    }
    setState(() {});
  }

  final filterText = TextEditingController();
  bool _heldComposition = false;
  void _compositionChanged() {
    final held = isDeferredListEdit(filterText.value);
    final commit = _heldComposition && !held;
    _heldComposition = held;
    if (commit && c.query == filterText.text) c.endComposition(filterText.text);
  }

  late final searchFocus = FocusNode(
    onKeyEvent: (node, event) {
      if (filterText.value.composing.isValid &&
          !filterText.value.composing.isCollapsed) {
        return KeyEventResult.ignored;
      }
      return const [
            LogicalKeyboardKey.escape,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.pageUp,
            LogicalKeyboardKey.pageDown,
            LogicalKeyboardKey.enter,
          ].contains(event.logicalKey)
          ? key(node, event)
          : KeyEventResult.ignored;
    },
  )..addListener(checkFocus);

  void checkFocus() {
    if (!mounted || !c.isOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          c.isOpen &&
          !trigger.hasFocus &&
          !sheetFocus.hasFocus &&
          !searchFocus.hasFocus &&
          !optionScope.hasFocus) {
        c.dismiss(reason: PopupReason.focusOut);
      }
    });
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
    if (filterText.text != c.query) {
      filterText.value = TextEditingValue(
        text: c.query,
        selection: TextSelection.collapsed(offset: c.query.length),
      );
    }
    if (overlay.sync(c.isOpen, keepMounted: widget.keepMounted)) {
      if (c.isOpen) {
        returnPath.open(
          preferBefore: c.openingReason == PopupReason.imperative,
        );
        returnPath.remember(trigger);
        for (final node in [optionScope, searchFocus, sheetScope]) {
          returnPath.bind(node);
        }
        sheet = popupPresentsAsSheet(context, widget.presentation);
        if (modal) noteModalOpening();
        PopupFocusOrder.opened();
        completeDisclosure(true);
        if (widget.initialFocus == PopoverFocus.none) {
          // Caller requested leaving focus untouched on open.
        } else if (widget.initialFocusNode case final target?) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && c.isOpen) target.requestFocus();
          });
        } else if (widget.initialFocus == PopoverFocus.content) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && c.isOpen) {
              (realListFocus ? optionScope : sheetFocus).requestFocus();
            }
          });
        } else if (realListFocus) {
          scheduleOptionFocus();
        } else if (widget.searchLabel != null || modal) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && c.isOpen) {
              (widget.searchLabel != null ? searchFocus : sheetFocus)
                  .requestFocus();
            }
          });
        }
      } else {
        alignedCenter = null;
        openedByTouch = false;
        focusedOption = null;
        returnPath.close();
        final active = FocusManager.instance.primaryFocus;
        if (widget.returnFocus &&
            (searchFocus.hasFocus ||
                sheetFocus.hasFocus ||
                optionScope.hasFocus ||
                !trigger.canRequestFocus &&
                    (active == null ||
                        active == trigger ||
                        active is FocusScopeNode))) {
          returnPopupFocus(
            [widget.finalFocus],
            path: returnPath,
            exclude: optionScope,
            fallback: trigger,
          );
        }
        completeDisclosure(false);
      }
    }
  }

  final anchor = LayerLink();
  final overlay = ChoiceOverlayController();
  final trigger = FocusNode();
  final clock = Stopwatch()..start();
  SelectController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    previousValues = c.selectedValues;
    filterText.addListener(_compositionChanged);
    widget.controller.addListener(refresh);
    if (c.isOpen || widget.keepMounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) syncOverlay();
      });
    }
  }

  @override
  void didUpdateWidget(SdkSelect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      previousValues = c.selectedValues;
      oldWidget.controller.removeListener(refresh);
      widget.controller.addListener(refresh);
    }
    syncOverlay();
  }

  void update(VoidCallback change) {
    final old = c.selected;
    change();
    if (old != c.selected && c.selected != null) {
      widget.onChanged?.call(c.selected!);
    }
  }

  String labelForSearch(SelectOption option) =>
      choiceSearchLabel(optionKeys[option.value]?.currentContext, option.label);

  KeyEventResult key(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (!c.isOpen) openedByTouch = false;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.tab) {
      if (c.isOpen) {
        if (modal) return KeyEventResult.ignored;
        final fromOption = realListFocus && optionScope.hasFocus;
        update(() => c.dismiss(reason: PopupReason.focusOut));
        if (fromOption && !c.isOpen) {
          final policy = FocusTraversalGroup.of(trigger.context!);
          if (HardwareKeyboard.instance.isShiftPressed) {
            policy.previous(trigger);
          } else {
            policy.next(trigger);
          }
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isAltPressed) {
      if (k == LogicalKeyboardKey.arrowUp && c.isOpen) {
        update(c.chooseAndClose);
      } else if (k == LogicalKeyboardKey.arrowDown && !c.isOpen) {
        update(() => c.open(reason: PopupReason.triggerPress));
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape && c.isOpen) {
      update(() => c.dismiss(reason: PopupReason.escapeKey));
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
      update(() {
        if (k == LogicalKeyboardKey.space &&
            c.continueWithSpace(
              clock.elapsed,
              labelForSearch: labelForSearch,
            )) {
          return;
        }
        if (c.isOpen) {
          c.choose(c.active);
        } else {
          c.open(reason: PopupReason.triggerPress);
        }
      });
    } else if (k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.arrowDown) {
      update(
        c.isOpen
            ? () => c.step(k == LogicalKeyboardKey.arrowUp ? -1 : 1)
            : () => c.open(reason: PopupReason.triggerPress),
      );
    } else if (k == LogicalKeyboardKey.home ||
        k == LogicalKeyboardKey.end ||
        (c.isOpen &&
            (k == LogicalKeyboardKey.pageUp ||
                k == LogicalKeyboardKey.pageDown))) {
      update(
        () => c.boundary(
          last: k == LogicalKeyboardKey.end || k == LogicalKeyboardKey.pageDown,
        ),
      );
    } else if (event.character case final String ch
        when ch.runes.length == 1 && ch.codeUnitAt(0) >= 32) {
      update(() => c.type(ch, clock.elapsed, labelForSearch: labelForSearch));
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget option(SelectOption item) {
    void choose() => update(() => c.choose(item.value));
    final active = item.value == c.active;
    final all = item is SelectAllOption ? item : null;
    final selected = all?.checked ?? c.isSelected(item.value);
    final content = KeyedSubtree(
      key: optionKeys.putIfAbsent(item.value, GlobalKey.new),
      child: widget.optionBuilder(item, active, selected),
    );
    return ListOptionReveal(
      key: ValueKey(item.value),
      active: c.isOpen && active,
      child: MouseRegion(
        key: widget.alignItemWithTrigger && item.value == c.selected
            ? alignmentOption
            : null,
        onHover: (_) => c.highlight(item.value),
        child: Semantics(
          button: true,
          selected: selected,
          checked: all?.checked,
          mixed: all?.indeterminate,
          enabled: !item.disabled,
          onTap: item.disabled ? null : choose,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: item.disabled ? null : choose,
            child: realListFocus
                ? Focus(
                    key: ValueKey(item.value),
                    debugLabel: 'Select option ${item.label}',
                    skipTraversal: true,
                    canRequestFocus: !item.disabled,
                    child: content,
                  )
                : content,
          ),
        ),
      ),
    );
  }

  void measureAlignedOption() {
    if (!mounted || !c.isOpen || alignedCenter != null) return;
    final panel = alignmentPanel.currentContext?.findRenderObject();
    final item = alignmentOption.currentContext?.findRenderObject();
    if (panel is! RenderBox || item is! RenderBox || !item.hasSize) return;
    final center = item.localToGlobal(
      item.size.center(Offset.zero),
      ancestor: panel,
    );
    setState(() => alignedCenter = center.dy);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.controller;
    observation.bind(
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      m,
      items: () => m.formOptions.map((option) => option.agentItem),
      component: 'select',
      dataPreviewLimit: agentDataPreviewLimit,
      extraActions: m.observationActions,
      key: 'value',
      action: 'setValue',
      read: () => m.selectedValues,
      write: m.setValues,
      locked: () => m.disabled || m.readOnly,
      label: widget.label,
    );

    final selected = c.selectedOptions.firstOrNull;
    void toggle({bool touch = false}) {
      if (!c.isOpen) openedByTouch = touch;
      trigger.requestFocus();
      update(
        c.latestOpen
            ? () => c.dismiss(reason: PopupReason.triggerPress)
            : () => c.open(reason: PopupReason.triggerPress),
      );
    }

    Widget viewport(Widget child) {
      if (widget.scrollUpArrow == null && widget.scrollDownArrow == null) {
        return SingleChildScrollView(child: child);
      }
      return SelectScrollViewport(
        open: c.isOpen,
        upArrow: widget.scrollUpArrow,
        downArrow: widget.scrollDownArrow,
        child: child,
      );
    }

    final popup = PopupBackScope(
      open: c.isOpen,
      onBack: () => c.dismiss(reason: PopupReason.back),
      child: OverlayPortal.overlayChildLayoutBuilder(
        controller: overlay,
        overlayChildBuilder: (context, info) {
          final alignSelected =
              c.isOpen &&
              widget.alignItemWithTrigger &&
              !sheet &&
              !openedByTouch;
          if (alignSelected && alignedCenter == null) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => measureAlignedOption(),
            );
          }
          final panel = PopupSurfaceLayout(
            key: overlay.panelKey,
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
              alignmentCenter: alignSelected ? alignedCenter : null,
            ),
            child: PopupTapScope.includeParent(
              context,
              TapRegion(
                groupId: this,
                child: ConstrainedBox(
                  key: alignmentPanel,
                  constraints: BoxConstraints(
                    maxHeight:
                        MediaQuery.sizeOf(context).height * (sheet ? .85 : .5),
                  ),
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (event) {
                      if (c.isOpen &&
                          event.depth == 0 &&
                          event.metrics.extentAfter <= 1 &&
                          c.hasMore &&
                          c.status == AsyncOptionsStatus.idle) {
                        c.loadMore();
                      }
                      return false;
                    },
                    child: viewport(
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (sheet)
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onVerticalDragStart: (_) => sheetDrag = 0,
                              onVerticalDragUpdate: (e) =>
                                  sheetDrag += e.delta.dy,
                              onVerticalDragEnd: (e) {
                                if (dismissSheetDrag(
                                  sheetDrag,
                                  sheetFocus.context?.size?.height ?? 200,
                                  velocity: e.primaryVelocity ?? 0,
                                )) {
                                  c.dismiss(reason: PopupReason.swipe);
                                }
                              },
                              child: const SizedBox(
                                height: 18,
                                width: double.infinity,
                              ),
                            ),
                          if (widget.header case final header?) header,
                          if (widget.searchLabel case final label?)
                            SizedBox(
                              width: 240,
                              child: Semantics(
                                label: label,
                                child: EditableText(
                                  controller: filterText,
                                  focusNode: searchFocus,
                                  style: DefaultTextStyle.of(context).style,
                                  cursorColor: const Color(0xff222222),
                                  backgroundCursorColor: const Color(
                                    0xff888888,
                                  ),
                                  onChanged: (text) => c.setQuery(
                                    text,
                                    composing: isDeferredListEdit(
                                      filterText.value,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ...renderOptionGroups(c.listRows, option),
                          if (c.status == AsyncOptionsStatus.idle &&
                              c.visible.isEmpty &&
                              widget.empty != null)
                            Semantics(liveRegion: true, child: widget.empty!),
                          if (c.status != AsyncOptionsStatus.idle)
                            Semantics(
                              liveRegion:
                                  c.status == AsyncOptionsStatus.error ||
                                  widget.searchLabel == null ||
                                  c.filterQuery.trim().isEmpty,
                              child: Text(
                                c.status == AsyncOptionsStatus.loading
                                    ? widget.loadingLabel
                                    : widget.errorLabel,
                              ),
                            ),
                          if (widget.searchLabel != null)
                            ListResultsStatus(
                              c.isOpen && c.status != AsyncOptionsStatus.error
                                  ? (
                                      query: c.filterQuery,
                                      count: c.visible.length,
                                      loading:
                                          c.status ==
                                          AsyncOptionsStatus.loading,
                                    )
                                  : null,
                              hasEmptyPart: widget.empty != null,
                              describe:
                                  widget.announcement ??
                                  (results) => results.loading
                                      ? widget.loadingLabel
                                      : describeListResults(results),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final focusPanel = realListFocus
              ? FocusScope(node: optionScope, onKeyEvent: key, child: panel)
              : panel;
          return Visibility(
            visible: c.isOpen,
            maintainState: true,
            child: !modal
                ? focusPanel
                : ShortcutLayer(
                    owner: this,
                    child: Stack(
                      children: [
                        ModalBarrier(
                          dismissible: true,
                          onDismiss: () =>
                              c.dismiss(reason: PopupReason.outsidePress),
                          semanticsLabel: widget.label,
                        ),
                        FocusScope(
                          node: sheetScope,
                          child: Focus(
                            focusNode: sheetFocus,
                            onKeyEvent: (node, event) =>
                                event.logicalKey == LogicalKeyboardKey.tab
                                ? KeyEventResult.ignored
                                : key(node, event),
                            child: focusPanel,
                          ),
                        ),
                      ],
                    ),
                  ),
          );
        },
        child: CompositedTransformTarget(
          link: anchor,
          child: TapRegion(
            groupId: this,
            consumeOutsideTaps:
                c.isOpen && widget.modality == PopupModality.pointer,
            onTapOutside: (_) {
              if (c.isOpen && !modal) {
                update(() => c.dismiss(reason: PopupReason.outsidePress));
              }
            },
            child: Focus(
              focusNode: trigger,
              canRequestFocus: c.hasChoices,
              onKeyEvent: key,
              onFocusChange: (focused) {
                if (!mounted) return;
                if (!focused &&
                    c.isOpen &&
                    (widget.searchLabel != null || modal || realListFocus)) {
                  checkFocus();
                } else if (!focused && c.isOpen) {
                  update(() => c.dismiss(reason: PopupReason.focusOut));
                } else {
                  setState(() {});
                }
              },
              child: Semantics(
                excludeSemantics: true,
                button: true,
                label: widget.label,
                value: selectValueLabel(
                  c.selectedOptions.map((o) => o.label),
                  maxLabels: widget.maxLabels,
                  getMoreLabel: widget.getMoreLabel,
                  formatList: widget.formatList,
                ),
                expanded: c.isOpen,
                enabled: c.hasChoices,
                onTap: c.hasChoices ? toggle : null,
                child: Listener(
                  onPointerDown: (event) =>
                      pointerWasTouch = event.kind == PointerDeviceKind.touch,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: c.hasChoices
                        ? () => toggle(touch: pointerWasTouch)
                        : null,
                    child:
                        widget.multiTriggerBuilder?.call(
                          c.selectedOptions,
                          c.isOpen,
                          trigger.hasFocus,
                        ) ??
                        widget.triggerBuilder(
                          selected,
                          c.isOpen,
                          trigger.hasFocus,
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final clear = widget.clearLabel;
    final showClear = c.selectedValues.isNotEmpty;
    final controls = clear == null
        ? popup
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: popup),
              if (showClear || widget.keepClearMounted)
                Offstage(
                  offstage: !showClear,
                  child: TapRegion(
                    groupId: this,
                    child: SdkActionControl(
                      button: true,
                      activate: !showClear || c.disabled || c.readOnly
                          ? null
                          : () {
                              update(c.clear);
                              trigger.requestFocus();
                            },
                      child: Text(clear),
                    ),
                  ),
                ),
            ],
          );
    return ControllerFormField<List<String>>(
      key: formKey,
      enabled: !c.disabled,
      readValue: () => c.selectedValues,
      validator: (_) => c.disabled || c.readOnly
          ? null
          : c.invalid
          ? widget.requiredMessage
          : widget.validator?.call(c.selectedValues),
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      builder: (field) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          controls,
          if (field.errorText case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }

  @override
  void dispose() {
    observation.dispose();
    widget.controller.removeListener(refresh);
    searchFocus.removeListener(checkFocus);
    searchFocus.dispose();
    returnPath.close();
    optionScope.removeListener(checkFocus);
    optionScope.dispose();
    sheetFocus.dispose();
    sheetScope.dispose();
    filterText.dispose();
    trigger.dispose();
    super.dispose();
  }
}
