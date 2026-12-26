import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

import 'trigger_menu_test.dart' show FakeEditor;

/// Ports of the pinned upstream empty part cases in autocomplete.test.ts,
/// combobox.test.ts, command.test.ts, select.test.ts and
/// trigger-menu-status-option.test.ts. Dart owners report a status through the
/// controller.
void main() {
  const idle = AsyncOptionsStatus.idle,
      loading = AsyncOptionsStatus.loading,
      error = AsyncOptionsStatus.error;

  void check(
    void Function(AsyncOptionsStatus) status,
    bool Function() empty, [
    void Function()? arrive,
  ]) {
    status(loading);
    expect(empty(), isFalse);
    status(error);
    expect(empty(), isFalse);
    status(idle);
    expect(empty(), isTrue);
    if (arrive == null) return;
    arrive();
    expect(empty(), isFalse);
  }

  const fruits = [SelectOption('apple', 'Apple')];

  test('the select empty part waits for a load to end with no items', () {
    final c = SelectController(const []);
    final instance = selectPrimitive.create(
      SdkSelectOptions(id: 's', controller: c),
    );
    addTearDown(instance.dispose);
    check(
      c.syncStatus,
      () => instance.parts.empty.resolve(null).empty,
      () => c.replaceOptions(fruits),
    );
  });

  test('the combobox empty part waits for a load to end with no items', () {
    final c = ComboboxController(const []);
    final instance = comboboxPrimitive.create(
      SdkComboboxOptions(id: 'c', controller: c),
    );
    addTearDown(instance.dispose);
    c.show();
    check(
      c.syncStatus,
      () => instance.parts.empty.resolve(null).empty,
      () => c.replaceOptions(fruits),
    );
  });

  test('the autocomplete empty part waits for a load to end with nothing', () {
    final c = AutocompleteController(const []);
    final instance = autocompletePrimitive.create(
      SdkAutocompleteOptions(id: 'a', controller: c),
    );
    addTearDown(instance.dispose);
    c.show();
    check(
      c.syncStatus,
      () => instance.parts.empty.resolve(null).empty,
      () => c.replaceOptions(fruits),
    );
  });

  test('the command empty part waits for a load to end with no commands', () {
    final c = CommandController(const []);
    final instance = commandPrimitive.create(
      SdkCommandOptions(id: 'c', controller: c),
    );
    addTearDown(instance.dispose);
    check(c.syncOptionStatus, () => instance.parts.empty.resolve(null).empty);
  });

  test('the trigger menu empty part waits for the status to be idle', () {
    final editor = FakeEditor();
    final menu = TriggerMenuController.withEditor(editor.adapter, const [
      TriggerDefinition('@'),
    ]);
    final instance = triggerMenuPrimitive.create(
      SdkTriggerMenuOptions(id: 't', controller: menu),
    );
    addTearDown(instance.dispose);
    menu.bindEmptyPart();
    editor.type('@z');
    check(
      (status) => menu.syncOptions(menu.match!, const [], status: status),
      () => instance.parts.empty.resolve(null).empty,
    );
  });
}
