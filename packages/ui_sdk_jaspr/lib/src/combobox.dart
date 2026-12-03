import 'announce.dart';
import 'dom_observation.dart' show nativeObservationSections, observationSecret;

import 'dart:async';

import 'package:universal_web/js_interop.dart';

import 'option_groups.dart';
import 'input_event.dart';
import 'shortcuts.dart' show appleShortcuts;
import 'choice_popup.dart';
import 'dom_tree.dart' show canUsePopupTrigger;
import 'list_results_status.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'controller_view.dart';
import 'primitive.dart' show SdkObservationScope;

void _syncCompletion(
  AutocompleteController controller,
  web.HTMLInputElement input,
) {
  if (input.value != controller.query) input.value = controller.query;
  if (controller.completionStart case final start?) {
    input.setSelectionRange(start, controller.query.length);
  }
}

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
    this.name,
    this.form,
    this.required = false,
    this.requiredMessage = 'Choose an option.',
    this.placeholder,
    this.triggerLabel,
    this.clearLabel,
    this.keepClearMounted = false,
    this.announcement,
    this.removalAnnouncement,
  });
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
  final SuggestionsController controller;
  final Component Function(ComboboxValue)? valueBuilder;
  final int? maxLabels;
  final String Function(int remaining)? getMoreLabel;
  final String Function(List<String> labels)? formatList;
  final String? name, placeholder, form, triggerLabel, clearLabel;
  final bool keepClearMounted;
  final bool required;
  final String requiredMessage;
  final String? Function(ListResultsAnnouncement)? announcement;

  /// Formats feedback when a selected chip is removed. Return null to silence it.
  final String? Function(String label)? removalAnnouncement;
  String optionId(String value) => '$id-option-${Uri.encodeComponent(value)}';
  @override
  Component build(BuildContext context) {
    final c = controller;
    bool handle(bool Function() action) {
      final before = c is AutocompleteController ? c.submitRequest : 0;
      final handled = action();
      if (c is AutocompleteController && before != c.submitRequest) {
        final input =
            web.document.getElementById('$id-input') as web.HTMLInputElement?;
        if (input != null) {
          input.value = c.query;
          input.setCustomValidity(
            required && !c.hasValue && !c.readOnly && !c.disabled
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
        input?.focus(web.FocusOptions(preventScroll: true));
      } finally {
        restoringFocus = false;
      }
      c.pressTrigger(highlightLast: highlightLast);
    }

    String chipId(String value) => '$id-chip-${Uri.encodeComponent(value)}';
    void focusChip(String? value) {
      final target = web.document.getElementById(
        value == null ? '$id-input' : chipId(value),
      ) as web.HTMLElement?;
      target?.focus(web.FocusOptions(preventScroll: true));
    }

    bool isModal(bool sheet) =>
        modality == PopupModality.modal || (modality == null && sheet);
    void leaveField(web.Event event, bool sheet) {
      if (isModal(sheet)) return;
      final next = (event as web.FocusEvent).relatedTarget;
      if (next != null &&
          next.isA<web.Node>() &&
          web.document.getElementById(id)?.contains(next as web.Node) == true)
        return;
      c.dismiss();
    }

    Component editor(
      bool mirror,
      bool sheet, {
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
        'aria-label': label,
        if (labelledBy != null) 'aria-labelledby': labelledBy!,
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
        if (!mirror && required && !c.hasValue && !c.readOnly) 'required': '',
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
            c.edit(input.value, composing: isDeferredListInput(e));
            if (input.value != c.query) input.value = c.query;
          }
        },
        'compositionend': (e) =>
            c.endComposition((e.currentTarget as web.HTMLInputElement).value),
        if (c is AutocompleteController && c.openOnFocus)
          'focus': (_) {
            if (!mirror && !restoringFocus) c.show();
          },
        'click': (_) => c.show(),
        'blur': (event) => leaveField(event, sheet),
        'keydown': (e) {
          final k = e as web.KeyboardEvent;
          if (k.isComposing) return;
          if (!mirror &&
              c is ComboboxController &&
              (k.key == 'ArrowLeft' || k.key == 'ArrowRight')) {
            final input = k.currentTarget as web.HTMLInputElement;
            final chip = c.chipFromEditor(
              k.key,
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
    return ControllerView<Object?>(
      controller: c,
      builder: () => _SuggestionForm(
        removalAnnouncement: removalAnnouncement,
        label: label,
        placeholder: placeholder,
        controller: c,
        required: required,
        requiredMessage: requiredMessage,
        presentation: presentation,
        builder: (sheet, editorKey, mirrorKey) => div(
          id: id,
          attributes: {'data-suggestions': ''},
          [
            if (valueBuilder case final buildValue?
                when c is ComboboxController)
              buildValue(
                c.describeValue(
                  maxLabels: maxLabels,
                  getMoreLabel: getMoreLabel,
                  formatList: formatList,
                ),
              ),
            if (c is ComboboxController && c.multiple)
              _ChipToolbar(
                editor: editorKey,
                fieldLabel: label,
                fieldLabelledBy: labelledBy,
                label: chipsLabel,
                labelledBy: chipsLabelledBy,
                children: [
                  for (final o in c.selectedOptions)
                    div(
                      key: ValueKey(o.value),
                      id: chipId(o.value),
                      attributes: {
                        'role': 'group',
                        'aria-label': o.label,
                        'tabindex': '-1',
                        'data-value': o.value,
                        if (c.disabled) 'aria-disabled': 'true',
                        if (c.disabled || c.readOnly) 'data-disabled': '',
                      },
                      events: {
                        'focusout': (event) => leaveField(event, sheet),
                        'keydown': (event) {
                          final key = event as web.KeyboardEvent;
                          if (!key.isComposing &&
                              c.handleChipKey(
                                o.value,
                                key.key,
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
                ],
              ),
            editor(false, sheet, key: editorKey),
            if (triggerLabel case final text?)
              button(
                id: '$id-trigger',
                type: ButtonType.button,
                disabled: c.disabled,
                attributes: {
                  'tabindex': '-1',
                  'aria-expanded': '${c.isOpen}',
                  if (c.isOpen) 'aria-controls': '$id-list',
                  if (c.readOnly) 'data-readonly': '',
                  if (c.disabled) 'data-disabled': '',
                  if (required) 'data-required': '',
                  c.isOpen ? 'data-open' : 'data-closed': '',
                },
                events: {
                  'focusout': (event) => leaveField(event, sheet),
                  'pointerdown': (event) => event.preventDefault(),
                  'mousedown': (event) => event.preventDefault(),
                  'click': (_) => pressTrigger(editorKey.currentNode),
                  if (c is ComboboxController)
                    'keydown': (event) {
                      final key = (event as web.KeyboardEvent).key;
                      if (c.isOpen || (key != 'ArrowUp' && key != 'ArrowDown'))
                        return;
                      event.preventDefault();
                      pressTrigger(
                        editorKey.currentNode,
                        highlightLast: key == 'ArrowUp',
                      );
                    },
                },
                [Component.text(text)],
              ),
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
                  'focusout': (event) => leaveField(event, sheet),
                  'pointerdown': (event) => event.preventDefault(),
                  'mousedown': (event) => event.preventDefault(),
                  'click': (_) {
                    if (c.disabled) return;
                    c.pressClear();
                    editorKey.currentNode?.focus(
                      web.FocusOptions(preventScroll: true),
                    );
                  },
                },
                [Component.text(clearLabel!)],
              ),
            ChoicePopup(
              onOpenChangeComplete: onOpenChangeComplete,
              container: container,
              anchorId: '$id-input',
              controlsId: '$id-list',
              activeOptionId: c.active == null ? null : optionId(c.active!),
              triggerId: triggerLabel == null ? null : '$id-trigger',
              ownerId: id,
              sheet: sheet,
              modality: modality,
              keepMounted: keepMounted,
              label: label,
              onDismiss: (reason) => c.dismiss(
                escape: reason == PopupReason.escapeKey,
                reason: reason == PopupReason.anchorHidden
                    ? SuggestionReason.anchorHidden
                    : SuggestionReason.dismiss,
              ),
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
                if (isModal(sheet) && c.isOpen)
                  editor(true, sheet, key: mirrorKey),
                div(
                  id: '$id-list',
                  attributes: {
                    'role': 'listbox',
                    if (c.status == AsyncOptionsStatus.loading)
                      'aria-busy': 'true',
                    'aria-label': label,
                    if (!c.isOpen) 'hidden': '',
                    if (c.multiple) 'aria-multiselectable': 'true',
                  },
                  [
                    ...renderOptionGroups(
                      id,
                      c.visible,
                      (o) => div(
                        id: optionId(o.value),
                        attributes: {
                          'role': 'option',
                          'aria-selected': '${c.selected.contains(o.value)}',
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
                                c.selected.contains(o.value),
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
    required this.children,
  });
  final GlobalNodeKey<web.HTMLInputElement> editor;
  final String fieldLabel;
  final String? fieldLabelledBy, label, labelledBy;
  final List<Component> children;

  @override
  State<_ChipToolbar> createState() => _ChipToolbarState();
}

class _ChipToolbarState extends State<_ChipToolbar> {
  web.HTMLInputElement? observed;
  web.MutationObserver? observer;
  (String?, String?)? fieldName;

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
    return div(
      attributes: {
        'role': 'toolbar',
        'aria-orientation': 'horizontal',
        'aria-label': component.label ?? field.$1 ?? component.fieldLabel,
        if (ids != null) 'aria-labelledby': ids,
      },
      component.children,
    );
  }

  @override
  void dispose() {
    observer?.disconnect();
    super.dispose();
  }
}

class _SuggestionForm extends StatefulComponent {
  const _SuggestionForm({
    this.removalAnnouncement,
    required this.label,
    this.placeholder,
    required this.controller,
    required this.required,
    required this.requiredMessage,
    required this.builder,
    required this.presentation,
  });
  final String? Function(String label)? removalAnnouncement;
  final String label, requiredMessage;
  final String? placeholder;
  final bool required;
  final SuggestionsController controller;
  final Component Function(
    bool sheet,
    GlobalNodeKey<web.HTMLInputElement> editorKey,
    GlobalNodeKey<web.HTMLInputElement> mirrorKey,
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
  bool wasOpen = false;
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
    wasOpen = open;
  }

  @override
  void didUpdateComponent(_SuggestionForm old) {
    super.didUpdateComponent(old);
    if (old.controller != component.controller) {
      if (old.controller case final ComboboxController c)
        c.removeChipRemovalListener(announceRemoval);
      if (component.controller case final ComboboxController c)
        c.addChipRemovalListener(announceRemoval);
      old.controller.removeListener(syncPresentation);
      component.controller.addListener(syncPresentation);
      wasOpen = false;
      syncPresentation();
    }
  }

  web.HTMLInputElement? get input => editorKey.currentNode;
  void syncEditors() {
    if (!mounted) return;
    final c = component.controller;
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
    input?.setCustomValidity(
      component.required && !c.hasValue && !c.disabled && !c.readOnly
          ? component.requiredMessage
          : '',
    );
  }

  late final reset = ((web.Event e) {
    if (e.target != input?.form) return;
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
    if (component.controller case final ComboboxController c)
      c.addChipRemovalListener(announceRemoval);
    component.controller.addListener(syncPresentation);
    syncPresentation();
    if (kIsWeb) web.document.addEventListener('reset', reset, true.toJS);
  }

  @override
  void dispose() {
    observation.dispose();
    if (component.controller case final ComboboxController c)
      c.removeChipRemovalListener(announceRemoval);
    component.controller.removeListener(syncPresentation);
    if (kIsWeb) web.document.removeEventListener('reset', reset, true.toJS);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    if (kIsWeb) context.binding.addPostFrameCallback(syncEditors);
    component.controller.bindObservation(
      observation,
      SdkObservationScope.of(context, placement: observation),
      label: component.label,
      resolvePlaceholder: () =>
          kIsWeb ? input?.getAttribute('placeholder') : component.placeholder,
      resolveSecret: () => observationSecret(input),
      resolveSections: () => nativeObservationSections(input),
      unavailable: () => kIsWeb && !canUsePopupTrigger(input),
    );
    return component.builder(sheet, editorKey, mirrorKey);
  }
}
