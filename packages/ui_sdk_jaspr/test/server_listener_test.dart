@TestOn('vm')
library;

import 'package:jaspr/dom.dart';
import 'package:jaspr_test/server_test.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

void main() {
  testServer(
    'server requests do not keep listeners on controllers shared between requests',
    (tester) async {
      final toolbar = ToolbarController([
        const ToolbarItem.button('bold', 'Bold'),
      ]);
      final toggles = ToggleGroupController(const [ToggleItem('a', 'Align')]);
      final pages = PaginationController(pageCount: 8);
      final checks = CheckboxGroupController(const [CheckboxChoice('a', 'A')]);
      final number = NumberInputController(initial: 1);
      final menu = SdkMenuController(const [MenuEntry('one', 'One')]);
      final tree = TreeController([TreeItem('a', 'File')]);
      final controllers = {
        'toolbar': toolbar,
        'toggle group': toggles,
        'pagination': pages,
        'checkbox group': checks,
        'number input': number,
        'menu': menu,
        'tree': tree,
      };
      tester.pumpComponent(
        div([
          SdkToolbar(id: 'tools', label: 'Tools', controller: toolbar),
          SdkToggleGroup(id: 'align', label: 'Align', controller: toggles),
          SdkPagination(controller: pages),
          SdkCheckboxGroup(id: 'checks', label: 'Checks', controller: checks),
          SdkNumberInput(controller: number, id: 'qty', label: 'Quantity'),
          SdkMenu(id: 'menu', label: 'Menu', controller: menu),
          SdkTree(controller: tree, id: 'tree', label: 'Files'),
        ]),
      );
      for (var i = 0; i < 2; i++) {
        final result = await tester.request('/');
        expect(result.statusCode, 200);
        expect(result.document!.getElementById('tools'), isNotNull);
        expect({
          for (final MapEntry(:key, :value) in controllers.entries)
            if (value.hasListeners) key,
        }, isEmpty);
      }
    },
  );
}
