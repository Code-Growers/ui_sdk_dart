import 'input_event.dart';
import 'hidden_options.dart';
import 'list_option_reveal.dart';
import 'shortcuts.dart' show SdkShortcutHost, appleShortcuts, hasPageShortcut;
import 'list_results_status.dart';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';
import 'package:universal_web/web.dart' as web;

import 'controller_view.dart';
import 'item_marks.dart';
import 'input_source.dart';

class SdkCommand extends StatefulComponent {
  const SdkCommand({
    super.key,
    required this.id,
    required this.label,
    required this.controller,
    this.observe = true,
    this.emptyLabel = 'No commands',
    this.backLabel = 'Back',
    this.moreLabel = 'Load more',
    this.loadingLabel = 'Loading',
    this.errorLabel = 'Retry',
    this.unavailableLabel = 'Unable to load commands',
    this.pendingAnnouncement = 'Loading',
    this.optionBuilder,
    this.announcement,
    this.labelledBy,
  });
  final String moreLabel, loadingLabel, errorLabel;

  /// Ids of elements that name the search field, and so its list too.
  final String? labelledBy;
  final String unavailableLabel, pendingAnnouncement;
  final String? Function(ListResultsAnnouncement)? announcement;
  final Component Function(CommandItem item, bool highlighted, bool pending)?
  optionBuilder;
  final String id, label, emptyLabel, backLabel;

  /// Registers the palette for agent observation. A typed primitive that
  /// hosts the palette observes it instead.
  final bool observe;
  final CommandController controller;
  @override
  State<SdkCommand> createState() => _CommandState();

  /// The marks of the commands an agent's step runs, and of the pages it
  /// opens.
  Future<AgentItemMarks> _readMarks(
    ItemMarks marks,
    Set<String> values,
    String? region,
  ) => marks.read({
    for (final value in values)
      value: [
        for (final item in controller.agentCommands(value))
          (
            element: controller.results.contains(item)
                ? web.document.getElementById(
                    '$id-command-${Uri.encodeComponent(value)}',
                  )
                : null,
            build: () =>
                optionBuilder?.call(item, false, controller.pending(value)),
          ),
      ],
  }, region: region);

  Component _view(
    BuildContext context,
    SdkShortcutRegistry shortcuts,
    ItemMarks marks,
  ) => ControllerView<String?>(
    controller: controller,
    bindObservation: observe
        ? (binding, registry) {
            if (kIsWeb) {
              binding.readItemMarks = (values) =>
                  _readMarks(marks, values, binding.surroundingConfirm?.call());
            }
            controller.bindObservation(binding, registry, label: label);
          }
        : null,
    builder: () {
      final c = controller, list = '$id-list';
      final groups = c.resultGroups;
      final options = groups.expand((group) => group.value);
      final count = options.length;
      final active = options
          .where((item) => item.value == c.active)
          .firstOrNull;
      String itemId(String value) =>
          '$id-command-${Uri.encodeComponent(value)}';
      if (kIsWeb) {
        c.hidesOption = optionsHiddenIn(
          () => web.document.getElementById(list),
          (value) => web.document.getElementById(itemId(value)),
        );
      }
      void edit(web.Event event) {
        final field = event.target as web.HTMLInputElement;
        if (event.type == 'compositionend') {
          c.endComposition(field.value);
        } else {
          c.search(field.value, composing: isDeferredListInput(event));
        }
        if (field.value != c.query) field.value = c.query;
      }

      Component option(CommandItem i) => div(
        id: itemId(i.value),
        attributes: {
          'role': 'option',
          'data-slot': 'command-item',
          if (optionBuilder != null) 'aria-label': i.label,
          'aria-selected': (c.active == i.value).toString(),
          'aria-disabled': (i.disabled || c.pending(i.value)).toString(),
          if (c.pending(i.value)) 'aria-busy': 'true',
          if (c.error(i.value) != null) 'data-error': '',
          if (i.shortcut case final keys? when keys.isNotEmpty)
            'aria-keyshortcuts': ariaKeyshortcuts(keys, apple: appleShortcuts),
        },
        events: {
          'pointermove': (event) {
            if ((event as web.PointerEvent).pointerType != 'touch') {
              c.highlight(i.value, reason: CommandReason.hover);
            }
          },
          'mousedown': (e) => e.preventDefault(),
          // A disabled or pending command cancels the click, so one rendered
          // as a link stays put.
          'click': (event) => i.disabled || c.pending(i.value)
              ? event.preventDefault()
              : InputSource.run(
                  event,
                  () => c.run(i.value, InputSource.actionInput(event)),
                ),
        },
        [
          optionBuilder?.call(i, c.active == i.value, c.pending(i.value)) ??
              Component.text(i.label),
        ],
      );
      return div(
        id: id,
        attributes: {'data-slot': 'command-root'},
        [
          marks.copies,
          SdkShortcutHost(registry: shortcuts),
          if (c.pages.isNotEmpty)
            button(
              type: ButtonType.button,
              onClick: () {
                c.back();
                (web.document.getElementById('$id-search') as web.HTMLElement?)
                    ?.focus();
              },
              [.text(backLabel)],
            ),
          input(
            id: '$id-search',
            type: InputType.text,
            value: c.query,
            attributes: {
              'role': 'combobox',
              'aria-label': label,
              if (labelledBy != null) 'aria-labelledby': labelledBy!,
              'aria-autocomplete': 'list',
              'aria-controls': list,
              'aria-expanded': 'true',
              'autocomplete': 'off',
              if (active != null) 'aria-activedescendant': itemId(active.value),
            },
            events: {
              'input': edit,
              'compositionend': edit,
              'keydown': (event) {
                // A keydown with no key, like the one autofill sends, isn't a key.
                if (!isKeyEvent(event)) return;
                final e = event as web.KeyboardEvent;
                if (e.defaultPrevented ||
                    e.key == 'Enter' &&
                        (e.ctrlKey || e.metaKey || e.altKey) &&
                        hasPageShortcut(e)) {
                  return;
                }
                if (!e.isComposing &&
                    InputSource.run(
                      e,
                      () => c.key(
                        e.key,
                        event: e,
                        apple: appleShortcuts,
                        control: e.ctrlKey,
                        meta: e.metaKey,
                        alt: e.altKey,
                        shift: e.shiftKey,
                      ),
                    )) {
                  e.preventDefault();
                  e.stopPropagation();
                  final key = c.active;
                  if (key != null && key != active?.value) {
                    context.binding.addPostFrameCallback(() {
                      if (c.active != key) return;
                      final row = web.document.getElementById(
                        itemId(key),
                      ) as web.HTMLElement?;
                      final root =
                          web.document.getElementById(list) as web.HTMLElement?;
                      if (row == null || root == null) return;
                      revealListOption(row, root);
                      revealInWindow(row, root);
                    });
                  }
                  final field = e.target as web.HTMLInputElement;
                  if (field.value != c.query) field.value = c.query;
                }
              },
            },
          ),
          div(
            id: list,
            attributes: {
              'role': 'listbox',
              // The list takes the name its field has.
              'aria-label': label,
              if (labelledBy != null) 'aria-labelledby': labelledBy!,
              if (c.status == AsyncOptionsStatus.loading) 'aria-busy': 'true',
            },
            events: {
              'scroll': (event) {
                final list = event.currentTarget as web.HTMLElement;
                if (list.scrollHeight - list.scrollTop - list.clientHeight <=
                    1) {
                  c.loadMore();
                }
              },
            },
            [
              for (final group in groups)
                if (group.key case final name?)
                  div(
                    attributes: {
                      'role': 'group',
                      'aria-label': name,
                      'data-slot': 'command-group',
                    },
                    [
                      div(
                        attributes: {
                          'data-slot': 'command-group-label',
                          'aria-hidden': 'true',
                        },
                        [.text(name)],
                      ),
                      for (final i in group.value) option(i),
                    ],
                  )
                else
                  for (final i in group.value) option(i),
            ],
          ),
          if (c.status == AsyncOptionsStatus.loading)
            div(
              attributes: {if (c.filterQuery.trim().isEmpty) 'role': 'status'},
              [.text(loadingLabel)],
            )
          else if (c.status == AsyncOptionsStatus.error)
            if (c.canRetry)
              button(type: ButtonType.button, onClick: c.retry, [
                .text(errorLabel),
              ])
            else
              div(attributes: {'role': 'status'}, [.text(unavailableLabel)])
          else if (c.hasMore)
            button(type: ButtonType.button, onClick: c.loadMore, [
              .text(moreLabel),
            ]),
          if (count == 0 &&
              c.status == AsyncOptionsStatus.idle &&
              emptyLabel.isNotEmpty)
            div(attributes: {'role': 'status'}, [.text(emptyLabel)]),
          ListResultsStatus(
            c.status == AsyncOptionsStatus.error
                ? null
                : (
                    query: c.filterQuery,
                    count: count,
                    loading: c.status == AsyncOptionsStatus.loading,
                  ),
            hasEmptyPart: emptyLabel.isNotEmpty,
            describe:
                announcement ??
                (results) => results.loading
                    ? loadingLabel
                    : describeListResults(results),
          ),
          span(
            attributes: {
              'role': 'status',
              'aria-atomic': 'true',
              'style': 'position:absolute;clip-path:inset(50%);width:1px;height:1px;overflow:hidden',
            },
            [if (c.announcePending) .text(pendingAnnouncement)],
          ),
        ],
      );
    },
  );
}

class _CommandState extends State<SdkCommand> {
  final shortcuts = SdkShortcutRegistry();
  final input = InputSource();
  final marks = ItemMarks();
  void Function()? unregister;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      input.attach();
      unregister = component.controller.registerShortcuts(shortcuts);
    }
  }

  @override
  void didUpdateComponent(SdkCommand old) {
    super.didUpdateComponent(old);
    if (kIsWeb && component.controller != old.controller) {
      unregister?.call();
      unregister = component.controller.registerShortcuts(shortcuts);
    }
  }

  @override
  void dispose() {
    unregister?.call();
    if (kIsWeb) input.dispose();
    super.dispose();
  }

  @override
  Component build(BuildContext context) =>
      component._view(context, shortcuts, marks);
}
