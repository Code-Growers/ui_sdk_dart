import 'package:ui_sdk_core/ui_sdk_core.dart';

Future<void> main() async {
  final registry = ObservationRegistry();
  var frequency = 'Weekly';
  final control = registry.attach(
    'select',
    label: 'Digest frequency',
    read: () => {'value': frequency},
    actions: () => {
      'setValue': (values) {
        if (values.length != 1 || values.single != 'Daily') return false;
        frequency = 'Daily';
        return true;
      },
    },
  );

  final result = await registry.act([
    AgentStep.expect('Digest frequency', 'Weekly'),
    AgentStep('Digest frequency', 'setValue', ['Daily']),
  ]);
  print('${result.status.name}: $frequency');
  control.detach();
}
