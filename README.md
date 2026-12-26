# UI SDK Dart

**Agent-first UI for Dart apps. Give agents a way to navigate and operate your app through its existing controls.**

## Quickstart for agents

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

Agents can discover controls by name, read their current state, follow app-defined paths to open panels or reach controls that have yet to mount, and invoke the same actions users do. Apps choose what to expose and can require confirmation, redact sensitive values, and support undo for controls that provide it. Jaspr is the primary renderer, and Flutter uses the same agent API.

A Dart-native port of [Vercel UI SDK at revision 4f2cdaf](https://github.com/vercel-labs/ui/tree/4f2cdaf3f49269d88ef98f05ed3e6a10c6364e0a). [Coverage](COVERAGE.md) tracks each upstream family and the implementation status of both renderers.

- `packages/ui_sdk_core` contains platform-independent controllers, value constraints, change events, and navigation logic.
- `packages/ui_sdk_jaspr` renders semantic HTML and handles browser input after hydration.
- `packages/ui_sdk_flutter` provides widgets, focus management, pointer handling, and platform semantics around the same core.

## Get started

The preview is published on pub.dev. [Jaspr](https://pub.dev/packages/ui_sdk_jaspr) · [Flutter](https://pub.dev/packages/ui_sdk_flutter) · [Dart core](https://pub.dev/packages/ui_sdk_core) · [Documentation site](https://code-growers.github.io/ui_sdk_dart/)

- [Install UI SDK Dart](docs/get-started.md)
- [Install with a coding agent and add the skill](docs/install-with-an-agent.md)
- [Connect an agent to your running app](docs/connect-an-agent.md)
- [Jaspr and Flutter renderer differences](docs/renderer-differences.md)
- [Machine-readable guide](llms.txt)

## Give an agent a path through your app

Wrap the relevant controls in `SdkObservationScope` and pass an `ObservationRegistry`. Use `registry.snapshot()` to read mounted controls, their current state and available actions. Use `registry.revealTargets()` to list destinations with a registered path, and `registry.act()` to run typed steps by control reference or unique label. Connect these methods to the tools your agent uses. Jaspr buttons derive their observation label from their rendered name. Flutter buttons accept `observationLabel` on the widget. Use `confirm` for actions that need the caller's approval, on a button, a primitive or a single item like a `MenuEntry` or a `SelectOption`. `destructive` only changes how an item looks, so a destructive item needs `confirm` too.

In Jaspr, place `SdkDomObservation` inside the observation scope to expose existing native controls. The default selector finds controls marked with `data-agent-native` and uses their accessible names. Use `data-agent-confirm` for an approval prompt, `data-agent-secret` to redact a value, or `data-agent-hidden` to exclude a control. All three also count around any UI SDK component, and `data-agent-confirm` in the attributes one takes. Connect an agent lists [what stays private](docs/connect-an-agent.md#keep-something-private) and [where an approval mark counts on a single item](docs/connect-an-agent.md#ask-a-person-first).

To reach an editor in an unmounted accordion section, register an `AgentRevealPath` with the editor's label and the normal accordion action. Supply `settled` to wait for the renderer to mount the next control after each disclosure. Call the returned disposer when the route leaves the app.

```dart
final unregister = registry.registerRevealPath(
  AgentRevealPath(
    'Digest frequency',
    [AgentStep('Settings', 'open', ['notifications'])],
    settled: waitForNextFrame,
  ),
);

final result = await registry.act([
  AgentStep.expect('Digest frequency', 'Weekly'),
  AgentStep('Digest frequency', 'setValue', ['Daily']),
]);
```

## Measured impact in a Jaspr admin app

On a production-scale SSR Jaspr admin application (list with a closed filter sheet and nested accordions, tabbed detail view, validated create form, and a confirmation-gated delete action), replacing a standard browser accessibility-snapshot loop with `ObservationRegistry` + `AgentRevealPath` produced:

| Scenario | Before (DOM / a11y loop) | After (`ui_sdk_jaspr`) | Tool calls delta | Snapshot payload (Before → After) |
| --- | ---: | ---: | ---: | --- |
| **Nested filter** (Closed sheet → closed accordion → text + select → apply) | 12 calls | 3 calls | **-75%** | 5 snapshots (20,320 chars) → 1 (678 chars) |
| **Remove filter chip + sort column + clear filters** | 6 calls | 1 call | **-83%** | 3 snapshots (7,871 chars) → 0 |
| **Open record detail + switch 2 tabs** | 7 calls | 2 calls | **-71%** | 4 snapshots (11,453 chars) → 0 |
| **Open create form + fill fields + check validation** | 7 calls | 2 calls | **-71%** | 2 snapshots (7,357 chars) → 0 |
| **Guarded destructive flow** (Danger-zone tab → Delete) | 10 calls | 3 calls | **-70%** | 5 snapshots (13,427 chars) → 0 |
| **Total (5 scenarios)** | **42 calls** | **11 calls** | **-74%** | **19 snapshots (60,428 chars) → 1 (678 chars, -98.9%)** |

End-to-end runtime dropped from **11.9 s** to **8.4 s** (-29%), discovery payload dropped by **98.9%**, and destructive actions marked with `data-agent-confirm` were blocked automatically with `AgentStatus.confirmationRequired`.

## Related packages on pub.dev

Naked UI is a headless Flutter widget library with accessibility semantics, keyboard behavior, and observable interaction states such as focus and hover. Its public API documents widget behavior and composition. UI SDK Dart adds an app-level registry for agent discovery, navigation, and actions. [Naked UI on pub.dev](https://pub.dev/packages/naked_ui) · [Naked UI API reference](https://pub.dev/documentation/naked_ui/latest/)

Jaspr also has a component library inspired by shadcn/ui. [shadcn_jaspr on pub.dev](https://pub.dev/packages/shadcn_jaspr)

## Try the Jaspr demo

With Dart and Jaspr CLI 0.24.0-beta.3 installed:

```sh
cd example
dart pub get
jaspr build
python3 -m http.server 8427 --bind 127.0.0.1 --directory build/jaspr
```

Open http://127.0.0.1:8427. Focus Overview and press ArrowRight to inspect the disabled Draft tab. Press ArrowRight again and Enter to display Keyboard. Under Select, focus Release status and press ArrowDown to open. Type “ready” in the filter and press Enter to choose Ready. Escape dismisses the popup and returns focus to the trigger. CSS lives in the example, so consumers can style the same markup independently.

In the command demo, Command+Shift+Y on macOS or Ctrl+Shift+Y elsewhere runs **Show report** when the browser delivers the shortcut. The demo also includes a token editor. Type `@` in **Review message**, use the arrow keys to select a reviewer, and press Enter. Under **Image Cropper**, drag a handle, rotate the preview, then use **Export crop** and **Download PNG** to inspect the cropped pixels. The sample image comes from the [upstream UI SDK launch announcement](https://github.com/vercel-labs/ui/blob/5afb3628d100420b117820a93b904d4a0212ab7f/apps/docs/public/changelog/ui-sdk-launch.webp).

Use `TriggerMenuController.withEditor` to attach suggestions to an app-owned editor. Its `TextEditorAdapter` supplies text offsets, selection, change notifications and an edit callback. The optional `rectAt` callback anchors the list to the caret. Provide the editor through `SdkTriggerMenu.editorBuilder`. In Jaspr, apply the builder's supplied attributes to the focused editor element.

Select keeps virtual option focus by default. Pass `virtualFocus: false` in either renderer to move keyboard focus to the active option in a non-searchable Select. A searchable Select keeps focus on its editor. Its controller accepts `emptyItems` for recent choices. Select, Combobox, Autocomplete and Command accept an `announcement` callback for localized search results. Return `null` to silence a message. Use `SdkMatchedText` inside an option builder to emphasize the matching part of each label. Both demos use it in Release status.

Select, Combobox and Autocomplete accept `PopupModality.nonmodal` to allow outside presses through, `PopupModality.pointer` to consume the dismissing press, or `PopupModality.modal` to keep interaction inside the popup. Both anchored panels and bottom sheets support these settings.

### Place an overlay in an existing DOM container

Jaspr dialogs, drawers, menus, navigation menus, popovers and choice controls accept a CSS selector through `container`. Declare the target in the page and pass its selector, such as `container: '#overlays'`. The panel renders inline on the server and mounts in the target on the client. Its Dart ancestors still provide controller and observation scopes.

### Open notifications and confirmations from application code

Create a registry with `createOverlays()` and pass it to `SdkOverlayHost` around the app content. Call `registry.toaster.show('Saved')` to display a notification, or await `registry.confirm(const ConfirmOptions('Publish this report?'))` for a decision. Use an app-owned registry when serving multiple sessions.

## Try the Flutter demo

```sh
cd example_flutter
flutter pub get
flutter run -d chrome
```

Filter the release status to **Ready**, toggle reviewer notifications, and choose **Review changes**. The confirmation displays both values and saving shows a dismissible toast. Run `flutter test` in the same directory to exercise this flow.

## Author a primitive

Define reusable behavior with `PrimitiveDefinition` in `ui_sdk_core`. Its API factory runs once per instance. Methods read current options through `context.options`. Inspect `primitiveSchemas['select']` to read the pinned option names, slot names, property types and inherited properties. Its `readAttributes` method converts kebab-case HTML attributes to option values. Each typed slot derives the state and actions needed by one part of a component. Attach another controller with `context.listenTo` and release resources with `context.onDispose`.

Mount a definition with `SdkPrimitive` from either renderer. The host synchronizes new options and disposes the instance on unmount. For example, the [Jaspr mute button](example/lib/primitive_demo.dart) supplies its own HTML and uses the [shared toggle definition](packages/ui_sdk_core/lib/src/toggle_primitive.dart) for its behavior. The same definition backs both adapters' public `SdkToggle`.

## Verify

```sh
(cd packages/ui_sdk_core && dart pub get && dart test)
(cd packages/ui_sdk_jaspr && dart pub get && dart test && dart test -p chrome -j 1 test/*_browser_test.dart)
(cd packages/ui_sdk_flutter && flutter pub get && flutter test)
```

Tabs and Select update mounted adapters when their controllers change, including programmatic selection and popup dismissal. Tabs default to automatic activation. The demo uses manual activation so you can move focus before selecting a panel.

In the demo, focus Minimum price and press End. The lower handle stops five steps below the upper handle. In Delivery method, ArrowRight skips the disabled Express option.
