import 'popup_back.dart';

import 'dart:async';

import 'controller_form_field.dart';
import 'editor_placeholder.dart';
import 'shortcuts.dart' show ShortcutLayer, appleShortcuts, noteModalOpening;
import 'primitive.dart' show SdkObservationScope;
import 'option_groups.dart';
import 'popup_layout.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'combobox_chip_line.dart';
import 'list_results_status.dart';
import 'list_composition.dart';
import 'list_option_reveal.dart';

/// A text field that filters a list of options and selects one or more of them.
class SdkCombobox extends StatefulWidget {
  const SdkCombobox({
    super.key,
    required this.label,
    this.chipsLabel,
    this.collapseChips = false,
    this.chipEditorMinWidth = 64,
    this.chipsOverflowLabel,
    this.placeholder,
    this.triggerLabel,
    this.inputInPopup = false,
    this.clearLabel,
    this.keepClearMounted = false,
    this.side = PopupSide.bottom,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.align = PopupAlign.start,
    this.arrow,
    this.arrowPadding = 6,
    this.header,
    this.empty,
    this.onOpenChangeComplete,
    this.presentation = PopupPresentation.popover,
    this.keepMounted = false,
    this.modality,
    required this.controller,
    this.observe = true,
    this.optionBuilder,
    this.valueBuilder,
    this.maxLabels,
    this.getMoreLabel,
    this.formatList,
    this.popupWidth = 280,
    this.required = false,
    this.requiredMessage = 'Choose an option.',
    this.onSaved,
    this.announcement,
    this.removalAnnouncement,
    this.pendingAnnouncement = 'Loading',
  }) : assert(chipEditorMinWidth >= 0 && chipEditorMinWidth < double.infinity);
  final PopupPresentation presentation;
  final bool keepMounted;
  final PopupModality? modality;
  final ValueChanged<bool>? onOpenChangeComplete;
  final PopupSide side;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final Widget? arrow, header, empty;
  final PopupAlign align;
  final String label;
  final String? chipsLabel;
  final bool collapseChips;
  final double chipEditorMinWidth;
  final String Function(List<String> hiddenLabels)? chipsOverflowLabel;
  final String? placeholder, triggerLabel, clearLabel;
  final bool inputInPopup;
  final bool keepClearMounted;

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final SuggestionsController controller;
  final Widget Function(ComboboxValue)? valueBuilder;
  final int? maxLabels;
  final String Function(int remaining)? getMoreLabel;
  final String Function(List<String> labels)? formatList;
  final Widget Function(SelectOption option, bool selected, bool highlighted)?
  optionBuilder;
  final double popupWidth;
  final bool required;
  final String requiredMessage;
  final FormFieldSetter<Object?>? onSaved;
  final String? Function(ListResultsAnnouncement)? announcement;

  /// Formats feedback when a selected chip is removed. Return null to silence it.
  final String? Function(String label)? removalAnnouncement;
  final String pendingAnnouncement;
  @override
  State<SdkCombobox> createState() => _ComboboxState();
}

class _ComboboxState extends State<SdkCombobox> {
  final portal = ChoiceOverlayController(), anchor = LayerLink();
  final field = TextEditingController();
  final formField = GlobalKey<FormFieldState<Object?>>();
  final observation = ValueObservationBinding<Object?>();
  bool resetting = false, sheet = false, restoringFocus = false;
  double sheetDrag = 0;
  late final sheetFocus = FocusNode(onKeyEvent: key);
  final sheetScope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  late final focus = FocusNode(onKeyEvent: key)..addListener(focusChanged);
  final fieldGroup = FocusNode(canRequestFocus: false);
  final triggerFocus = FocusNode(skipTraversal: true);
  final clearFocus = FocusNode();
  int? fittedChips;
  int? get visibleChipCount =>
      widget.collapseChips && !popupEditor ? fittedChips : null;

  void reportChipFit(int count) {
    if (!mounted || !widget.collapseChips) return;
    for (final value in c.selected.skip(count)) {
      final context = chipKeys[value]?.currentContext;
      if (context != null && Focus.of(context).hasFocus) {
        focus.requestFocus();
        break;
      }
    }
    if (fittedChips != count) setState(() => fittedChips = count);
  }

  final chipKeys = <String, GlobalKey>{};
  Timer? removalTimer;
  String removalMessage = '';

  void announceRemoval(String label) {
    final formatter = widget.removalAnnouncement;
    final message = formatter == null ? '$label removed' : formatter(label);
    if (message == null || message.isEmpty) return;
    removalTimer?.cancel();
    if (removalMessage.isNotEmpty) setState(() => removalMessage = '');
    removalTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) setState(() => removalMessage = message);
    });
  }

  SuggestionsController get c => widget.controller;
  bool get popupEditor => widget.inputInPopup && c is ComboboxController;
  FocusNode get restingFocus => popupEditor ? triggerFocus : focus;
  FocusNode get editorOrTrigger =>
      c.isOpen && (modal || popupEditor) ? sheetFocus : restingFocus;

  bool get modal =>
      widget.modality == PopupModality.modal ||
      (widget.modality == null && sheet);

  void pressTrigger({bool? highlightLast}) {
    restoringFocus = true;
    try {
      restingFocus.requestFocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
    } finally {
      restoringFocus = false;
    }
    c.pressTrigger(highlightLast: highlightLast);
  }

  void focusChanged() {
    if (!focus.hasFocus || restoringFocus || modal && c.isOpen) return;
    if (c case AutocompleteController(openOnFocus: true)) c.show();
  }

  @override
  void initState() {
    super.initState();
    if (c case final ComboboxController model) {
      model.addChipRemovalListener(announceRemoval);
    }
    c.addListener(refresh);
    field.addListener(fieldChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(SdkCombobox old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      if (old.controller case final ComboboxController model) {
        model.removeChipRemovalListener(announceRemoval);
      }
      if (c case final ComboboxController model) {
        model.addChipRemovalListener(announceRemoval);
      }
      removalTimer?.cancel();
      removalMessage = '';
      old.controller.removeListener(refresh);
      c.addListener(refresh);
    }
    if (old.inputInPopup != widget.inputInPopup &&
        c.isOpen &&
        (focus.hasFocus || sheetFocus.hasFocus)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && c.isOpen) editorOrTrigger.requestFocus();
      });
    }
    if (old.controller != c ||
        old.keepMounted != widget.keepMounted ||
        old.inputInPopup != widget.inputInPopup) {
      sync();
    }
  }

  @override
  void dispose() {
    observation.dispose();
    if (c case final ComboboxController model) {
      model.removeChipRemovalListener(announceRemoval);
    }
    removalTimer?.cancel();
    c.removeListener(refresh);
    focus.removeListener(focusChanged);
    focus.dispose();
    sheetFocus.dispose();
    fieldGroup.dispose();
    triggerFocus.dispose();
    clearFocus.dispose();
    sheetScope.dispose();
    field.removeListener(fieldChanged);
    field.dispose();
    super.dispose();
  }

  bool wasComposing = false;
  bool insertionAtEnd = false;
  late final completionFormatter = TextInputFormatter.withFunction((old, next) {
    final selection = old.selection;
    insertionAtEnd =
        next.composing.isCollapsed &&
        old.composing.isCollapsed &&
        next.selection.isCollapsed &&
        next.selection.end == next.text.length &&
        selection.isValid &&
        selection.end == old.text.length &&
        next.text.length > selection.start &&
        next.text.startsWith(old.text.substring(0, selection.start));
    return next;
  });
  void fieldChanged() {
    final composing = isDeferredListEdit(field.value);
    final committed = wasComposing && !composing;
    wasComposing = composing;
    if (committed && field.text == c.query) c.endComposition(field.text);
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

  (String, int?)? _lastCompletion;
  void sync() {
    focus.canRequestFocus = !c.disabled;
    triggerFocus.skipTraversal = !popupEditor;
    clearFocus.skipTraversal = c is AutocompleteController;
    final model = c;
    final start = model is AutocompleteController
        ? model.completionStart
        : null;
    final selection = TextSelection(
      baseOffset: start ?? c.query.length,
      extentOffset: c.query.length,
    );
    final completion = (c.query, start);
    if (field.text != c.query ||
        start != null &&
            completion != _lastCompletion &&
            field.selection != selection) {
      field.value = TextEditingValue(text: c.query, selection: selection);
    }
    _lastCompletion = completion;
    if (portal.sync(c.isOpen, keepMounted: widget.keepMounted)) {
      if (c.isOpen) {
        sheet = popupPresentsAsSheet(context, widget.presentation);
        if (modal) noteModalOpening();
        PopupFocusOrder.opened();
        completeDisclosure(true);
        if (modal || popupEditor) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && c.isOpen) sheetFocus.requestFocus();
          });
        }
      } else {
        if (modal || popupEditor && sheetFocus.hasFocus) {
          restoringFocus = true;
          restingFocus.requestFocus();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            restoringFocus = false;
          });
        }
        completeDisclosure(false);
      }
    }
  }

  void refresh() {
    if (!resetting && c.formValue != formField.currentState?.value) {
      formField.currentState?.didChange(c.formValue);
    }
    sync();
    setState(() {});
  }

  KeyEventResult key(FocusNode _, KeyEvent e) {
    final keyboard = HardwareKeyboard.instance;
    if (e is KeyUpEvent ||
        field.value.composing.isValid && !field.value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final k = {
      LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
      LogicalKeyboardKey.arrowRight: 'ArrowRight',
      LogicalKeyboardKey.end: 'End',
      LogicalKeyboardKey.pageUp: 'PageUp',
      LogicalKeyboardKey.pageDown: 'PageDown',
      LogicalKeyboardKey.keyN: 'n',
      LogicalKeyboardKey.keyP: 'p',
      LogicalKeyboardKey.arrowDown: 'ArrowDown',
      LogicalKeyboardKey.arrowUp: 'ArrowUp',
      LogicalKeyboardKey.enter: 'Enter',
      LogicalKeyboardKey.escape: 'Escape',
      LogicalKeyboardKey.tab: 'Tab',
      LogicalKeyboardKey.backspace: 'Backspace',
    }[e.logicalKey];
    final model = c;
    if (model is ComboboxController &&
        !((modal || popupEditor) && c.isOpen) &&
        (k == 'ArrowLeft' || k == 'ArrowRight')) {
      final chip = model.chipFromEditor(
        k!,
        rtl: Directionality.of(context) == TextDirection.rtl,
        visibleCount: visibleChipCount,
        atStart: field.selection.start == 0 && field.selection.end == 0,
      );
      if (chip != null) {
        focusChip(chip);
        return KeyEventResult.handled;
      }
    }
    if (k == 'Tab' && modal && c.isOpen) return KeyEventResult.ignored;
    return k != null &&
            c.handleKey(
              k,
              alt: keyboard.isAltPressed,
              control: keyboard.isControlPressed,
              meta: keyboard.isMetaPressed,
              shift: keyboard.isShiftPressed,
              apple: appleShortcuts,
            )
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void focusChip(String? value) {
    final chip = chipKeys[value]?.currentContext;
    (chip == null ? editorOrTrigger : Focus.of(chip)).requestFocus();
  }

  Widget removalStatus() => Semantics(
    container: true,
    liveRegion: true,
    label: removalMessage,
    child: const SizedBox.shrink(),
  );

  Widget chip(ComboboxController model, SelectOption option) {
    final value = option.value;
    return Focus(
      key: ValueKey(value),
      skipTraversal: true,
      canRequestFocus: !model.disabled,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final key = {
          LogicalKeyboardKey.arrowLeft: 'ArrowLeft',
          LogicalKeyboardKey.arrowRight: 'ArrowRight',
          LogicalKeyboardKey.delete: 'Delete',
          LogicalKeyboardKey.backspace: 'Backspace',
          LogicalKeyboardKey.escape: 'Escape',
        }[event.logicalKey];
        return key != null &&
                model.handleChipKey(
                  value,
                  key,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                  focus: focusChip,
                  visibleCount: visibleChipCount,
                )
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      },
      child: Semantics(
        key: chipKeys.putIfAbsent(value, GlobalKey.new),
        container: true,
        explicitChildNodes: true,
        label: option.label,
        child: ExcludeFocus(
          child: SdkActionControl(
            label: 'Remove ${option.label}',
            button: true,
            activate: model.disabled || model.readOnly
                ? null
                : () {
                    model.remove(value);
                    focusChip(null);
                  },
            child: Text(option.label),
          ),
        ),
      ),
    );
  }

  Widget editor(FocusNode node) {
    final input = EditableText(
      controller: field,
      focusNode: node,
      style: DefaultTextStyle.of(context).style,
      cursorColor: const Color(0xff222222),
      backgroundCursorColor: const Color(0xff888888),
      readOnly: c.readOnly || c.disabled,
      inputFormatters: c is AutocompleteController
          ? [completionFormatter]
          : null,
      onChanged: (s) {
        final model = c;
        final accepted = model is AutocompleteController
            ? model.edit(
                s,
                composing: wasComposing,
                insertionAtEnd: insertionAtEnd,
              )
            : model is ComboboxController
            ? model.edit(s, composing: wasComposing, searching: popupEditor)
            : model.edit(s, composing: wasComposing);
        if (!accepted) sync();
      },
      onSubmitted: (_) => c.handleKey('Enter'),
    );
    return EditorPlaceholder(placeholder: widget.placeholder, child: input);
  }

  Widget option(SelectOption o) {
    final all = o is SelectAllOption ? o : null;
    final active = c.active == o.value,
        selected = all?.checked ?? c.selected.contains(o.value),
        enabled = !c.blocked(o);
    void choose() {
      c.choose(o.value);
      editorOrTrigger.requestFocus();
    }

    return ListOptionReveal(
      key: ValueKey(o.value),
      active: c.isOpen && active,
      child: Semantics(
        selected: selected,
        checked: all?.checked,
        mixed: all?.indeterminate,
        enabled: enabled,
        label: o.label,
        onTap: enabled ? choose : null,
        child: MouseRegion(
          onHover: (_) => c.hover(o.value),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: enabled ? choose : null,
            child: ExcludeSemantics(
              child:
                  widget.optionBuilder?.call(o, selected, active) ??
                  Text(o.label),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    c.bindObservation(
      observation,
      widget.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: widget.label,
      resolvePlaceholder: () => widget.placeholder,
    );
    chipKeys.removeWhere((value, _) => !c.selected.contains(value));
    final anchorEditor = CompositedTransformTarget(
      link: anchor,
      child: Semantics(
        label: widget.label,
        expanded: c.isOpen,
        enabled: !c.disabled,
        child: Listener(onPointerUp: (_) => c.show(), child: editor(focus)),
      ),
    );
    final model = c;
    final compact =
        model is ComboboxController &&
        model.multiple &&
        widget.collapseChips &&
        !popupEditor;
    Widget inputSurface = anchorEditor;
    if (compact) {
      final options = model.selectedOptions;
      final hidden = [
        for (final o in options.skip(visibleChipCount ?? options.length))
          o.label,
      ];
      inputSurface = TextFieldTapRegion(
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: widget.chipsLabel ?? widget.label,
          child: ComboboxChipLine(
            chips: [for (final o in options) chip(model, o)],
            reserve: widget.chipEditorMinWidth,
            onFit: reportChipFit,
            overflow: Text(
              widget.chipsOverflowLabel?.call(List.unmodifiable(hidden)) ??
                  '+${hidden.length} more',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
            editor: anchorEditor,
          ),
        ),
      );
    }
    final value =
        model is ComboboxController &&
            (popupEditor || widget.valueBuilder != null)
        ? model.describeValue(
            maxLabels: widget.maxLabels,
            getMoreLabel: widget.getMoreLabel,
            formatList: widget.formatList,
          )
        : null;
    final valueContent = value == null
        ? null
        : widget.valueBuilder?.call(value);
    final triggerText = popupEditor
        ? (value!.labels.isEmpty
              ? widget.placeholder ?? widget.triggerLabel ?? widget.label
              : value.label)
        : widget.triggerLabel;
    final trigger = triggerText == null
        ? null
        : Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (c is! ComboboxController || c.isOpen || event is KeyUpEvent) {
                return KeyEventResult.ignored;
              }
              final key = event.logicalKey;
              if (key != LogicalKeyboardKey.arrowDown &&
                  key != LogicalKeyboardKey.arrowUp) {
                return KeyEventResult.ignored;
              }
              pressTrigger(highlightLast: key == LogicalKeyboardKey.arrowUp);
              return KeyEventResult.handled;
            },
            child: SdkActionControl(
              focusNode: triggerFocus,
              label: popupEditor ? widget.triggerLabel ?? widget.label : null,
              expanded: c.isOpen,
              button: true,
              activate: c.disabled ? null : pressTrigger,
              child: popupEditor && valueContent != null
                  ? valueContent
                  : Text(triggerText),
            ),
          );
    return ControllerFormField<Object?>(
      key: formField,
      readValue: () => c.formValue,
      enabled: !c.disabled,
      onSaved: (_) => widget.onSaved?.call(c.formValue),
      resetController: () {
        resetting = true;
        try {
          c.reset();
        } finally {
          resetting = false;
        }
      },
      validator: (_) =>
          widget.required && !c.disabled && !c.readOnly && !c.hasValue
          ? widget.requiredMessage
          : null,
      builder: (_) => TapRegion(
        groupId: this,
        consumeOutsideTaps:
            c.isOpen && widget.modality == PopupModality.pointer,
        onTapOutside: (_) {
          if (!modal) c.dismiss(reason: SuggestionReason.outsidePress);
        },
        child: PopupBackScope(
          open: c.isOpen,
          onBack: () => c.dismiss(reason: SuggestionReason.back),
          child: OverlayPortal.overlayChildLayoutBuilder(
            controller: portal,
            overlayChildBuilder: (context, info) {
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
                      maxWidth: widget.popupWidth,
                      maxHeight:
                          MediaQuery.sizeOf(context).height *
                          (sheet ? .85 : .5),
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
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (sheet)
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onVerticalDragStart: (_) => sheetDrag = 0,
                                onVerticalDragUpdate: (d) =>
                                    sheetDrag += d.delta.dy,
                                onVerticalDragEnd: (d) {
                                  if (dismissSheetDrag(
                                    sheetDrag,
                                    sheetScope.context?.size?.height ?? 200,
                                    velocity: d.primaryVelocity ?? 0,
                                  )) {
                                    c.dismiss(reason: SuggestionReason.swipe);
                                  }
                                },
                                child: const SizedBox(
                                  height: 24,
                                  width: double.infinity,
                                ),
                              ),
                            if (modal || popupEditor)
                              Semantics(
                                label: widget.label,
                                child: editor(sheetFocus),
                              ),
                            if (c.multiple && modal && c.isOpen)
                              removalStatus(),
                            if (widget.header case final header?) header,
                            ...renderOptionGroups(c.listRows, option),
                            if (c.status == AsyncOptionsStatus.idle &&
                                c.visible.isEmpty &&
                                widget.empty != null)
                              Semantics(liveRegion: true, child: widget.empty!),
                            Semantics(
                              liveRegion:
                                  c.status == AsyncOptionsStatus.error ||
                                  c.status == AsyncOptionsStatus.loading &&
                                      c.filterQuery.trim().isEmpty,
                              child: Text(switch (c.status) {
                                AsyncOptionsStatus.loading => 'Loading',
                                AsyncOptionsStatus.error =>
                                  'Unable to load results',
                                _ => '${c.visible.length} results',
                              }),
                            ),
                            if (c case final ComboboxController box
                                when box.hasCreate)
                              Semantics(
                                container: true,
                                liveRegion: true,
                                label: box.announceCreatePending
                                    ? widget.pendingAnnouncement
                                    : null,
                                child: const SizedBox(width: 1, height: 1),
                              ),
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
                              describe: widget.announcement,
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
                child: !modal
                    ? Focus(
                        parentNode: fieldGroup,
                        canRequestFocus: false,
                        descendantsAreFocusable: c.isOpen,
                        descendantsAreTraversable: c.isOpen,
                        child: panel,
                      )
                    : ShortcutLayer(
                        owner: this,
                        child: Stack(
                          children: [
                            ModalBarrier(
                              dismissible: true,
                              semanticsLabel: widget.label,
                              onDismiss: () => c.dismiss(
                                reason: SuggestionReason.outsidePress,
                              ),
                            ),
                            FocusScope(node: sheetScope, child: panel),
                          ],
                        ),
                      ),
              );
            },
            child: Focus(
              focusNode: fieldGroup,
              canRequestFocus: false,
              onFocusChange: (inside) {
                if (!inside && !restoringFocus && !modal) {
                  c.dismiss(reason: SuggestionReason.focusOut);
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!popupEditor && valueContent != null) valueContent,
                  if (c case final ComboboxController model
                      when model.multiple && !compact)
                    TextFieldTapRegion(
                      child: Semantics(
                        container: true,
                        explicitChildNodes: true,
                        label: widget.chipsLabel ?? widget.label,
                        child: Wrap(
                          children: [
                            for (final o in model.selectedOptions)
                              chip(model, o),
                          ],
                        ),
                      ),
                    ),
                  if (triggerText != null || widget.clearLabel != null)
                    TextFieldTapRegion(
                      child: Row(
                        children: [
                          if (!popupEditor) Expanded(child: inputSurface),
                          if (trigger != null)
                            if (popupEditor)
                              Expanded(child: trigger)
                            else
                              trigger,
                          if (widget.clearLabel != null &&
                              (widget.keepClearMounted || c.showClearButton))
                            SdkActionControl(
                              button: true,
                              focusNode: clearFocus,
                              activate: c.disabled || c.readOnly
                                  ? null
                                  : () {
                                      c.pressClear();
                                      editorOrTrigger.requestFocus();
                                    },
                              child: Text(widget.clearLabel!),
                            ),
                        ],
                      ),
                    )
                  else
                    inputSurface,
                  if (c.multiple && !(modal && c.isOpen)) removalStatus(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A text field that suggests completions while the user types, without
/// restricting the value.
class SdkAutocomplete extends SdkCombobox {
  const SdkAutocomplete({
    super.key,
    required super.label,
    super.placeholder,
    super.triggerLabel,
    super.clearLabel,
    super.keepClearMounted,
    super.side,
    super.gap,
    super.alignOffset,
    super.collisionPadding,
    super.align,
    super.arrow,
    super.arrowPadding,
    super.header,
    super.empty,
    super.presentation,
    super.keepMounted,
    super.modality,
    super.onOpenChangeComplete,
    required AutocompleteController controller,
    super.observe,
    super.optionBuilder,
    super.popupWidth,
    super.required,
    super.requiredMessage,
    super.onSaved,
    super.announcement,
  }) : super(controller: controller);
}
