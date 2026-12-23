import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

const _options = [
  SelectOption('a', 'Apple'),
  SelectOption('b', 'Avocado'),
  SelectOption('c', 'Cherry'),
  SelectOption('d', 'Date'),
];

void main() {
  test('listbox keys skip options the page hides', () {
    final c = ListboxController(_options)
      ..hidesOption = {'a', 'b', 'd'}.contains;
    c.handleKey('ArrowDown');
    expect(c.active, 'c');
    c.handleKey('ArrowDown');
    expect(c.active, 'c');
    c.handleKey('End');
    expect(c.active, 'c');
    c.hidesOption = {'b'}.contains;
    c.handleKey('Home');
    expect(c.active, 'a');
    c.handleKey('ArrowDown');
    expect(c.active, 'c');
  });

  test('select keys and typeahead skip options the page hides', () {
    final c = SelectController(_options)..hidesOption = {'a', 'd'}.contains;
    addTearDown(c.dispose);
    c.open();
    c.boundary(last: true);
    expect(c.active, 'c');
    c.step(1);
    expect(c.active, 'b');
    c.type('d', Duration.zero);
    expect(c.active, 'b');
  });

  test('combobox and command keys skip options the page hides', () {
    final combobox = ComboboxController(_options)..hidesOption = {'b'}.contains;
    addTearDown(combobox.dispose);
    combobox
      ..show()
      ..handleKey('Home');
    final first = combobox.active;
    combobox.handleKey('ArrowDown');
    expect(combobox.active, first == 'a' ? 'c' : 'a');
    final command = CommandController(const [
      CommandItem('a', 'Apple'),
      CommandItem('b', 'Bread'),
      CommandItem('c', 'Cherry'),
    ])..hidesOption = {'b'}.contains;
    addTearDown(command.dispose);
    expect(command.active, 'a');
    command.move(1);
    expect(command.active, 'c');
    command.move(-1);
    expect(command.active, 'a');
  });

  test(
    'a pointer leaving a menu row without moving keeps the submenu open',
    () {
      final c = SdkMenuController(const [
        MenuEntry(
          'page',
          'Page',
          kind: MenuEntryKind.submenu,
          children: [MenuEntry('inside', 'Inside')],
        ),
      ], initialOpen: true);
      final pointer = MenuPointer(c);
      addTearDown(() {
        pointer.dispose();
        c.dispose();
      });
      c.enter('page');
      pointer.track((x: 4, y: 4));
      pointer.leave(0, 'page', (x: 4, y: 4));
      expect(pointer.crossing, isFalse);
      pointer.leave(0, 'page', (x: 9, y: 4));
      expect(pointer.crossing, isTrue);
    },
  );
}
