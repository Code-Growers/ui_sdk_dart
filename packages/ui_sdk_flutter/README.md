# ui_sdk_flutter

Agent-first UI for Flutter. Expose widget state and actions through the same agent API as Jaspr.

## Quickstart for agents

Paste this prompt into your coding agent, from the root of your app. The agent installs the package and the skill, wires one workflow, and checks that an agent can find and operate it.

<!-- agent-prompt:flutter -->
```text
Add UI SDK Dart to this Flutter app so agents can discover and operate its controls.

1. Read https://github.com/Code-Growers/ui_sdk_dart/blob/main/llms.txt and the
   guides it links to.
2. Run `flutter pub add ui_sdk_flutter`. It needs Flutter 3.50.
3. If you support skills, install ui-sdk-core-agent:
   npx skills@latest add Code-Growers/ui_sdk_dart --skill ui-sdk-core-agent
4. If the project has an AGENTS.md, link the guide and llms.txt from it.
5. Wrap one existing workflow in SdkObservationScope with an
   ObservationRegistry. Check that registry.snapshot() lists its controls and
   that registry.act() runs one action along the path a user would take.
6. For a control inside a closed panel, register an AgentRevealPath and test
   that an agent can open the panel and reach the control.
```
<!-- /agent-prompt -->

## Agent workflow comparison

Measured live on an iOS Simulator (iPhone 17 Pro, iOS 26.5) running a production-scale Flutter mobile application (bottom-tab navigation, nested settings routes, toggles, a modal pass sheet, and confirmation-gated account actions) comparing a standard device accessibility-tree loop (`mobile-mcp`) against `ObservationRegistry` + `AgentRevealPath` over the Dart VM Service:

| Scenario | Before (device a11y loop) | After (`ui_sdk_flutter`) | Tool calls delta | Snapshot payload (Before → After) |
| --- | ---: | ---: | ---: | --- |
| **Nested appearance setting** (Switch tab → open theme settings → select dark → back) | 8 calls | 2 calls | **-75%** | 4 snapshots (29,832 chars) → 1 (1,352 chars) |
| **Notification preference toggle** (Open notifications → toggle switch → back) | 6 calls | 1 call | **-83%** | 3 snapshots (27,741 chars) → 0 |
| **Accessibility preference toggle** (Open accessibility → toggle reduce motion → back) | 6 calls | 1 call | **-83%** | 3 snapshots (26,561 chars) → 0 |
| **Modal sheet open & dismiss** (Switch tab → open modal sheet → close) | 6 calls | 1 call | **-83%** | 3 snapshots (25,811 chars) → 0 |
| **Guarded sign-out & delete check** (Switch tab → scroll → sign-out sheet → cancel + delete guardrail) | 8 calls | 2 calls | **-75%** | 4 snapshots (32,304 chars) → 0 |
| **Total (5 scenarios)** | **34 calls** | **7 calls** | **-79%** | **17 snapshots (142,249 chars) → 1 (1,352 chars, -99.0%)** |

End-to-end wall-clock time across the five scenarios dropped from **58.0 s** to **0.67 s** (-98.8%), off-screen scroll and modal scrim hit-test failures were eliminated, and destructive actions marked with `confirm` were deterministically blocked with `AgentStatus.confirmationRequired` instead of relying on prompt discipline.

## Install the preview

```sh
flutter pub add ui_sdk_flutter:^0.1.0-dev.12
```

```dart
import 'package:ui_sdk_flutter/ui_sdk_flutter.dart';
```

## Agent tools, DevTools & MCP

- **In-app LLM tools**: wrap your `ObservationRegistry` in `AgentToolDispatcher(registry, allow: ...)` and pass `agentTools` (`act`, `query`, `snapshot`) directly to your LLM SDK's function-calling API.
- **Flutter DevTools tab & external MCP**: call `registerFlutterAgentTools(registry)` in your app to expose `ext.ui_sdk.tools` and `ext.ui_sdk.call` over the Dart VM Service. This powers both:
  - the bundled **UI SDK Flutter DevTools tab** (semantic overview of mounted controls, state, choices, and an interactive action runner), and
  - external MCP clients via `dart run ui_sdk_core:ui_sdk_mcp`, with the VM Service URI in the `UI_SDK_VM_SERVICE_URI` environment variable.

See the [quickstart](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/get-started.md) for SDK requirements and Git setup. The [agent installation guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/install-with-an-agent.md) includes a setup prompt and instructions for the bundled skill. The [runtime guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/connect-an-agent.md) shows discovery, a path into a closed view, and a typed action.

The port follows Vercel UI SDK revision `4f2cdaf`. See the [coverage audit](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md) for renderer behavior and open parity work.
