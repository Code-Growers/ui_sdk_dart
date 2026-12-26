# ui_sdk_jaspr

Agent-first UI for Jaspr. Expose semantic HTML controls and use app-defined paths to reach controls inside closed views.

## Quickstart for agents

Paste this prompt into your coding agent, from the root of your app. The agent installs the package and the skill, wires one workflow, and checks that an agent can find and operate it.

<!-- agent-prompt:jaspr -->
```text
Add UI SDK Dart to this Jaspr app so agents can discover and operate its controls.

1. Read https://github.com/Code-Growers/ui_sdk_dart/blob/main/llms.txt and the
   guides it links to.
2. Run `dart pub add ui_sdk_jaspr`. It needs Dart 3.13 and Jaspr 0.24.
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

Measured on a production-scale SSR Jaspr admin application (list with filter sheet and nested accordions, detail tabs, create form with validation, and a confirmation-gated delete flow) comparing a standard browser accessibility-snapshot loop against `ObservationRegistry` + `AgentRevealPath`:

| Scenario | Before (DOM / a11y loop) | After (`ui_sdk_jaspr`) | Tool calls delta | Snapshot payload (Before → After) |
| --- | ---: | ---: | ---: | --- |
| **Nested filter** (Closed sheet → closed accordion → text + select → apply) | 12 calls | 3 calls | **-75%** | 5 snapshots (20,320 chars) → 1 (678 chars) |
| **Remove filter chip + sort column + clear filters** | 6 calls | 1 call | **-83%** | 3 snapshots (7,871 chars) → 0 |
| **Open record detail + switch 2 tabs** | 7 calls | 2 calls | **-71%** | 4 snapshots (11,453 chars) → 0 |
| **Open create form + fill fields + check validation** | 7 calls | 2 calls | **-71%** | 2 snapshots (7,357 chars) → 0 |
| **Guarded destructive flow** (Danger-zone tab → Delete) | 10 calls | 3 calls | **-70%** | 5 snapshots (13,427 chars) → 0 |
| **Total (5 scenarios)** | **42 calls** | **11 calls** | **-74%** | **19 snapshots (60,428 chars) → 1 (678 chars, -98.9%)** |

End-to-end wall-clock time across the five scenarios dropped from **11.9 s** to **8.4 s** (-29%), and destructive actions marked with `data-agent-confirm` were deterministically blocked with `AgentStatus.confirmationRequired` instead of relying on prompt discipline.

## Install the preview

```sh
dart pub add ui_sdk_jaspr:^0.1.0-dev.12
```

```dart
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';
```

See the [quickstart](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/get-started.md) for SDK requirements and Git setup. The [agent installation guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/install-with-an-agent.md) includes a setup prompt and instructions for the bundled skill. The [runtime guide](https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/connect-an-agent.md) shows discovery, a path into a closed view, and a typed action.

The port follows Vercel UI SDK revision `4f2cdaf`. See the [coverage audit](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md) for renderer behavior and open parity work.
