# Connect an agent to a running app

Create an `ObservationRegistry` for the active app session and pass it to `SdkObservationScope` around the controls you want to expose. Start with one workflow and give its controls unique names.

Expose the following registry methods through the agent tools your application already uses.

| Method | Purpose |
| --- | --- |
| `snapshot()` | Read mounted controls, state, current actions, and available choices |
| `revealTargets()` | Find named destinations with a registered path |
| `act(steps, allow: ...)` | Run typed steps and report the outcome |

For example, an agent can change Digest frequency in a closed Settings section after checking the current choice. Register the route when this part of the app mounts, and call the returned disposer when it unmounts.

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

Supply a renderer-appropriate `waitForNextFrame` so the registry can resolve the newly mounted control. Inspect `result.status` before reporting success. Controls can require confirmation. Pass an `allow` callback that asks the user, and keep credentials and sensitive values out of agent snapshots. Existing Jaspr native controls can opt in with `SdkDomObservation` and `data-agent-native`.

## Ask a person first

Mark what a person must approve. A marked step runs only when `allow` returns true, and without an `allow` callback it returns `AgentStatus.confirmationRequired`. Steps on anything you don't mark run without asking, unless your `allow` refuses them.

- `confirm` on `SdkButton` and `SdkPrimitive` covers every step on that control. On a checkbox or toggle group it covers the members too, when the group and its members use the same registry.
- `confirm` on `SelectOption`, `MenuEntry`, `CommandItem`, `TreeItem`, `TriggerOption` and `ToastAction` covers the steps that pick that item or take it out. On a submenu or a group of a menu it covers the entries inside too.
- In Jaspr, `data-agent-confirm` covers the components inside the element it's on, also through a portal. In the attributes a component takes, like `SdkInput.attributes` or `SdkMenu.triggerAttributes`, it covers that component. In the attributes of one accordion section or toolbar button it covers only that item. Its value is the question to show.
- On a part of a headless `SdkPrimitive`, `data-agent-confirm` covers only an item, as listed below. To cover the whole primitive, set `confirm` on `SdkPrimitive` or put the mark around it.

`destructive` on a `MenuEntry` only changes how the entry looks. Add `confirm` to an entry that a person must approve.

On a single item, `data-agent-confirm` counts in `SdkListbox`, `SdkTree`, `SdkRadioGroup`, `SdkTabs`, `SdkAccordion`, `SdkNavigationMenu`, `SdkToolbar`, their headless listbox, tree, radio group, tabs and accordion, and a native `select`. The options of a select, combobox, menu, command palette or trigger menu aren't on the page while it's closed, so a mark only in their markup isn't read. Use `confirm` in the data there. A toggle in an `SdkToggleGroup` has no mark of its own: mark the group.

`allow` gets the control with all marks the step meets in `control.confirm`, and the step as it will run, with an item's value instead of its label and the whole text of a button. When the control or its items change while a person decides, the step stops, and a new mark is asked about too. A label that several items share is refused: name the item by its value.

Another `act` waits until a person has answered. `stageChanges`, `revert` and the `undoSourceAsync` and `seekAsync` of a history with `allow` wait too, unless your `allow` callback calls them, like to preview the change a person decides on: those run at once. When a step's button starts such an undo, the next step waits for it too. A question of an undo or seek that nobody answers within the registry's `confirmationTimeout` counts as a no and ends it. An event handler of the dialog you show runs outside the callback, so stage there only after the answer. It can still revert what the callback staged.

A `set` to the value a component already holds passes, and the step's `result` says so: `Volume (c2) is already 50, so nothing changed.` Any other action whose `AgentMethod` answers `false` and changes nothing fails, like an `increment` with nowhere to go or your own primitive's action: `increment on Seats (c4) changed nothing: it is still 10.` A primitive that shows a set's value in another form than its state, like an image cropper's zoom, gives a reader for it in `PrimitiveDefinition.agentReads`.

The development version on `main` adds section-qualified targets for Jaspr native controls, SDK buttons, radio, checkbox and toggle groups, and navigation and popup controls such as accordions, tabs, menus, trees, dialogs, popovers, and choice popups. When several controls share a label, use the snapshot's `qualifiedLabel`, such as `Account > Payments > Delete`, in an `AgentStep`. The `sections` list contains the enclosing names in page order from outermost to innermost. Use the snapshot's `ref` if two controls share the entire path. For a checkbox, pass `true`, `false`, or `"indeterminate"` to `setChecked`. Its snapshot and history use the same values. Individual checkboxes and switches use their explicit ID or, when omitted, their live accessible name. An app-defined reveal path can name both its opener and its destination by their full section paths.

On Jaspr, connect the registry in the hydrated app and scope it to the current session. On Flutter, use the same calls through the widget scope. The app supplies the model connection and any browser or remote transport.

## Tool layer, WebMCP, and MCP

`ui_sdk_core` ships the three upstream JSON-Schema tool definitions (`agentTools`: `act`, `query`, `snapshot`) and `AgentToolDispatcher` for JSON-in / JSON-out execution across every transport:

```dart
final dispatcher = AgentToolDispatcher(
  registry,
  allow: (control, step) => askUserToApprove(control, step),
);

// Hand `dispatcher.tools.map((t) => t.toJson()).toList()` to your LLM SDK,
// then forward each tool call:
final result = await dispatcher.call(toolName, toolArgs);
```

### Jaspr (WebMCP)

Call `registerTools` from `package:ui_sdk_jaspr/ui_sdk_jaspr.dart` to expose `act`, `query`, and `snapshot` to the browser's WebMCP (`document.modelContext` / `navigator.modelContext`) when available:

```dart
final unregister = registerTools(
  registry,
  allow: (control, step) => confirmStep(control, step),
);
```

### Flutter (in-app LLM tools & external MCP)

- **In-app assistant (production)**: pass `AgentToolDispatcher(registry, allow: ...)` directly to your Flutter LLM client's function-calling loop and use `SdkConfirmHost` for user approval.
- **External MCP client (dev / QA / desktop)**: register the Dart VM Service extensions once when your app mounts:

```dart
final unregister = registerFlutterAgentTools(registry);
```

Then point any MCP client (OpenCode, Claude Code, Cursor, etc.) at the bundled stdio MCP bridge using the Flutter app's VM Service URI:

```sh
UI_SDK_VM_SERVICE_URI=http://127.0.0.1:54321/token=/ dart run ui_sdk_core:ui_sdk_mcp
```

The URI holds a token that gives access to the running app. Set it in the environment, for example in the `env` block of your MCP client's configuration. `--uri <vm-service-uri>` works too, but other users of the machine may see a command's arguments.

[Install with a coding agent](install-with-an-agent.md)
