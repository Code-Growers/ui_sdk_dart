// Jaspr's HTML elements are lowercase classes (label, form, option, a, b,
// i, p, s...), so short parameter names here shadow them on purpose.
// ignore_for_file: avoid_types_as_parameter_names
import 'client_render.dart';
import 'announce.dart';
import 'field.dart' show SdkFieldScope;
import 'item_marks.dart';
import 'dom_observation.dart' show nativeObservationSections, observationSecret;

import 'dart:async';

import 'package:universal_web/js_interop.dart';

import 'option_groups.dart';
import 'hidden_options.dart';
import 'input_event.dart';
import 'shortcuts.dart' show appleShortcuts;
import 'choice_popup.dart';
import 'dom_tree.dart' show canUsePopupTrigger, pageLocale;
import 'list_results_status.dart';
import 'touch_press.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'controller_view.dart';
import 'primitive.dart' show PrimitiveScopeLookup, SdkObservationScope;

void _syncCompletion(
  AutocompleteController controller,
  web.HTMLInputElement input,
) {
  if (input.value != controller.query) input.value = controller.query;
  if (controller.completionStart case final start?) {
    input.setSelectionRange(start, controller.query.length);
  }
}

/// The touch press in progress in each suggestion list.
final _touchPresses = Expando<TouchPress>();

class SdkCombobox extends StatelessComponent {
  const SdkCombobox({
    super.key,
    required this.id,
    this.container,
    this.onOpenChangeComplete,
    required this.label,
    this.labelledBy,
    this.chipsLabel,
    this.chipsLabelledBy,
    this.collapseChips = false,
    this.chipEditorMinWidth = 64,
    this.chipsOverflowLabel,
    this.side = PopupSide.bottom,
    this.gap = 4,
    this.alignOffset = 0,
    this.collisionPadding = 4,
    this.anchorElement,
    this.align = PopupAlign.start,
    this.arrow,
    this.arrowPadding = 6,
    this.keepMounted = false,
    this.header,
    this.empty,
    this.optionBuilder,
    this.valueBuilder,
    this.maxLabels,
    this.getMoreLabel,
    this.formatList,
    this.presentation = PopupPresentation.popover,
    this.modality,
    required this.controller,
    this.observe = true,
    this.name,
    this.form,
    this.required = false,
    this.requiredMessage = 'Choose an option.',
    this.placeholder,
    this.triggerLabel,
    this.inputInPopup = false,
    this.clearLabel,
    this.keepClearMounted = false,
    this.announcement,
    this.removalAnnouncement,
    this.pendingAnnouncement = 'Loading',
  }) : assert(chipEditorMinWidth >= 0 && chipEditorMinWidth < double.infinity);
  final String? container;
  final void Function(bool)? onOpenChangeComplete;
  final PopupPresentation presentation;
  final PopupModality? modality;
  final PopupSide side;
  final double gap, alignOffset, collisionPadding, arrowPadding;
  final bool keepMounted;
  final Component? arrow, header, empty;
  final Component Function(SelectOption option, bool active, bool selected)?
  optionBuilder;
  final web.HTMLElement? Function()? anchorElement;
  final PopupAlign align;
  final String id, label;
  final String? labelledBy, chipsLabel, chipsLabelledBy;
  final bool collapseChips;
  final double chipEditorMinWidth;
  final String Function(List<String> hiddenLabels)? chipsOverflowLabel;

  /// Registers the field for agent observation. A typed primitive that hosts
  /// the field observes it instead.
  final bool observe;
  final SuggestionsController controller;
  final Component Function(ComboboxValue)? valueBuilder;
  final int? maxLabels;
  final String Function(int remaining)? getMoreLabel;
  final String Function(List<String> labels)? formatList;
  final String? name, placeholder, form, triggerLabel, clearLabel;
  final bool keepClearMounted;
  final bool inputInPopup;
  final bool required;
  final String requiredMessage;
  final String? Function(ListResultsAnnouncement)? announcement;

  /// Formats feedback when a selected chip is removed. Return null to silence it.
  final String? Function(String label)? removalAnnouncement;
  final String pendingAnnouncement;
  String optionId(String value) => '$id-option-${Uri.encodeComponent(value)}';
  @override
  Component build(BuildContext context) {
    final c = controller;
    if (kIsWeb) {
      c.hidesOption = optionsHiddenIn(
        () => web.document.getElementById('$id-list'),
        (value) => web.document.getElementById(optionId(value)),
      );
    }
    final popupEditor = inputInPopup && c is ComboboxController;
    final field = SdkFieldScope.of(context, id);
    final fieldLabel = field == null ? null : '$id-label';
    final anchorId = popupEditor ? '$id-trigger' : '$id-input';
    web.HTMLElement? getTrigger() =>
        web.document.getElementById('$id-trigger') as web.HTMLElement?;
    bool handle(bool Function() action) {
      final before = c is AutocompleteController ? c.submitRequest : 0;
      final handled = action();
      if (c is AutocompleteController && before != c.submitRequest) {
        final input =
            web.document.getElementById('$id-input') as web.HTMLInputElement?;
        if (input != null) {
          input.value = c.submittedText;
          input.setCustomValidity(
            required && c.submittedText.isEmpty && !c.readOnly && !c.disabled
                ? requiredMessage
                : '',
          );
          input.form?.requestSubmit();
        }
      }
      return handled;
    }

    bool restoringFocus = false;
    void pressTrigger(web.HTMLInputElement? input, {bool? highlightLast}) {
      if (c.disabled) return;
      restoringFocus = true;
      try {
        (input ?? (popupEditor ? getTrigger() : null))?.focus(
          web.FocusOptions(preventScroll: true),
        );
      } finally {
        restoringFocus = false;
      }
      c.pressTrigger(highlightLast: highlightLast);
    }

    final touchPress = _touchPresses[c] ??= TouchPress();
    final compactChips =
        !popupEditor && collapseChips && c is ComboboxController && c.multiple;
    int? visibleChipCount() => compactChips
        ? int.tryParse(
            web.document
                    .getElementById('$id-chips')
                    ?.getAttribute('data-visible-chips') ??
                '',
          )
        : null;

    String chipId(String value) => '$id-chip-${Uri.encodeComponent(value)}';
    void focusChip(String? value) {
      final target = web.document.getElementById(
        value == null ? '$id-input' : chipId(value),
      ) as web.HTMLElement?;
      (target ?? (popupEditor ? getTrigger() : null))?.focus(
        web.FocusOptions(preventScroll: true),
      );
    }

    bool isModal(bool sheet) =>
        modality == PopupModality.modal || (modality == null && sheet);
    void leaveField(web.Event event, bool sheet) {
      if (isModal(sheet)) return;
      final next = (event as web.FocusEvent).relatedTarget;
      bool inside(web.Element target) =>
          web.document.getElementById(id)?.contains(target) == true ||
          target
                  .closest('[data-anchor-owner]')
                  ?.getAttribute('data-anchor-owner') ==
              anchorId;
      if (next != null &&
          next.isA<web.Element>() &&
          inside(next as web.Element)) {
        return;
      }
      void leave() {
        final active = web.document.activeElement;
        if (c.isOpen && (active == null || !inside(active))) {
          c.dismiss(reason: SuggestionReason.focusOut);
        }
      }

      // A touch browser may blur the field before a tap's click on an item.
      if (next == null && touchPress.hold(leave)) return;
      if (next == null && popupEditor) {
        // Moving the open editor to a portal can fire blur while its DOM node is detached.
        scheduleMicrotask(leave);
        return;
      }
      c.dismiss(reason: SuggestionReason.focusOut);
    }

    Component editor(
      bool mirror,
      bool sheet,
      void Function(web.Event) press, {
      GlobalNodeKey<web.HTMLInputElement>? key,
    }) => input(
      key: key,
      id: mirror ? '$id-sheet-input' : '$id-input',
      type: InputType.text,
      name: !mirror && c is AutocompleteController ? name : null,
      value: c.query,
      disabled: c.disabled,
      attributes: {
        'role': 'combobox',
        if (!mirror && !popupEditor) ...?field?.attributes,
        if (!mirror && !popupEditor) 'data-field-control': '',
        if (compactChips && !mirror)
          'style':
              'flex:1 1 0;width:0;min-width:min(100%,${chipEditorMinWidth}px);box-sizing:border-box',
        'aria-label': label,
        if (popupEditor ? labelledBy : labelledBy ?? fieldLabel case final ids?)
          'aria-labelledby': ids,
        'aria-expanded': '${c.isOpen}',
        if (c.isOpen) 'aria-controls': '$id-list',
        'aria-autocomplete': c is AutocompleteController && c.inlineComplete
            ? 'both'
            : 'list',
        'autocomplete': 'off',
        if (c.active case final v? when c.isOpen)
          'aria-activedescendant': optionId(v),
        if (!mirror && form != null) 'form': form!,
        if (required) 'aria-required': 'true',
        if (!popupEditor && !mirror && required && !c.hasValue && !c.readOnly)
          'required': '',
        if (c.readOnly) 'readonly': '',
        if (placeholder != null) 'placeholder': placeholder!,
      },
      events: {
        'input': (e) {
          final input = e.currentTarget as web.HTMLInputElement;
          if (c is AutocompleteController) {
            final kind = e.isA<web.InputEvent>()
                ? (e as web.InputEvent).inputType
                : '';
            c.edit(
              input.value,
              composing: isDeferredListInput(e),
              insertionAtEnd:
                  !isComposingInput(e) &&
                  kind.startsWith('insert') &&
                  kind != 'insertReplacementText' &&
                  input.selectionEnd == input.value.length,
            );
            _syncCompletion(c, input);
          } else {
            (c as ComboboxController).edit(
              input.value,
              composing: isDeferredListInput(e),
              searching: popupEditor,
            );
            if (input.value != c.query) input.value = c.query;
          }
        },
        'compositionend': (e) {
          final input = e.currentTarget as web.HTMLInputElement;
          c.endComposition(input.value);
          if (input.value != c.query) input.value = c.query;
        },
        if (c is AutocompleteController && c.openOnFocus)
          'focus': (_) {
            if (!mirror && !restoringFocus) c.show();
          },
        'click': press,
        'keydown': (e) {
          // A keydown with no key, like the one autofill sends, isn't a key.
          if (!isKeyEvent(e)) return;
          final k = e as web.KeyboardEvent;
          if (k.isComposing) return;
          if (!mirror &&
              !popupEditor &&
              c is ComboboxController &&
              (k.key == 'ArrowLeft' || k.key == 'ArrowRight')) {
            final input = k.currentTarget as web.HTMLInputElement;
            final chip = c.chipFromEditor(
              k.key,
              visibleCount: visibleChipCount(),
              rtl: web.window.getComputedStyle(input).direction == 'rtl',
              atStart: input.selectionStart == 0 && input.selectionEnd == 0,
            );
            if (chip != null) {
              k.preventDefault();
              focusChip(chip);
              return;
            }
          }
          if (k.key == 'Tab' && c.isOpen && isModal(sheet)) return;
          if (handle(
            () => c.handleKey(
              k.key,
              alt: k.altKey,
              meta: k.metaKey,
              control: k.ctrlKey,
              shift: k.shiftKey,
              apple: appleShortcuts,
            ),
          )) {
            k.preventDefault();
            k.stopPropagation();
            if (c is AutocompleteController) {
              _syncCompletion(c, k.currentTarget as web.HTMLInputElement);
            }
          }
        },
      },
    );
    ComboboxValue currentValue() => (c as ComboboxController).describeValue(
      maxLabels: maxLabels,
      getMoreLabel: getMoreLabel,
      formatList: formatList,
    );
    Component buildTrigger(GlobalNodeKey<web.HTMLInputElement> editorKey) {
      final value = popupEditor ? currentValue() : null;
      final text = value == null
          ? triggerLabel!
          : value.labels.isEmpty
          ? placeholder ?? triggerLabel ?? label
          : value.label;
      return button(
        id: '$id-trigger',
        type: ButtonType.button,
        disabled: c.disabled,
        attributes: {
          if (!popupEditor) 'tabindex': '-1',
          if (popupEditor) ...{
            ...?field?.attributes,
            'data-field-control': '',
            if (triggerLabel != null || fieldLabel == null)
              'aria-label': triggerLabel ?? label
            else
              'aria-labelledby': '$fieldLabel $id-trigger',
            'aria-haspopup': 'listbox',
          },
          'aria-expanded': '${c.isOpen}',
          if (c.isOpen) 'aria-controls': '$id-list',
          if (c.readOnly) 'data-readonly': '',
          if (c.disabled) 'data-disabled': '',
          if (required) 'data-required': '',
          c.isOpen ? 'data-open' : 'data-closed': '',
        },
        events: {
          'pointerdown': (event) => event.preventDefault(),
          'mousedown': (event) => event.preventDefault(),
          'click': (_) => pressTrigger(editorKey.currentNode),
          if (c is ComboboxController)
            'keydown': (event) {
              if (!isKeyEvent(event)) return;
              final key = (event as web.KeyboardEvent).key;
              if (c.isOpen || (key != 'ArrowUp' && key != 'ArrowDown')) return;
              event.preventDefault();
              pressTrigger(
                editorKey.currentNode,
                highlightLast: key == 'ArrowUp',
              );
            },
        },
        [
          if (popupEditor && valueBuilder != null)
            valueBuilder!(value!)
          else
            Component.text(text),
        ],
      );
    }

    return ControllerView<Object?>(
      controller: c,
      builder: () => _SuggestionForm(
        id: id,
        popupEditor: popupEditor,
        removalAnnouncement: removalAnnouncement,
        label: label,
        placeholder: placeholder,
        controller: c,
        observe: observe,
        required: required,
        requiredMessage: requiredMessage,
        presentation: presentation,
        markup: (value) => switch (c.agentOption(value)) {
          null => null,
          final option => (
            element: web.document.getElementById(optionId(option.value)),
            build: () => optionBuilder?.call(
              option,
              false,
              c is ComboboxController && c.selected.contains(option.value),
            ),
          ),
        },
        builder: (sheet, editorKey, mirrorKey, pressEditor, copies) => div(
          id: id,
          attributes: {'data-suggestions': ''},
          events: {'focusout': (event) => leaveField(event, sheet)},
          [
            copies,
            if (!popupEditor && c is ComboboxController && valueBuilder != null)
              valueBuilder!(currentValue()),
            if (c is ComboboxController && c.multiple)
              _ChipToolbar(
                editor: editorKey,
                fieldLabel: label,
                fieldLabelledBy: labelledBy,
                label: chipsLabel,
                labelledBy: chipsLabelledBy,
                id: '$id-chips',
                options: c.selectedOptions,
                inlineEditor: compactChips
                    ? editor(false, sheet, pressEditor, key: editorKey)
                    : null,
                reserve: chipEditorMinWidth,
                overflowLabel: chipsOverflowLabel,
                buildChip: (o, hidden) => div(
                  key: ValueKey(o.value),
                  id: chipId(o.value),
                  attributes: {
                    'role': 'group',
                    if (hidden) 'hidden': '',
                    if (compactChips) 'style': 'flex:none;white-space:nowrap',
                    'aria-label': o.label,
                    'tabindex': '-1',
                    'data-value': o.value,
                    if (c.disabled) 'aria-disabled': 'true',
                    if (c.disabled || c.readOnly) 'data-disabled': '',
                  },
                  events: {
                    'keydown': (event) {
                      // A keydown with no key, like the one autofill sends, isn't a key.
                      if (!isKeyEvent(event)) return;
                      final key = event as web.KeyboardEvent;
                      if (!key.isComposing &&
                          c.handleChipKey(
                            o.value,
                            key.key,
                            visibleCount: visibleChipCount(),
                            rtl:
                                web.window
                                    .getComputedStyle(
                                      key.currentTarget as web.Element,
                                    )
                                    .direction ==
                                'rtl',
                            focus: focusChip,
                          )) {
                        key.preventDefault();
                        key.stopPropagation();
                      }
                    },
                  },
                  [
                    button(
                      type: ButtonType.button,
                      disabled: c.disabled || c.readOnly,
                      attributes: {
                        'aria-label': 'Remove ${o.label}',
                        'tabindex': '-1',
                      },
                      events: {
                        'pointerdown': (event) => event.preventDefault(),
                        'mousedown': (event) => event.preventDefault(),
                        'click': (_) {
                          c.remove(o.value);
                          focusChip(null);
                        },
                      },
                      [.text(o.label)],
                    ),
                  ],
                ),
              ),
            if (!compactChips && !popupEditor)
              editor(false, sheet, pressEditor, key: editorKey),
            if (popupEditor || triggerLabel != null) buildTrigger(editorKey),
            if (clearLabel != null && (keepClearMounted || c.showClearButton))
              button(
                id: '$id-clear',
                type: ButtonType.button,
                disabled: c.disabled,
                attributes: {
                  if (c is AutocompleteController) 'tabindex': '-1',
                  if (c.readOnly || c.disabled) 'data-disabled': '',
                },
                events: {
                  'pointerdown': (event) => event.preventDefault(),
                  'mousedown': (event) => event.preventDefault(),
                  'click': (_) {
                    if (c.disabled) return;
                    c.pressClear();
                    (editorKey.currentNode ??
                            (popupEditor ? getTrigger() : null))
                        ?.focus(web.FocusOptions(preventScroll: true));
                  },
                },
                [Component.text(clearLabel!)],
              ),
            ChoicePopup(
              onOpenChangeComplete: onOpenChangeComplete,
              container: container,
              anchorId: anchorId,
              controlsId: '$id-list',
              activeOptionId: c.active == null ? null : optionId(c.active!),
              triggerId: popupEditor || triggerLabel == null
                  ? null
                  : '$id-trigger',
              ownerId: id,
              sheet: sheet,
              modality: modality,
              keepMounted: keepMounted,
              label: label,
              onDismiss: (reason) => c.dismiss(
                escape: reason == PopupReason.escapeKey,
                reason: switch (reason) {
                  PopupReason.anchorHidden => SuggestionReason.anchorHidden,
                  PopupReason.outsidePress => SuggestionReason.outsidePress,
                  PopupReason.swipe => SuggestionReason.swipe,
                  PopupReason.back => SuggestionReason.back,
                  _ => SuggestionReason.dismiss,
                },
              ),
              onFocusOut: (event) {
                // A local panel already bubbles to the field root.
                if (web.document
                        .getElementById(id)
                        ?.contains(event.currentTarget as web.Node) !=
                    true) {
                  leaveField(event, sheet);
                }
              },
              onRestoreFocus: (restore) {
                restoringFocus = true;
                try {
                  restore();
                } finally {
                  restoringFocus = false;
                }
              },
              open: c.isOpen,
              more: c.hasMore && c.status == AsyncOptionsStatus.idle,
              loadMore: c.loadMore,
              side: side,
              align: align,
              gap: gap,
              alignOffset: alignOffset,
              collisionPadding: collisionPadding,
              anchorElement: anchorElement,
              arrow: arrow,
              arrowPadding: arrowPadding,
              children: [
                if (header case final head?) head,
                if (popupEditor)
                  editor(false, sheet, pressEditor, key: editorKey)
                else if (isModal(sheet) && c.isOpen)
                  editor(true, sheet, pressEditor, key: mirrorKey),
                div(
                  id: '$id-list',
                  events: {'pointerdown': touchPress.start},
                  attributes: {
                    'role': 'listbox',
                    if (c.status == AsyncOptionsStatus.loading)
                      'aria-busy': 'true',
                    // The list takes the name its field has.
                    'aria-label': label,
                    if (labelledBy ?? fieldLabel case final ids?)
                      'aria-labelledby': ids,
                    if (!c.isOpen) 'hidden': '',
                    if (c.multiple) 'aria-multiselectable': 'true',
                  },
                  [
                    ...renderOptionGroups(
                      id,
                      c.listRows,
                      (o) => div(
                        id: optionId(o.value),
                        attributes: {
                          'role': 'option',
                          if (o is ComboboxCreateOption) ...{
                            'data-slot': 'create',
                            if (o.pending) 'aria-busy': 'true',
                            if (o.pending) 'data-pending': '',
                          },
                          ...optionSelectionAttributes(
                            o,
                            c.selected.contains(o.value),
                          ),
                          if (c.active == o.value) 'data-active': '',
                          if (c.blocked(o)) 'aria-disabled': 'true',
                        },
                        events: {
                          'pointermove': (event) {
                            if ((event as web.PointerEvent).pointerType !=
                                'touch') {
                              c.hover(o.value);
                            }
                          },
                          'mousedown': (e) => e.preventDefault(),
                          'click': (_) => handle(() => c.choose(o.value)),
                        },
                        [
                          optionBuilder?.call(
                                o,
                                c.active == o.value,
                                o is SelectAllOption
                                    ? o.checked
                                    : c.selected.contains(o.value),
                              ) ??
                              Component.text(o.label),
                        ],
                      ),
                    ),
                  ],
                ),
                if (c.status == AsyncOptionsStatus.idle &&
                    c.visible.isEmpty &&
                    empty != null)
                  listEmptyStatus(empty!),
                if (c.isOpen)
                  span(
                    attributes: {
                      if (c.status == AsyncOptionsStatus.error ||
                          c.status == AsyncOptionsStatus.loading &&
                              c.filterQuery.trim().isEmpty)
                        'role': 'status',
                    },
                    [
                      .text(switch (c.status) {
                        AsyncOptionsStatus.loading => 'Loading',
                        AsyncOptionsStatus.error => 'Unable to load results',
                        _ => '${c.visible.length} results',
                      }),
                    ],
                  ),
                if (c is ComboboxController && c.hasCreate)
                  span(
                    attributes: const {
                      'role': 'status',
                      'aria-atomic': 'true',
                      'data-slot': 'create-status',
                      'style': 'position:absolute;clip-path:inset(50%);width:1px;height:1px;overflow:hidden',
                    },
                    [.text(c.announceCreatePending ? pendingAnnouncement : '')],
                  ),
                ListResultsStatus(
                  c.isOpen && c.status != AsyncOptionsStatus.error
                      ? (
                          query: c.filterQuery,
                          count: c.visible.length,
                          loading: c.status == AsyncOptionsStatus.loading,
                        )
                      : null,
                  hasEmptyPart: empty != null,
                  describe: announcement,
                ),
              ],
            ),
            if (popupEditor)
              input(
                id: '$id-validation',
                type: required ? InputType.text : InputType.hidden,
                value: c.hasValue ? '1' : '',
                disabled: c.disabled,
                attributes: {
                  if (required && !c.readOnly) 'required': '',
                  if (form != null) 'form': form!,
                  'tabindex': '-1',
                  'aria-hidden': 'true',
                  'style': 'position:absolute;width:1px;height:1px;clip-path:inset(50%);overflow:hidden;pointer-events:none',
                },
                events: {
                  'invalid': (event) {
                    event.preventDefault();
                    getTrigger()?.focus();
                  },
                },
              ),
            if (name != null && c is ComboboxController)
              for (final v in c.selected)
                input(
                  type: InputType.hidden,
                  name: name,
                  value: v,
                  attributes: {if (form != null) 'form': form!},
                  disabled: c.disabled,
                ),
          ],
        ),
      ),
    );
  }
}

class SdkAutocomplete extends SdkCombobox {
  const SdkAutocomplete({
    super.key,
    required super.id,
    required super.label,
    super.labelledBy,
    super.side,
    super.gap,
    super.alignOffset,
    super.collisionPadding,
    super.anchorElement,
    super.align,
    super.arrow,
    super.arrowPadding,
    super.keepMounted,
    super.header,
    super.empty,
    super.optionBuilder,
    super.presentation,
    super.modality,
    super.container,
    super.onOpenChangeComplete,
    required AutocompleteController controller,
    super.observe,
    super.name,
    super.form,
    super.required,
    super.requiredMessage,
    super.placeholder,
    super.triggerLabel,
    super.clearLabel,
    super.keepClearMounted,
    super.announcement,
  }) : super(controller: controller);
}

class _ChipToolbar extends StatefulComponent {
  const _ChipToolbar({
    required this.editor,
    required this.fieldLabel,
    this.fieldLabelledBy,
    this.label,
    this.labelledBy,
    required this.id,
    required this.options,
    required this.buildChip,
    required this.reserve,
    this.inlineEditor,
    this.overflowLabel,
  });
  final String id;
  final List<SelectOption> options;
  final Component Function(SelectOption, bool) buildChip;
  final Component? inlineEditor;
  final double reserve;
  final String Function(List<String>)? overflowLabel;
  final GlobalNodeKey<web.HTMLInputElement> editor;
  final String fieldLabel;
  final String? fieldLabelledBy, label, labelledBy;

  @override
  State<_ChipToolbar> createState() => _ChipToolbarState();
}

class _ChipToolbarState extends State<_ChipToolbar> {
  web.HTMLInputElement? observed;
  web.MutationObserver? observer;
  (String?, String?)? fieldName;

  final root = GlobalNodeKey<web.HTMLElement>();
  final overflow = GlobalNodeKey<web.HTMLElement>();
  final widths = <web.Element, double>{};
  final watched = <web.Element>{};
  web.ResizeObserver? sizes;
  int? visible, frame;
  double? available;

  void scheduleFit() {
    frame ??= web.window.requestAnimationFrame(
      ((num _) {
        frame = null;
        final el = root.currentNode;
        if (!mounted ||
            el == null ||
            available == null ||
            component.inlineEditor == null) {
          return;
        }
        final rows = el.querySelectorAll(':scope > [data-value]');
        final gap =
            double.tryParse(
              web.window.getComputedStyle(el).columnGap.replaceAll('px', ''),
            ) ??
            0;
        final next = comboboxChipsThatFit(
          available: available!,
          gap: gap,
          reserve: component.reserve,
          overflow: widths[overflow.currentNode] ?? 0,
          widths: [for (var i = 0; i < rows.length; i++) widths[rows.item(i)]],
        );
        if (next != visible) {
          final active = el.ownerDocument?.activeElement;
          if (active != null) {
            for (var i = next; i < rows.length; i++) {
              if (rows.item(i)!.contains(active)) {
                component.editor.currentNode?.focus(
                  web.FocusOptions(preventScroll: true),
                );
                break;
              }
            }
          }
          setState(() => visible = next);
        }
      }).toJS,
    );
  }

  @override
  void didUpdateComponent(_ChipToolbar oldComponent) {
    super.didUpdateComponent(oldComponent);
    final count = visible;
    if (!kIsWeb || count == null || component.inlineEditor == null) return;
    final el = root.currentNode;
    final chip = el?.ownerDocument?.activeElement?.closest('[data-value]');
    if (chip == null || chip.parentElement != el) return;
    final focused = chip.getAttribute('data-value');
    if (component.options
        .skip(count)
        .any((option) => option.value == focused)) {
      component.editor.currentNode?.focus(
        web.FocusOptions(preventScroll: true),
      );
    }
  }

  void observeSizes() {
    final el = root.currentNode;
    final indicator = overflow.currentNode;
    if (component.inlineEditor == null || el == null || indicator == null) {
      sizes?.disconnect();
      watched.clear();
      widths.clear();
      available = null;
      visible = null;
      return;
    }
    sizes ??= web.ResizeObserver(
      ((JSArray<web.ResizeObserverEntry> entries, web.ResizeObserver _) {
        for (final entry in entries.toDart) {
          if (entry.target == el) {
            available = entry.contentRect.width;
          } else if (watched.contains(entry.target)) {
            final width =
                entry.borderBoxSize.toDart.firstOrNull?.inlineSize ??
                entry.contentRect.width;
            if (width > 0) widths[entry.target] = width;
          }
        }
        scheduleFit();
      }).toJS,
    );
    final rows = el.querySelectorAll(':scope > [data-value]');
    final current = {
      el,
      indicator,
      for (var i = 0; i < rows.length; i++) rows.item(i) as web.Element,
    };
    for (final old in watched.difference(current)) {
      sizes!.unobserve(old);
      widths.remove(old);
    }
    for (final added in current.difference(watched)) {
      sizes!.observe(
        added,
        web.ResizeObserverOptions(
          box: added == el ? 'content-box' : 'border-box',
        ),
      );
    }
    watched
      ..clear()
      ..addAll(current);
    scheduleFit();
  }

  void readName() {
    if (!mounted) return;
    final next = (
      observed?.getAttribute('aria-label'),
      observed?.getAttribute('aria-labelledby'),
    );
    if (fieldName != next) setState(() => fieldName = next);
  }

  void bind() {
    if (!mounted) return;
    observeSizes();
    final editor = component.editor.currentNode;
    if (editor == observed) return;
    observer?.disconnect();
    observed = editor;
    if (editor != null) {
      observer ??= web.MutationObserver((() => readName()).toJS);
      observer!.observe(
        editor,
        web.MutationObserverInit(
          attributes: true,
          attributeFilter: ['aria-label'.toJS, 'aria-labelledby'.toJS].toJS,
        ),
      );
    }
    readName();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) context.binding.addPostFrameCallback(bind);
    final field =
        fieldName ?? (component.fieldLabel, component.fieldLabelledBy);
    final ids =
        component.labelledBy ?? (component.label == null ? field.$2 : null);
    final compact = component.inlineEditor != null;
    final count = compact
        ? (visible ?? component.options.length).clamp(
            0,
            component.options.length,
          )
        : component.options.length;
    final hidden = [
      for (final option in component.options.skip(count)) option.label,
    ];
    return div(
      key: root,
      id: component.id,
      attributes: {
        'role': 'toolbar',
        if (compact)
          'style':
              'display:flex;align-items:center;min-width:0;overflow:hidden',
        if (compact) 'data-visible-chips': '$count',
        'aria-orientation': 'horizontal',
        'aria-label': component.label ?? field.$1 ?? component.fieldLabel,
        if (ids != null) 'aria-labelledby': ids,
      },
      events: {
        'pointerdown': (event) {
          if (event.target != event.currentTarget) return;
          event.preventDefault();
          component.editor.currentNode?.focus(
            web.FocusOptions(preventScroll: true),
          );
        },
      },
      [
        for (final (index, option) in component.options.indexed)
          component.buildChip(option, index >= count),
        if (compact)
          span(
            key: overflow,
            attributes: {
              'data-slot': 'chips-overflow',
              if (hidden.isEmpty) 'hidden': '',
              'style':
                  'flex:none;max-width:max(0px,calc(100% - ${component.reserve}px));overflow:hidden;white-space:nowrap',
            },
            [
              .text(
                component.overflowLabel?.call(List.unmodifiable(hidden)) ??
                    '+${hidden.length} more',
              ),
            ],
          ),
        ?component.inlineEditor,
      ],
    );
  }

  @override
  void dispose() {
    observer?.disconnect();
    sizes?.disconnect();
    if (frame case final id?) web.window.cancelAnimationFrame(id);
    super.dispose();
  }
}

class _SuggestionForm extends StatefulComponent {
  const _SuggestionForm({
    required this.id,
    required this.popupEditor,
    this.removalAnnouncement,
    required this.label,
    this.placeholder,
    required this.controller,
    required this.observe,
    required this.required,
    required this.requiredMessage,
    required this.builder,
    required this.presentation,
    required this.markup,
  });

  /// What the page shows for the option an agent's step names.
  final ItemMarkup? Function(String value) markup;
  final String? Function(String label)? removalAnnouncement;
  final String id, label, requiredMessage;
  final bool popupEditor;
  final String? placeholder;
  final bool required;
  final bool observe;
  final SuggestionsController controller;
  final Component Function(
    bool sheet,
    GlobalNodeKey<web.HTMLInputElement> editorKey,
    GlobalNodeKey<web.HTMLInputElement> mirrorKey,
    void Function(web.Event) pressEditor,
    Component copies,
  )
  builder;
  final PopupPresentation presentation;
  @override
  State<_SuggestionForm> createState() => _SuggestionFormState();
}

class _SuggestionFormState extends State<_SuggestionForm> {
  final editorKey = GlobalNodeKey<web.HTMLInputElement>();
  final mirrorKey = GlobalNodeKey<web.HTMLInputElement>();
  (web.HTMLInputElement?, web.HTMLInputElement?, String, int?)? _completion;
  final observation = ValueObservationBinding<Object?>();
  final marks = ItemMarks();

  // The options an agent's step picks or takes out, on the page or not.
  Future<AgentItemMarks> readMarks(Set<String> values, String? region) =>
      marks.read({
        for (final value in values) value: [?component.markup(value)],
      }, region: region);

  /// The typed primitive that hosts the field and observes it instead.
  ObservationPlacement? host(BuildContext context) {
    final c = component.controller;
    final combobox = comboboxPrimitive.maybeOf(context);
    if (identical(combobox?.api.controller, c)) return combobox;
    final autocomplete = autocompletePrimitive.maybeOf(context);
    return identical(autocomplete?.api.controller, c) ? autocomplete : null;
  }

  web.HTMLElement? namedControl;
  web.MutationObserver? nameObserver;

  void syncListName() {
    if (!mounted) return;
    final control = input ?? trigger;
    if (control != namedControl) {
      nameObserver?.disconnect();
      namedControl = control;
      if (control != null) {
        nameObserver ??= web.MutationObserver(syncListName.toJS);
        nameObserver!.observe(
          control,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['aria-label'.toJS, 'aria-labelledby'.toJS].toJS,
          ),
        );
      }
    }
    final list = control?.ownerDocument?.getElementById('${component.id}-list');
    if (control == null || list == null) return;
    final label = control.getAttribute('aria-label') ?? component.label;
    if (list.getAttribute('aria-label') != label) {
      list.setAttribute('aria-label', label);
    }
    final ids = control.getAttribute('aria-labelledby');
    if (ids == null) {
      list.removeAttribute('aria-labelledby');
    } else if (list.getAttribute('aria-labelledby') != ids) {
      list.setAttribute('aria-labelledby', ids);
    }
  }

  bool wasOpen = false;
  bool focusOnOpen = false, returnToTrigger = false;
  web.HTMLElement? get trigger => kIsWeb && component.popupEditor
      ? web.document.getElementById('${component.id}-trigger')
            as web.HTMLElement?
      : null;
  web.HTMLInputElement? get formControl => component.popupEditor
      ? web.document.getElementById('${component.id}-validation')
            as web.HTMLInputElement?
      : input;
  late bool sheet = component.presentation == PopupPresentation.sheet;
  void announceRemoval(String label) {
    if (!kIsWeb) return;
    final formatter = component.removalAnnouncement;
    final message = formatter == null ? '$label removed' : formatter(label);
    if (message != null) announce(message, document: input?.ownerDocument);
  }

  void syncPresentation() {
    final open = component.controller.isOpen;
    if (open && !wasOpen) sheet = component.presentation.resolvesToSheet;
    if (kIsWeb && component.popupEditor && wasOpen != open) {
      focusOnOpen = open;
      returnToTrigger = !open && web.document.activeElement == input;
    }
    wasOpen = open;
  }

  @override
  void didUpdateComponent(_SuggestionForm old) {
    super.didUpdateComponent(old);
    if (kIsWeb &&
        old.popupEditor != component.popupEditor &&
        component.controller.isOpen) {
      final active = web.document.activeElement;
      if (active == input || active == mirrorKey.currentNode) {
        focusOnOpen = true;
      }
    }
    if (old.controller != component.controller) {
      if (old.controller case final ComboboxController c) {
        c.removeChipRemovalListener(announceRemoval);
      }
      if (component.controller case final ComboboxController c) {
        c.addChipRemovalListener(announceRemoval);
      }
      old.controller.removeListener(syncPresentation);
      if (rendersOnClient(context)) {
        component.controller.addListener(syncPresentation);
      }
      wasOpen = false;
      syncPresentation();
    }
  }

  web.HTMLInputElement? get input => editorKey.currentNode;
  web.Document? labelDocument;
  web.Element? labelTarget;
  Timer? labelTimer;

  late final trackLabelClick = ((web.Event event) {
    final origin = event.composedPath().toDart.firstOrNull;
    if (origin == null || !origin.isA<web.Element>()) return;
    final target = origin as web.Element;
    final label = target.closest('label');
    if (label == null || !label.isA<web.HTMLLabelElement>()) return;
    final control = (label as web.HTMLLabelElement).control;
    if (control == null ||
        control == target ||
        (control != input && control != mirrorKey.currentNode)) {
      return;
    }
    labelTarget = control;
    labelTimer?.cancel();
    labelTimer = Timer(Duration.zero, () => labelTarget = null);
  }).toJS;

  void bindLabelClicks(web.Document? doc) {
    if (labelDocument == doc) return;
    labelDocument?.removeEventListener('click', trackLabelClick, true.toJS);
    labelDocument = doc;
    doc?.addEventListener('click', trackLabelClick, true.toJS);
  }

  void pressEditor(web.Event event) {
    if (event.currentTarget == labelTarget) {
      labelTarget = null;
      return;
    }
    component.controller.show();
  }

  void syncEditors() {
    if (!mounted) return;
    final c = component.controller;
    bindLabelClicks(c is ComboboxController ? input?.ownerDocument : null);
    syncListName();
    // The value's labels join in English on the server and in the first
    // client render, then in the page's language once a part binds.
    if (c is ComboboxController) {
      if ((trigger ?? input) case final bound?) {
        c.setValueLocale(pageLocale(bound));
      }
    }
    if (c is AutocompleteController && c.inlineComplete) {
      final mirror = mirrorKey.currentNode;
      final next = (input, mirror, c.query, c.completionStart);
      if (_completion != next) {
        _completion = next;
        if (c.completionStart != null) {
          if (input case final anchor?) _syncCompletion(c, anchor);
          if (mirror != null) _syncCompletion(c, mirror);
        }
      }
    }
    if (focusOnOpen && c.isOpen && input?.isConnected == true) {
      focusOnOpen = false;
      (mirrorKey.currentNode ?? input)?.focus(
        web.FocusOptions(preventScroll: true),
      );
    } else if (returnToTrigger && !c.isOpen) {
      returnToTrigger = false;
      final active = web.document.activeElement;
      if (active == null || active == web.document.body || active == input) {
        trigger?.focus(web.FocusOptions(preventScroll: true));
      }
    }
    formControl?.setCustomValidity(
      component.required && !c.hasValue && !c.disabled && !c.readOnly
          ? component.requiredMessage
          : '',
    );
  }

  late final reset = ((web.Event e) {
    if (e.target != formControl?.form) return;
    scheduleMicrotask(() {
      if (!mounted || e.defaultPrevented) return;
      final c = component.controller;
      c.reset();
      input?.value = c.query;
      syncEditors();
    });
  }).toJS;
  @override
  void initState() {
    super.initState();
    if (component.controller case final ComboboxController c) {
      c.addChipRemovalListener(announceRemoval);
    }
    if (rendersOnClient(context)) {
      component.controller.addListener(syncPresentation);
    }
    syncPresentation();
    if (kIsWeb) web.document.addEventListener('reset', reset, true.toJS);
  }

  @override
  void dispose() {
    observation.dispose();
    nameObserver?.disconnect();
    labelTimer?.cancel();
    if (kIsWeb) bindLabelClicks(null);
    if (component.controller case final ComboboxController c) {
      c.removeChipRemovalListener(announceRemoval);
    }
    component.controller.removeListener(syncPresentation);
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) context.binding.addPostFrameCallback(syncEditors);
    if (kIsWeb) {
      final reader = component.observe ? observation : host(context);
      reader?.readItemMarks = (values) =>
          readMarks(values, reader.surroundingConfirm?.call());
    }
    component.controller.bindObservation(
      observation,
      component.observe
          ? SdkObservationScope.of(context, placement: observation)
          : null,
      label: component.label,
      resolvePlaceholder: () => kIsWeb && input != null
          ? input?.getAttribute('placeholder')
          : component.placeholder,
      resolveSecret: () => observationSecret(trigger ?? input),
      resolveSections: () => nativeObservationSections(trigger ?? input),
      unavailable: () => kIsWeb && !canUsePopupTrigger(trigger ?? input),
    );
    return component.builder(
      sheet,
      editorKey,
      mirrorKey,
      pressEditor,
      marks.copies,
    );
  }
}
