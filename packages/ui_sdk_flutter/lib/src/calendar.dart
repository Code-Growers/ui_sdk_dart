import 'select.dart';

import 'host_privacy.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'control.dart';
import 'controller_view.dart';

/// A month grid for choosing a date or range with the keyboard or pointer.
class SdkCalendar extends StatefulWidget {
  const SdkCalendar({
    super.key,
    required this.controller,
    CalendarLabels? labels,
    this.dayBuilder,
    this.observe = true,
    this.inheritLocale = true,
    this.autofocus = false,
    this.label,
    this.monthSelectLabel,
    this.yearSelectLabel,
  }) : _labels = labels;
  final bool observe, autofocus, inheritLocale;
  final String? label;
  final String? monthSelectLabel, yearSelectLabel;
  final CalendarController controller;
  final CalendarLabels? _labels;
  CalendarLabels get labels => _labels ?? controller.labels;
  final Widget Function(DateTime date, bool selected, bool focused)? dayBuilder;
  @override
  State<SdkCalendar> createState() => _CalendarState();
}

class _CalendarState extends State<SdkCalendar> {
  final nodes = <DateTime, FocusNode>{};
  CalendarController get c => widget.controller;
  @override
  void initState() {
    super.initState();
    if (widget.autofocus) restoreDayFocus();
  }

  void readLocale() {
    if (widget.inheritLocale && c.locale == null) {
      c.setInheritedLocale(
        Localizations.maybeLocaleOf(context)?.toLanguageTag(),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    readLocale();
  }

  @override
  void didUpdateWidget(SdkCalendar old) {
    super.didUpdateWidget(old);
    if (!old.autofocus && widget.autofocus) restoreDayFocus();
    if (old.controller != c || old.inheritLocale != widget.inheritLocale) {
      readLocale();
    }
  }

  @override
  void dispose() {
    for (final node in nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void restoreDayFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) nodes[c.focused]?.requestFocus();
    });
  }

  Widget cell(DateTime day, DateTime month) {
    if (!c.showsCell(day, month)) return const SizedBox.shrink();
    final node = nodes.putIfAbsent(day, FocusNode.new);
    final focusable = !c.disabled && c.inBounds(day);
    final selected = c.isSelected(day), enabled = c.isPickable(day);
    void press() {
      c.press(day);
      if (c.focused == day) node.requestFocus();
      restoreDayFocus();
    }

    final cell = Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      readOnly: c.readOnly,
      label: widget.labels.day(day),
      onTap: enabled && !c.readOnly ? press : null,
      child: Focus(
        focusNode: node,
        canRequestFocus: focusable,
        skipTraversal: c.focused != day,
        onFocusChange: (focused) {
          if (!mounted) return;
          if (focused &&
              c.focused != day &&
              !c.focus(day, reason: CalendarNavigationReason.focusIn)) {
            restoreDayFocus();
          }
          setState(() {});
        },
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          final k = event.logicalKey;
          if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
            c.press(c.focused);
            restoreDayFocus();
            return KeyEventResult.handled;
          }
          if (k == LogicalKeyboardKey.escape && c.cancelRange()) {
            return KeyEventResult.handled;
          }
          final move = {
            LogicalKeyboardKey.arrowLeft: CalendarKey.left,
            LogicalKeyboardKey.arrowRight: CalendarKey.right,
            LogicalKeyboardKey.arrowUp: CalendarKey.up,
            LogicalKeyboardKey.arrowDown: CalendarKey.down,
            LogicalKeyboardKey.home: CalendarKey.home,
            LogicalKeyboardKey.end: CalendarKey.end,
            LogicalKeyboardKey.pageUp: CalendarKey.pageUp,
            LogicalKeyboardKey.pageDown: CalendarKey.pageDown,
          }[k];
          if (move == null) return KeyEventResult.ignored;
          c.move(
            move,
            rtl: Directionality.of(context) == TextDirection.rtl,
            shift: HardwareKeyboard.instance.isShiftPressed,
          );
          restoreDayFocus();
          return KeyEventResult.handled;
        },
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: focusable ? press : null,
          child: ExcludeSemantics(
            child:
                widget.dayBuilder?.call(day, selected, node.hasFocus) ??
                Text(widget.labels.dayNumber(day)),
          ),
        ),
      ),
    );
    return c.mode == CalendarMode.range
        ? MouseRegion(onEnter: (_) => c.previewRangeTo(day), child: cell)
        : cell;
  }

  Widget grid(int index) {
    final month = c.monthAt(index), dates = c.gridAt(index);
    final table = Table(
      children: [
        TableRow(
          children: [
            for (var i = 0; i < 7; i++)
              Text(
                widget.labels.weekdays[(c.weekStartsOn + i) % 7],
                semanticsLabel: widget.labels.weekdayName(
                  (c.weekStartsOn + i) % 7,
                ),
              ),
          ],
        ),
        for (var i = 0; i < dates.length; i += 7)
          TableRow(
            children: [
              for (final day in dates.skip(i).take(7)) cell(day, month),
            ],
          ),
      ],
    );
    return Semantics(
      container: true,
      label: widget.labels.gridMonth(month),
      // Off the days, a range being picked previews to the focused day.
      child: c.mode == CalendarMode.range
          ? MouseRegion(onExit: (_) => c.previewFocused(), child: table)
          : table,
    );
  }

  @override
  Widget build(BuildContext context) => ControllerView<List<String>>(
    controller: c,
    bindObservation: widget.observe
        ? (binding, registry) =>
              c.bindObservation(binding, registry, label: widget.label)
        : null,
    builder: () {
      Set<DateTime> visible() => {
        for (var i = 0; i < c.months; i++)
          ...c.gridAt(i).where((day) => c.showsCell(day, c.monthAt(i))),
      };
      final shown = visible();
      final stale = nodes.keys.where((day) => !shown.contains(day)).toList();
      if (stale.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final current = visible();
          for (final day in stale) {
            if (!current.contains(day)) nodes.remove(day)?.dispose();
          }
        });
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            children: [
              SdkActionControl(
                button: true,
                activate: c.canPage(-1) ? () => c.page(-1) : null,
                child: Text(widget.labels.previous),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  widget.labels.heading(c.month, c.monthAt(c.months - 1)),
                ),
              ),
              SdkActionControl(
                button: true,
                activate: c.canPage(1) ? () => c.page(1) : null,
                child: Text(widget.labels.next),
              ),
            ],
          ),
          for (final kind in CalendarChoice.values)
            if ((kind == CalendarChoice.month
                    ? widget.monthSelectLabel
                    : widget.yearSelectLabel)
                case final label?)
              _PeriodSelect(
                key: ValueKey((c, c.month, widget.labels, kind)),
                calendar: c,
                labels: widget.labels,
                kind: kind,
                label: label,
                observe: widget.observe || PickerPeriods.of(context),
              ),
          if (c.months == 1)
            grid(0)
          else
            LayoutBuilder(
              builder: (_, constraints) {
                final columns = constraints.hasBoundedWidth
                    ? (constraints.maxWidth ~/ 280).clamp(1, c.months)
                    : c.months;
                final width = constraints.hasBoundedWidth
                    ? constraints.maxWidth / columns
                    : 280.0;
                return Wrap(
                  children: [
                    for (var i = 0; i < c.months; i++)
                      SizedBox(width: width, child: grid(i)),
                  ],
                );
              },
            ),
        ],
      );
    },
  );
}

class _PeriodSelect extends StatefulWidget {
  const _PeriodSelect({
    super.key,
    required this.calendar,
    required this.labels,
    required this.kind,
    required this.label,
    required this.observe,
  });
  final CalendarController calendar;
  final CalendarLabels labels;
  final CalendarChoice kind;
  final String label;
  final bool observe;
  @override
  State<_PeriodSelect> createState() => _PeriodSelectState();
}

class _PeriodSelectState extends State<_PeriodSelect> {
  late final select = SelectController(
    widget.calendar.choices(widget.kind, labels: widget.labels),
    initial: '${widget.calendar.choiceValue(widget.kind)}',
    controlled: true,
    disabled: widget.calendar.disabled,
    onChange: (e) {
      widget.calendar.choosePeriod(widget.kind, int.parse(e.value.single));
    },
  );
  @override
  void dispose() {
    select.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SdkSelect(
    controller: select,
    label: widget.label,
    observe: widget.observe,
    triggerBuilder: (o, _, __) => Text(o?.label ?? ''),
    optionBuilder: (o, _, __) => Text(o.label),
  );
}
