---
name: ui-sdk-core-agent
description: Integrate UI SDK Dart in Jaspr or Flutter. Use when implementing agent-discoverable controls, app-defined navigation and typed actions, or building a custom UI SDK Dart primitive.
---

# UI SDK Dart

Read the [installation guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/get-started.md) and inspect the project's installed package sources for the matching API. Use `package:ui_sdk_jaspr/ui_sdk_jaspr.dart` for Jaspr or `package:ui_sdk_flutter/ui_sdk_flutter.dart` for Flutter. Both export the shared Dart controllers.

## Make a workflow usable by an agent

1. Keep the app's normal controls, controller ownership and validation. Wrap the intended surface in `SdkObservationScope` with a session-owned `ObservationRegistry`. Give controls unique labels.
2. Inspect `snapshot()` for mounted state and actions. Use `revealTargets()` to discover declared destinations and `act()` to run ordered `AgentStep` objects. Check the resulting status before claiming success.
3. Give an unmounted destination an `AgentRevealPath` through existing disclosure actions. Provide `settled` to wait until the renderer mounts the target. Dispose the registration when its owner leaves.
4. Share the existing user action, including its validation and cancellation. Use confirmation for the app's approval flow and set secrets or off-limits controls at the observation boundary. Jaspr can opt existing native markup in with `SdkDomObservation` and `data-agent-native` inside the scope.
5. Exercise a visible action and navigation into a closed view through the actual renderer. Verify any approval or redaction behavior the integration depends on.

## Build a custom primitive

Check the [component catalogue](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md) first. If the existing parts cannot express the interaction, define typed state and typed slots with `PrimitiveDefinition` in the shared core and mount it with `SdkPrimitive`. Read options through the primitive context and release subscriptions on disposal. Render semantic HTML in Jaspr or purpose-built Flutter widgets around that behavior. Test keyboard and focus behavior alongside the agent action.
