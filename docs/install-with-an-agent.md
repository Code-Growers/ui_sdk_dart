# Install with a coding agent

Paste the prompt for your renderer into your coding agent, from the root of your app. The agent installs the package and the skill, wires one workflow, and checks that an agent can find and operate it.

<!-- agent-prompt:both -->
### Jaspr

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

### Flutter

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

## Install the skill

The Dart skills CLI looks for skills in direct dependencies. Add `ui_sdk_core` as a direct dev dependency if your app only depends on a renderer. Use the Flutter command in Flutter projects.

```sh
dart pub add --dev ui_sdk_core:^0.1.0-dev.11
flutter pub add --dev ui_sdk_core:^0.1.0-dev.11
```

Install the bundled skill for Codex. Substitute the name of your agent when needed.

```sh
dart run skills@ get --package ui_sdk_core --skill ui-sdk-core-agent --agent codex
```

You can also install it directly from the public repository.

```sh
npx skills@latest add Code-Growers/ui_sdk_dart --skill ui-sdk-core-agent
```

The package copy of the skill lives at `skills/ui-sdk-core-agent/SKILL.md` inside `ui_sdk_core`. Open that file directly if your agent has no skill installer.

[Connect an agent to a running app](connect-an-agent.md)
