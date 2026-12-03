import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  for (final family in [
    'dialog',
    'nonmodal dialog',
    'popover',
    'menu',
    'date picker',
  ]) {
    for (final replacement in ['none', 'popup', 'field']) {
      testWidgets(
        'removing an open $family honors final focus (replacement=$replacement)',
        (tester) async {
          final first = PopoverController<void, void>();
          final menu = SdkMenuController(const [MenuEntry('one', 'Option')]);
          final date = DatePickerController();
          addTearDown(menu.dispose);
          final next = DialogController<void, void>(initialOpen: true);
          final editor = FocusNode(),
              successor = FocusNode(),
              destination = FocusNode();
          for (final node in [editor, successor, destination]) {
            addTearDown(node.dispose);
          }
          var visible = true;
          late StateSetter rebuild;
          Widget field(FocusNode node) =>
              Focus(focusNode: node, child: const Text('Editor'));
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, __, ___) => StatefulBuilder(
                  builder: (_, setState) {
                    rebuild = setState;
                    return Column(
                      children: [
                        Focus(
                          focusNode: destination,
                          child: const Text('Destination'),
                        ),
                        if (visible && family == 'menu')
                          SdkMenu(
                            controller: menu,
                            label: 'Options',
                            finalFocus: destination,
                          )
                        else if (visible && family == 'date picker')
                          SdkDatePicker(
                            controller: date,
                            label: 'Date',
                            finalFocus: destination,
                          )
                        else if (visible && family == 'popover')
                          SdkPopover<void, void>(
                            controller: first,
                            label: 'Preview',
                            trigger: 'Open',
                            initialFocusNode: editor,
                            finalFocusNode: destination,
                            content: (_) => field(editor),
                          )
                        else if (visible)
                          SdkDialog<void, void>(
                            key: const ValueKey('first'),
                            controller: first,
                            title: 'Preview',
                            modal: family == 'dialog',
                            initialFocus: editor,
                            finalFocus: destination,
                            content: (_) => field(editor),
                          )
                        else if (replacement == 'field')
                          field(successor)
                        else if (replacement == 'popup')
                          SdkDialog<void, void>(
                            key: const ValueKey('next'),
                            controller: next,
                            title: 'Next',
                            initialFocus: successor,
                            content: (_) => field(successor),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
          if (family == 'menu') {
            menu.setOpen(true);
          } else if (family == 'date picker') {
            date.setOpen(true);
          } else {
            first.open();
          }
          await tester.pumpAndSettle();
          if (family == 'menu') {
            expect(find.text('Option'), findsOneWidget);
          } else if (family == 'date picker') {
            expect(find.byType(SdkCalendar), findsOneWidget);
          } else {
            expect(editor.hasPrimaryFocus, isTrue);
          }
          rebuild(() => visible = false);
          if (replacement == 'field') {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => successor.requestFocus(),
            );
          }
          await tester.pumpAndSettle();
          expect(
            (replacement == 'none' ? destination : successor).hasPrimaryFocus,
            isTrue,
          );
        },
      );
    }
  }
  for (final replaced in [false, true]) {
    testWidgets(
      'removing the popup and its trigger respects the vacated position (replaced=$replaced)',
      (tester) async {
        final owner = DialogController<void, void>();
        final previous = FocusNode(),
            inserted = FocusNode(),
            editor = FocusNode();
        for (final node in [previous, inserted, editor]) {
          addTearDown(node.dispose);
        }
        var visible = true;
        late StateSetter rebuild;
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, __, ___) => StatefulBuilder(
                builder: (_, setState) {
                  rebuild = setState;
                  return Column(
                    children: [
                      Focus(
                        canRequestFocus: false,
                        child: Row(
                          children: [
                            Focus(
                              focusNode: previous,
                              child: const Text('Previous'),
                            ),
                            if (visible)
                              SdkDialogTrigger<void, void>(
                                controller: owner,
                                label: 'Open',
                              )
                            else if (replaced)
                              Focus(
                                focusNode: inserted,
                                child: const Text('New'),
                              ),
                          ],
                        ),
                      ),
                      if (visible)
                        SdkDialog<void, void>(
                          controller: owner,
                          title: 'Preview',
                          modal: false,
                          initialFocus: editor,
                          content: (_) => Focus(
                            focusNode: editor,
                            child: const Text('Editor'),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(editor.hasPrimaryFocus, isTrue);
        rebuild(() => visible = false);
        await tester.pumpAndSettle();
        expect(previous.hasPrimaryFocus, !replaced);
        expect(inserted.hasPrimaryFocus, isFalse);
      },
    );
  }
  for (final moveFocus in [false, true]) {
    testWidgets(
      'a close action removes the newly focused Flutter row (focus moved=$moveFocus)',
      (tester) async {
        final c = DialogController<void, void>();
        final after = FocusNode(), other = FocusNode(), inside = FocusNode();
        for (final node in [after, other, inside]) {
          addTearDown(node.dispose);
        }
        var visible = true, closing = false;
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => StatefulBuilder(
                builder: (_, setState) => Column(
                  children: [
                    if (visible)
                      Focus(
                        canRequestFocus: false,
                        onFocusChange: (focused) {
                          if (focused && closing) {
                            setState(() => visible = false);
                            if (moveFocus) other.requestFocus();
                          }
                        },
                        child: SdkDialogTrigger<void, void>(
                          controller: c,
                          label: 'Delete',
                        ),
                      ),
                    Focus(focusNode: after, child: const Text('Next row')),
                    Focus(focusNode: other, child: const Text('External')),
                    SdkDialog<void, void>(
                      modal: false,
                      controller: c,
                      title: 'Delete row?',
                      initialFocus: inside,
                      content: (_) => Focus(
                        focusNode: inside,
                        child: const Text('Confirm'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(inside.hasPrimaryFocus, isTrue);
        closing = true;
        c.close();
        await tester.pumpAndSettle();
        expect(find.text('Delete'), findsNothing);
        expect((moveFocus ? other : after).hasPrimaryFocus, isTrue);
      },
    );
  }
  for (final kind in [
    'dialog',
    'nonmodal dialog',
    'popover',
    'menu',
    'select',
    'date picker',
  ]) {
    for (final disabled in [false, true]) {
      testWidgets(
        'a dialog surviving a $kind and its successor restores focus (original disabled=$disabled)',
        (tester) async {
          final first = DialogController<void, void>(),
              second = DialogController<void, void>(),
              third = DialogController<void, void>();
          final preview = PopoverController<void, void>();
          final menu = SdkMenuController(const [MenuEntry('one', 'Option')]);
          final select = SelectController(const [
            SelectOption('one', 'Option'),
          ]);
          final date = DatePickerController(today: DateTime.utc(2026, 1, 1));
          final origin = FocusNode(),
              inside = FocusNode(),
              middle = FocusNode(),
              last = FocusNode();
          for (final node in [origin, inside, middle, last]) {
            addTearDown(node.dispose);
          }
          Widget panel(FocusNode node) =>
              Focus(focusNode: node, child: const Text('Panel content'));
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Focus(focusNode: origin, child: const Text('Origin')),
                      switch (kind) {
                        'popover' => SdkPopover<void, void>(
                          controller: preview,
                          label: 'Preview',
                          trigger: 'Primary',
                          initialFocusNode: inside,
                          content: (_) => panel(inside),
                        ),
                        'menu' => SdkMenu(controller: menu, label: 'Actions'),
                        'select' => SdkSelect(
                          controller: select,
                          label: 'Choose',
                          virtualFocus: false,
                          triggerBuilder: (_, _, _) => const Text('Fruit'),
                          optionBuilder: (v, _, _) => Text(v.label),
                        ),
                        'date picker' => SdkDatePicker(
                          controller: date,
                          label: 'Date',
                        ),
                        _ => SdkDialog<void, void>(
                          controller: first,
                          title: 'First',
                          trigger: 'Primary',
                          modal: kind == 'dialog',
                          initialFocus: inside,
                          content: (_) => panel(inside),
                        ),
                      },
                      SdkDialog<void, void>(
                        controller: second,
                        title: 'Second',
                        initialFocus: middle,
                        content: (_) => panel(middle),
                      ),
                      SdkDialog<void, void>(
                        controller: third,
                        title: 'Third',
                        initialFocus: last,
                        content: (_) => panel(last),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          final label = switch (kind) {
            'menu' => 'Actions',
            'select' => 'Fruit',
            'date picker' => 'Choose date',
            _ => 'Primary',
          };
          final trigger = Focus.of(tester.element(find.text(label)));
          origin.requestFocus();
          await tester.pump();
          switch (kind) {
            case 'popover':
              preview.open();
            case 'menu':
              menu.setOpen(true);
            case 'select':
              select.open();
            case 'date picker':
              date.setOpen(true);
            default:
              first.open();
          }
          await tester.pumpAndSettle();
          expect(origin.hasPrimaryFocus, isFalse);
          second.open();
          await tester.pumpAndSettle();
          expect(middle.hasPrimaryFocus, isTrue);
          third.open();
          await tester.pumpAndSettle();
          expect(last.hasPrimaryFocus, isTrue);
          if (disabled) origin.canRequestFocus = false;
          switch (kind) {
            case 'popover':
              preview.close();
            case 'menu':
              menu.setOpen(false);
            case 'select':
              select.dismiss();
            case 'date picker':
              date.setOpen(false);
            default:
              first.close();
          }
          await tester.pumpAndSettle();
          second.close();
          await tester.pumpAndSettle();
          expect(last.hasPrimaryFocus, isTrue);
          third.close();
          await tester.pumpAndSettle();
          expect((disabled ? trigger : origin).hasPrimaryFocus, isTrue);
        },
      );
    }
  }
  for (final family in ['dialog', 'nonmodal dialog', 'popover', 'menu']) {
    for (final remove in [false, true]) {
      testWidgets(
        'a $family whose detached trigger is ${remove ? 'removed' : 'disabled'} returns to the following control',
        (tester) async {
          final dialog = DialogController<void, void>();
          final popover = PopoverController<void, void>();
          final menu = SdkMenuController(const [MenuEntry('one', 'Option')]);
          final after = FocusNode(), inside = FocusNode();
          addTearDown(after.dispose);
          addTearDown(inside.dispose);
          var available = true;
          late StateSetter rebuild;
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xffffffff),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => StatefulBuilder(
                  builder: (_, setState) {
                    rebuild = setState;
                    Widget content(void _) =>
                        Focus(focusNode: inside, child: const Text('Editor'));
                    return Column(
                      children: [
                        Focus(
                          canRequestFocus: false,
                          child: Row(
                            children: [
                              const Focus(child: Text('Previous')),
                              if (available || !remove)
                                switch (family) {
                                  'popover' => SdkPopoverTrigger<void, void>(
                                    controller: popover,
                                    child: const Text('Inspect'),
                                    disabled: !available,
                                  ),
                                  'menu' => SdkMenuTrigger(
                                    controller: menu,
                                    child: const Text('Inspect'),
                                    disabled: !available,
                                  ),
                                  _ => SdkDialogTrigger<void, void>(
                                    controller: dialog,
                                    label: 'Inspect',
                                    disabled: !available,
                                  ),
                                },
                              Focus(
                                focusNode: after,
                                child: const Text('Next'),
                              ),
                            ],
                          ),
                        ),
                        switch (family) {
                          'popover' => SdkPopover<void, void>(
                            controller: popover,
                            label: 'Preview',
                            trigger: 'Primary',
                            initialFocusNode: inside,
                            content: content,
                          ),
                          'menu' => SdkMenu(controller: menu, label: 'Primary'),
                          _ => SdkDialog<void, void>(
                            controller: dialog,
                            title: 'Preview',
                            trigger: 'Primary',
                            initialFocus: inside,
                            modal: family == 'dialog',
                            content: content,
                          ),
                        },
                      ],
                    );
                  },
                ),
              ),
            ),
          );
          await tester.tap(find.text('Inspect'));
          await tester.pumpAndSettle();
          if (family == 'menu') {
            expect(menu.open, isTrue);
          } else {
            expect(inside.hasPrimaryFocus, isTrue);
          }
          rebuild(() => available = false);
          await tester.pumpAndSettle();
          if (family == 'menu') {
            menu.setOpen(false, reason: MenuReason.escape);
          } else if (family == 'popover') {
            popover.close();
          } else {
            dialog.close();
          }
          await tester.pumpAndSettle();
          expect(after.hasPrimaryFocus, isTrue);
        },
      );
    }
  }
}
