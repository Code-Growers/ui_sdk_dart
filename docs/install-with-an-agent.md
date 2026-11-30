# Install with a coding agent

Use this prompt in an existing Dart app.

```text
Set up UI SDK Dart for this app. Identify whether the app uses Jaspr or Flutter
and check the SDK version. Read https://github.com/Code-Growers/ui_sdk_dart/blob/main/docs/get-started.md
and https://github.com/Code-Growers/ui_sdk_dart/blob/main/llms.txt.

Use the renderer package and the preview version from the guide. If the
preview is unavailable on pub.dev, use an available repository checkout and
the local override documented in the guide.

Install the ui-sdk-core-agent skill if this coding agent supports skills. Add links
to the quickstart and machine reference to the project's AGENTS.md if it
exists. Wrap one existing control in SdkObservationScope, expose its intended
actions, and verify agent discovery and one action along the same UI path a
user would take. For a control inside a closed panel, add an AgentRevealPath
and test that the agent can open the panel and find the control.
```

## Install the skill

The Dart skills CLI looks for skills in direct dependencies. Add `ui_sdk_core` as a direct dev dependency if your app only depends on a renderer. Use the Flutter command in Flutter projects.

```sh
dart pub add --dev ui_sdk_core:^0.1.0-dev.1
flutter pub add --dev ui_sdk_core:^0.1.0-dev.1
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
