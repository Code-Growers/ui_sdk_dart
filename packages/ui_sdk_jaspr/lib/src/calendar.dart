import 'input_event.dart' show isKeyEvent;

import 'dart:async';

import 'package:jaspr/jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:universal_web/web.dart' as web;
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'controller_view.dart';
import 'dom_tree.dart' show composedClosest, elementInTree, pageLocale;

class SdkCalendar extends StatefulComponent {
  const SdkCalendar({
    super.key,
    required this.id,
    required this.controller,
    CalendarLabels? labels,
    this.dayBuilder,
    this.observe = true,
    this.inheritLocale = true,
    this.label,
    this.monthSelectLabel,
    this.yearSelectLabel,
  }) : _labels = labels;
  final String id;
  final bool observe, inheritLocale;
  final String? label;
  final String? monthSelectLabel, yearSelectLabel;
  final CalendarController controller;
  final CalendarLabels? _labels;
  CalendarLabels get labels => _labels ?? controller.labels;
  final Component Function(DateTime, bool selected)? dayBuilder;
  String dayId(DateTime d) => '$id-${isoDay(d)}';
  Component cell(BuildContext context, DateTime date, DateTime month) {
    final c = controller;
    final outside = !CalendarController.sameMonth(date, month);
    if (!c.showsCell(date, month)) return td([]);
    final selected = c.isSelected(date), range = c.shownRange;
    final serverClock = !kIsWeb && c.todayFromClock;
    var pointerFocus = false;
    void restoreFrom(web.Event event) {
      final root = (event.currentTarget as web.Element).closest(
        '[data-calendar-grids]',
      );
      if (root == null) return;
      scheduleMicrotask(() {
        if (!root.isConnected) return;
        final target =
            elementInTree(root, dayId(c.focused)) as web.HTMLElement?;
        if (target != null &&
            composedClosest(target, '[inert], [hidden]') == null &&
            target.getClientRects().length > 0) {
          target.focus();
        }
      });
    }

    return td(
      attributes: {'aria-selected': '$selected'},
      [
        button(
          type: ButtonType.button,
          id: dayId(date),
          disabled: c.disabled,
          attributes: {
            'aria-label': labels.day(date),
            // The server's clock may be on another day than the page's, so
            // its markup leaves today, and a tab stop on it, to the client.
            'tabindex': date == (serverClock ? c.serverTabStop : c.focused)
                ? '0'
                : '-1',
            if (!c.isPickable(date)) 'aria-disabled': 'true',
            if (date == c.today && !serverClock) 'aria-current': 'date',
            if (outside) 'data-outside': '',
            if (date == c.anchor) 'data-anchor': '',
            if (selected) 'data-selected': '',
            if (selected && range != null) ...{
              if (date == range.start) 'data-range-start': '',
              if (date == range.end) 'data-range-end': '',
              if (date != range.start && date != range.end)
                'data-range-middle': '',
              if (c.anchor != null) 'data-preview': '',
            },
          },
          events: {
            'mousedown': (e) {
              if (c.inBounds(date)) {
                pointerFocus = true;
              } else {
                e.preventDefault();
              }
            },
            'mouseup': (_) => pointerFocus = false,
            'focus': (e) {
              if (pointerFocus || outside || c.focused == date) return;
              if (!c.inBounds(date) ||
                  !c.focus(date, reason: CalendarNavigationReason.focusIn)) {
                restoreFrom(e);
              }
            },
            'click': (e) {
              pointerFocus = false;
              if (!c.inBounds(date)) return;
              c.press(date);
              restoreFrom(e);
            },
            if (c.mode == CalendarMode.range)
              'pointerenter': (_) => c.previewRangeTo(date),
            'keydown': (e) {
              // A keydown with no key, like the one autofill sends, isn't a key.
              if (!isKeyEvent(e)) return;
              final event = e as web.KeyboardEvent;
              if (event.defaultPrevented) return;
              if ((event.key == 'Enter' || event.key == ' ') &&
                  !event.altKey &&
                  !event.ctrlKey &&
                  !event.metaKey) {
                event.preventDefault();
                c.press(c.focused);
                return;
              }
              if (event.key == 'Escape' && c.cancelRange()) {
                event.preventDefault();
                event.stopPropagation();
                return;
              }
              final key = const {
                'ArrowLeft': CalendarKey.left,
                'ArrowRight': CalendarKey.right,
                'ArrowUp': CalendarKey.up,
                'ArrowDown': CalendarKey.down,
                'Home': CalendarKey.home,
                'End': CalendarKey.end,
                'PageUp': CalendarKey.pageUp,
                'PageDown': CalendarKey.pageDown,
              }[event.key];
              if (key == null) return;
              event.preventDefault();
              final rtl =
                  web.window
                      .getComputedStyle(event.currentTarget as web.Element)
                      .direction ==
                  'rtl';
              c.move(key, rtl: rtl, shift: event.shiftKey);
              restoreFrom(e);
            },
          },
          [
            dayBuilder?.call(date, selected) ??
                Component.text(labels.dayNumber(date)),
          ],
        ),
      ],
    );
  }

  Component grid(BuildContext context, int index) {
    final c = controller, month = c.monthAt(index), days = c.gridAt(index);
    return table(
      attributes: {
        'role': 'grid',
        'aria-label': labels.gridMonth(month),
        if (c.mode != CalendarMode.single) 'aria-multiselectable': 'true',
        if (c.readOnly) 'aria-readonly': 'true',
      },
      events: {
        // Off the days, a range being picked previews to the focused day.
        if (c.mode == CalendarMode.range)
          'pointerleave': (_) => c.previewFocused(),
      },
      [
        thead([
          tr([
            for (var i = 0; i < 7; i++)
              th(
                attributes: {
                  'aria-label': labels.weekdayName((c.weekStartsOn + i) % 7),
                },
                [.text(labels.weekdays[(c.weekStartsOn + i) % 7])],
              ),
          ]),
        ]),
        tbody([
          for (var i = 0; i < days.length; i += 7)
            tr([
              for (final date in days.skip(i).take(7))
                cell(context, date, month),
            ]),
        ]),
      ],
    );
  }

  @override
  State<SdkCalendar> createState() => _CalendarState();

  Component _view(BuildContext context, GlobalNodeKey<web.HTMLElement> root) =>
      ControllerView<List<String>>(
        controller: controller,
        bindObservation: observe
            ? (binding, registry) =>
                  controller.bindObservation(binding, registry, label: label)
            : null,
        builder: () {
          final c = controller;
          return div(key: root, id: id, [
            button(
              type: ButtonType.button,
              disabled: !c.canPage(-1),
              onClick: () => c.page(-1),
              [.text(labels.previous)],
            ),
            span(
              id: '$id-heading',
              attributes: {
                'data-slot': 'calendar-heading',
                'aria-live': 'polite',
              },
              [.text(labels.heading(c.month, c.monthAt(c.months - 1)))],
            ),
            button(
              type: ButtonType.button,
              disabled: !c.canPage(1),
              onClick: () => c.page(1),
              [.text(labels.next)],
            ),
            for (final kind in CalendarChoice.values)
              if ((kind == CalendarChoice.month
                      ? monthSelectLabel
                      : yearSelectLabel)
                  case final name?)
                select(
                  disabled: c.disabled,
                  value: '${c.choiceValue(kind)}',
                  attributes: {
                    'aria-label': name,
                    'data-slot': '${kind.name}-select',
                  },
                  events: {
                    'change': (e) {
                      final field = e.currentTarget as web.HTMLSelectElement;
                      final picked = int.tryParse(field.value);
                      if (picked != null) c.choosePeriod(kind, picked);
                      field.value = '${c.choiceValue(kind)}';
                    },
                  },
                  [
                    for (final o in c.choices(kind, labels: labels))
                      option(
                        value: o.value,
                        selected: o.value == '${c.choiceValue(kind)}',
                        disabled: o.disabled,
                        [.text(o.label)],
                      ),
                  ],
                ),
            div(
              attributes: {'data-calendar-grids': ''},
              [for (var i = 0; i < c.months; i++) grid(context, i)],
            ),
          ]);
        },
      );
}

class _CalendarState extends State<SdkCalendar> {
  final root = GlobalNodeKey<web.HTMLElement>();

  @override
  Component build(BuildContext context) {
    if (kIsWeb &&
        component.inheritLocale &&
        component.controller.locale == null) {
      context.binding.addPostFrameCallback(() {
        final node = root.currentNode;
        if (mounted && node != null && component.inheritLocale) {
          component.controller.setInheritedLocale(pageLocale(node));
        }
      });
    }
    return component._view(context, root);
  }
}
