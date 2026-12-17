import 'dart:io';

import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

/// One primitive row of the pinned upstream catalogue in UPSTREAM.md.
typedef _Row = ({
  String name,
  Set<String> options,
  Map<String, Set<String>> slots,
});

List<_Row> _catalogue() {
  final lines = File('../../UPSTREAM.md').readAsLinesSync();
  final start = lines.indexWhere(
    (l) => l.startsWith('| Entry point | Primitive |'),
  );
  final rows = <_Row>[];
  for (final line in lines.skip(start + 2)) {
    if (!line.startsWith('|')) break;
    final cells = line.split('|').map((c) => c.trim()).toList();
    final options = {
      for (final o in cells[3].split(','))
        if (o.trim().isNotEmpty) o.trim(),
    };
    final slots = <String, Set<String>>{};
    for (final slot in cells[4].split(' · ')) {
      final match = RegExp(r'^([a-z-]+)(?:\((.*)\))?$').firstMatch(slot.trim());
      if (match == null) throw FormatException('Unreadable slot', slot);
      slots[match[1]!] = {
        for (final p in (match[2] ?? '').split(','))
          if (p.trim().isNotEmpty) p.trim(),
      };
    }
    rows.add((name: cells[2], options: options, slots: slots));
  }
  return rows;
}

void main() {
  final rows = _catalogue();

  test('the catalogue lists every pinned primitive', () {
    expect({for (final r in rows) r.name}, primitiveSchemas.keys.toSet());
  });

  for (final row in rows) {
    test('${row.name} declares the upstream options, slots and properties', () {
      final schema = primitiveSchemas[row.name]!;
      expect(schema.options.keys.toSet(), row.options, reason: 'options');
      expect(
        schema.slots.keys.toSet(),
        row.slots.keys.toSet(),
        reason: 'slots',
      );
      for (final MapEntry(key: slot, value: properties) in row.slots.entries) {
        expect(
          schema.slots[slot]!.keys.toSet(),
          properties,
          reason: 'properties of $slot',
        );
      }
    });
  }

  test('every pinned primitive has a typed definition', () {
    final definitions = <PrimitiveDefinition>[
      accordionPrimitive,
      alertDialogPrimitive,
      autocompletePrimitive,
      avatarPrimitive,
      buttonPrimitive,
      calendarPrimitive,
      carouselPrimitive,
      checkboxGroupPrimitive,
      checkboxPrimitive,
      collapsiblePrimitive,
      colorPickerPrimitive,
      comboboxPrimitive,
      commandPrimitive,
      dateInputPrimitive,
      datePickerPrimitive,
      dialogPrimitive,
      drawerPrimitive,
      fieldGroupPrimitive,
      fieldPrimitive,
      fieldSetPrimitive,
      fileInputPrimitive,
      hoverCardPrimitive,
      imageCropperPrimitive,
      inputGroupPrimitive,
      inputPrimitive,
      labelPrimitive,
      listboxPrimitive,
      menubarPrimitive,
      menuPrimitive,
      meterPrimitive,
      navigationMenuPrimitive,
      numberInputPrimitive,
      otpInputPrimitive,
      paginationPrimitive,
      passwordInputPrimitive,
      popoverPrimitive,
      progressPrimitive,
      radioGroupPrimitive,
      ratingPrimitive,
      resizablePrimitive,
      scrollAreaPrimitive,
      segmentedControlPrimitive,
      selectPrimitive,
      separatorPrimitive,
      sliderPrimitive,
      stepperPrimitive,
      switchPrimitive,
      tabsPrimitive,
      textareaPrimitive,
      timeInputPrimitive,
      timelinePrimitive,
      toastRegionPrimitive,
      toggleGroupPrimitive,
      togglePrimitive,
      tokenInputPrimitive,
      toolbarPrimitive,
      tooltipPrimitive,
      treePrimitive,
      triggerMenuPrimitive,
      waterfallPrimitive,
    ];
    // Older definitions use kebab-case names, so match them by schema.
    final covered = {
      for (final entry in primitiveSchemas.entries)
        if (definitions.any((d) => identical(d.schema, entry.value))) entry.key,
    };
    expect(covered, primitiveSchemas.keys.toSet());
  });
}
