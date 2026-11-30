import 'package:flutter/widgets.dart';
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';

Widget releaseControls({
  required ObservationRegistry registry,
  required SelectController status,
}) => SdkObservationScope(
  registry: registry,
  child: SdkSelect(
    controller: status,
    label: 'Release status',
    triggerBuilder: (option, _, _) => Text(option?.label ?? 'Choose a status'),
    optionBuilder: (option, _, _) => Text(option.label),
  ),
);
