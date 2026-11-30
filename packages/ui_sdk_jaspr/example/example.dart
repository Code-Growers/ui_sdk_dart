import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

/// Mount this surface in the hydrated part of your Jaspr app.
Component releaseControls({
  required ObservationRegistry registry,
  required SelectController status,
}) => SdkObservationScope(
  registry: registry,
  child: SdkSelect(
    id: 'release-status',
    label: 'Release status',
    placeholder: 'Choose a status',
    controller: status,
  ),
);
