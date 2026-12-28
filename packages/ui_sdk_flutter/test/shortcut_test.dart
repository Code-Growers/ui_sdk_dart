import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

void main() {
  testWidgets(
    'host dispatches modified editor shortcut and leaves plain typing alone',
    (tester) async {
      final registry = SdkShortcutRegistry();
      var hits = 0;
      registry.register(ShortcutBinding('ctrl+j', () => hits++));
      registry.register(ShortcutBinding('j', () => hits += 10));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkShortcutHost(
            registry: registry,
            child: SdkInput(label: 'Query', controller: InputController()),
          ),
        ),
      );
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      expect(hits, 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(hits, 1);
    },
  );

  testWidgets(
    'punctuation held with Option matches by physical key when the layout types another character',
    (tester) async {
      final heard = <String>[];
      final registry = SdkShortcutRegistry()
        ..register(ShortcutBinding('alt+,', () => heard.add('settings')));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SdkShortcutHost(
            registry: registry,
            child: const Focus(autofocus: true, child: SizedBox()),
          ),
        ),
      );
      await tester.pump();
      Future<void> press(String character, PhysicalKeyboardKey physical) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyDownEvent(
          LogicalKeyboardKey.comma,
          physicalKey: physical,
          character: character,
        );
        await tester.sendKeyUpEvent(
          LogicalKeyboardKey.comma,
          physicalKey: physical,
        );
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      }

      await press('≤', PhysicalKeyboardKey.comma);
      expect(heard, ['settings']);
      // Another ASCII character on that key means the layout moved it.
      await press('w', PhysicalKeyboardKey.comma);
      expect(heard, ['settings']);
    },
  );

  Future<void> pumpPage(WidgetTester tester, Widget child) => tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xffffffff),
      onGenerateRoute: (_) =>
          PageRouteBuilder<void>(pageBuilder: (_, _, _) => child),
    ),
  );
  Future<void> pumpHost(
    WidgetTester tester,
    SdkShortcutRegistry registry,
    Widget child,
  ) => pumpPage(tester, SdkShortcutHost(registry: registry, child: child));

  testWidgets('a sequence runs once its steps are pressed within a second', (
    tester,
  ) async {
    final ran = <String>[];
    final registry = SdkShortcutRegistry()
      ..register(ShortcutBinding('g', () => ran.add('go')))
      ..register(ShortcutBinding('g then i', () => ran.add('inbox')))
      ..register(ShortcutBinding('g then ?', () => ran.add('help')));
    await pumpHost(
      tester,
      registry,
      const Focus(autofocus: true, child: SizedBox()),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    expect(ran, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
    expect(ran, ['inbox']);
    // Shift alone on the way to the next step leaves the sequence going.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '?');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(ran, ['inbox', 'help']);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.pump(const Duration(seconds: 1));
    expect(ran, ['inbox', 'help', 'go']);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
    expect(ran, ['inbox', 'help', 'go']);
  });

  testWidgets('a key that a focused control handles ends the sequence', (
    tester,
  ) async {
    final ran = <String>[];
    final registry = SdkShortcutRegistry()
      ..register(ShortcutBinding('g then i', () => ran.add('inbox')));
    await pumpHost(
      tester,
      registry,
      Focus(
        autofocus: true,
        onKeyEvent: (_, event) => event.logicalKey == LogicalKeyboardKey.keyX
            ? KeyEventResult.handled
            : KeyEventResult.ignored,
        child: const SizedBox(),
      ),
    );
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.keyG,
      LogicalKeyboardKey.keyX,
      LogicalKeyboardKey.keyI,
    ]) {
      await tester.sendKeyEvent(key);
    }
    expect(ran, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
    expect(ran, ['inbox']);
  });

  testWidgets('nested hosts of one registry hear each step once', (
    tester,
  ) async {
    final ran = <String>[];
    final registry = SdkShortcutRegistry()
      ..register(ShortcutBinding('g then g', () => ran.add('top')))
      ..register(ShortcutBinding('ctrl+k then s', () => ran.add('save')));
    await pumpHost(
      tester,
      registry,
      SdkShortcutHost(
        registry: registry,
        child: const Focus(autofocus: true, child: SizedBox()),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    expect(ran, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    expect(ran, ['top']);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    expect(ran, ['top', 'save']);
  });

  testWidgets('triggers and menu items take sequences and share their steps', (
    tester,
  ) async {
    final ran = <String>[];
    final dialog = DialogController<Object?, Object?>();
    final popover = PopoverController<Object?, Object?>();
    final menu = SdkMenuController([
      MenuEntry('go', 'Go', shortcut: 'g', onSelect: (_) => ran.add('go')),
      MenuEntry(
        'inbox',
        'Inbox',
        shortcut: 'g then i',
        onSelect: (_) => ran.add('inbox'),
      ),
    ]);
    await pumpPage(
      tester,
      Column(
        children: [
          SdkMenu(label: 'Menu', controller: menu),
          SdkDialogTrigger(
            label: 'Dialog',
            shortcut: 'g then d',
            controller: dialog,
          ),
          SdkPopover(
            trigger: 'Popover',
            label: 'Popover',
            triggerShortcut: 'g then p',
            controller: popover,
            content: (_) => const Text('Content'),
          ),
        ],
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    expect(dialog.isOpen, isTrue);
    expect(ran, isEmpty);
    dialog.close();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    expect(popover.isOpen, isTrue);
    popover.close();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
    await tester.pump();
    expect(ran, ['inbox']);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.pump(const Duration(seconds: 1));
    expect(ran, ['inbox', 'go']);
  });
}
