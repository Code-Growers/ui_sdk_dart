import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  late ObservationRegistry registry;
  setUp(() => registry = ObservationRegistry());

  final shown = ValueNotifier<Widget>(const SizedBox());
  Future<void> show(WidgetTester tester, Widget child) async {
    shown.value = SizedBox(width: 150, child: child);
    await tester.pumpWidget(
      SdkObservationScope(
        registry: registry,
        child: WidgetsApp(
          color: const Color(0xffffffff),
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Align(
              alignment: Alignment.topLeft,
              child: ValueListenableBuilder(
                valueListenable: shown,
                builder: (_, child, _) => child,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  String page() => [
    for (final entry in registry.snapshot())
      [entry.component, entry.label, entry.state, entry.actions].join(' '),
  ].join('\n');

  group('the controls a typed primitive hosts keep its marks', () {
    final file = SdkMenuController(const [MenuEntry('new', 'Private entry')]);
    final edit = SdkMenuController(const [MenuEntry('copy', 'Copy')]);
    late ColorPickerController color;
    late ImageCropperController crop;
    setUp(() {
      color = ColorPickerController(initial: '#336699');
      crop = ImageCropperController();
    });
    final hosts = <String, (String, Widget Function(bool, bool))>{
      'menubar': (
        'menu',
        (secret, offLimits) => SdkPrimitive(
          definition: menubarPrimitive,
          options: SdkMenubarOptions.declarative(
            id: 'bar',
            entries: [
              MenubarEntry('file', 'File', file),
              MenubarEntry('edit', 'Edit', edit),
            ],
          ),
          secret: secret,
          offLimits: offLimits,
          builder: (_) => const SdkMenubarPart(),
        ),
      ),
      'color picker': (
        'slider',
        (secret, offLimits) => SdkPrimitive(
          definition: colorPickerPrimitive,
          options: SdkColorPickerOptions(
            id: 'color',
            label: 'Color',
            controller: color,
          ),
          secret: secret,
          offLimits: offLimits,
          builder: (_) => const SdkColorPickerPart(),
        ),
      ),
      'image cropper': (
        'slider',
        (secret, offLimits) => SdkPrimitive(
          definition: imageCropperPrimitive,
          options: SdkImageCropperOptions(
            id: 'photo',
            label: 'Photo',
            controller: crop,
          ),
          secret: secret,
          offLimits: offLimits,
          builder: (_) => SdkImageCropperPart(image: MemoryImage(_pixel)),
        ),
      ),
    };
    for (final MapEntry(key: name, value: (inner, build)) in hosts.entries) {
      testWidgets(name, (tester) async {
        List<AgentComponent> found() => registry.snapshot(component: inner);
        await show(tester, build(false, false));
        final open = found();
        expect(open, isNotEmpty, reason: 'Nobody marked it.');
        final before = '${open.map((entry) => entry.state)}';
        expect(before, isNot(contains('[redacted]')));

        await show(tester, build(true, false));
        expect(found(), hasLength(open.length));
        for (final entry in found()) {
          expect(entry.state['value'], '[redacted]');
          expect(entry.items, isEmpty);
        }

        await show(tester, build(false, true));
        expect(registry.snapshot(), isEmpty);
        final result = await registry.act([
          AgentStep(
            open.first.ref,
            open.first.actions.firstOrNull ?? 'setValue',
            const [1],
          ),
        ]);
        expect(result.status, AgentStatus.unavailable);
      });
    }
  });

  testWidgets('a calendar agents do not see registers no selects', (
    tester,
  ) async {
    final calendar = CalendarController(initial: [DateTime(2020, 5, 17)]);
    Widget build({required bool observe}) => SdkCalendar(
      label: 'Birth date',
      controller: calendar,
      observe: observe,
      monthSelectLabel: 'Month',
      yearSelectLabel: 'Year',
    );
    await show(tester, build(observe: true));
    expect(registry.snapshot(component: 'select'), hasLength(2));
    await show(tester, build(observe: false));
    expect(registry.snapshot(component: 'select'), isEmpty);

    // A date picker's calendar still has its selects while it is observed.
    final dates = DatePickerController(initial: [DateTime(2020, 5, 17)]);
    for (final observe in [true, false]) {
      await show(
        tester,
        SdkDatePicker(
          label: 'Birth date',
          controller: dates,
          observe: observe,
          monthSelectLabel: 'Month',
        ),
      );
      dates.setOpen(true);
      await tester.pumpAndSettle();
      expect(
        registry.snapshot(component: 'select'),
        hasLength(observe ? 1 : 0),
      );
    }
  });

  testWidgets('a password stays private while it shows', (tester) async {
    final finished = InputController(initial: 'finished-secret');
    final authored = InputController(initial: 'authored-secret');
    final plain = InputController(initial: 'plain text');
    final node = FocusNode(), text = TextEditingController();
    addTearDown(node.dispose);
    addTearDown(text.dispose);
    Widget build({required bool obscure}) => Column(
      children: [
        SdkInput(label: 'Finished', controller: finished, obscure: obscure),
        SdkInput(label: 'Plain', controller: plain),
        SdkPrimitive(
          definition: inputPrimitive,
          options: SdkInputOptions(controller: authored),
          observationLabel: 'Authored',
          builder: (_) => SdkPrimitivePart(
            slot: 'root',
            builder: (_) => EditableText(
              controller: text,
              focusNode: node,
              obscureText: obscure,
              style: const TextStyle(),
              cursorColor: const Color(0xff000000),
              backgroundCursorColor: const Color(0xff000000),
            ),
          ),
        ),
      ],
    );
    for (final obscure in [true, false]) {
      await show(tester, build(obscure: obscure));
      await tester.pump();
      expect(page(), contains('plain text'));
      expect(page(), isNot(contains('finished-secret')));
      expect(page(), isNot(contains('authored-secret')));
    }
  });

  testWidgets('the first change after a mark goes keeps the value before it', (
    tester,
  ) async {
    final field = InputController(initial: 'private');
    final open = InputController(initial: 'before');
    Widget page({required bool marked}) => Column(
      children: [
        SdkInput(label: 'Own', controller: field, secret: marked),
        SdkInput(label: 'Open', controller: open),
        SdkPrimitive(
          definition: inputPrimitive,
          options: SdkInputOptions.declarative(
            value: marked ? 'private' : 'public',
          ),
          observationLabel: 'Typed',
          offLimits: marked,
          builder: (_) => const SizedBox(),
        ),
      ],
    );
    await show(tester, page(marked: true));
    final events = <String?, Object?>{};
    registry.subscribe(
      (event) => events.putIfAbsent(event.label, () => event.previous),
    );
    await show(tester, page(marked: false));
    field.setValue('public');
    open.setValue('public');
    await tester.pump();
    expect(events, {
      'Own': '[redacted]',
      'Typed': '[redacted]',
      'Open': 'before',
    });
  });

  testWidgets('a field with a sensitive autofill hint is private', (
    tester,
  ) async {
    final code = InputController(initial: '123456');
    final node = FocusNode(), text = TextEditingController();
    addTearDown(node.dispose);
    addTearDown(text.dispose);
    await show(
      tester,
      SdkPrimitive(
        definition: inputPrimitive,
        options: SdkInputOptions(controller: code),
        observationLabel: 'Code',
        builder: (_) => SdkPrimitivePart(
          slot: 'root',
          builder: (_) => EditableText(
            controller: text,
            focusNode: node,
            autofillHints: const [AutofillHints.oneTimeCode],
            style: const TextStyle(),
            cursorColor: const Color(0xff000000),
            backgroundCursorColor: const Color(0xff000000),
          ),
        ),
      ),
    );
    expect(registry.snapshot().single.state, {'value': '[redacted]'});
  });
}
