import 'package:test/test.dart';
import 'package:ui_sdk_core/ui_sdk_core.dart';

void main() {
  test(
    'a step reaches the tooltip that shares its trigger with a button',
    () async {
      final agent = ObservationRegistry();
      final trigger = Object();
      var open = false, presses = 0;
      agent.attach(
        'button',
        label: 'Save',
        trigger: () => trigger,
        read: () => {},
        actions: () => {
          'press': (_) {
            presses++;
            return true;
          },
        },
      );
      agent.attach(
        'tooltip',
        label: 'Save',
        trigger: () => trigger,
        read: () => {'open': open},
        actions: () => {
          'setOpen': (args) {
            open = args.single == true;
            return true;
          },
        },
      );
      final opened = await agent.act([
        AgentStep('Save', 'setOpen', [true]),
      ]);
      expect(opened.message, isNull);
      expect(opened.status, AgentStatus.completed);
      expect(open, isTrue);
      final pressed = await agent.act([AgentStep('Save', 'press')]);
      expect(pressed.message, isNull);
      expect(presses, 1);
    },
  );

  test(
    'a wrong guess reads two pages of a long list and counts the rest',
    () async {
      final agent = ObservationRegistry();
      final visited = <int>[];
      void Function()? leave;
      void show(int page) {
        leave?.call();
        final row = agent.attach(
          'checkbox',
          label: 'Order $page',
          read: () => {'checked': false},
          actions: () => {'setChecked': (_) => true},
        );
        leave = row.detach;
      }

      show(1);
      final pages = paginationPrimitive.create(
        SdkPaginationOptions.declarative(
          pageCount: 6,
          onPageChange: (change) {
            visited.add(change.value);
            show(change.value);
          },
        ),
        observer: agent,
        label: 'Pages',
      );
      addTearDown(pages.dispose);
      final outcome = await agent.act([AgentStep('Order 99', 'press')]);
      expect(outcome.status, isNot(AgentStatus.completed));
      printOnFailure('${outcome.message} $visited');
      expect(outcome.message, contains('page 2: Order 2.'));
      expect(outcome.message, contains('page 3: Order 3.'));
      expect(outcome.message, contains('3 more pages'));
      expect(pages.api.page, 1);
    },
  );
}
