## 0.1.0-dev.29

- `MenubarController.move` goes on from the open menu, also when another trigger has focus.
- Follow Vercel UI SDK at revision `3496a33`.

## 0.1.0-dev.28

- An agent also asks about a stepper's first step with `confirm` when the stepper has no value yet, and when an undo goes back to that step.
- An agent's `next` or `previous` stops when the stepper moves to another step while a person decides about it. Before, it could go on from there.

## 0.1.0-dev.27

- An agent's `press` with no arguments no longer presses a component named only by text from its row, like a link beside a row's one button. The step fails and gives the component's ref.
- An agent can press a button by its row and its text, like `AgentStep('Jane Doe', 'press', ['Remove'])`. On a plain button this was refused before.
- Add `confirm` to `StepperItem`, for a step that an agent enters or leaves only once a person approves it. For a renderer of your own, `StepperApi.bindItemConfirms` reads such marks from the page.
- Add `StepperController.toward`, the step that `next` or `previous` would go to.
- Add `TabsApi.bindItemInert`, with which a renderer says which tabs take no input. An agent can't select those.
- Follow Vercel UI SDK at revision `15e4f4b`.

## 0.1.0-dev.26

- Typing in a combobox that highlights the first match filters its options once per letter instead of up to three times. Long lists respond faster.

## 0.1.0-dev.25

- Shortcuts can be sequences, like `g then i`: press G, then I within a second. A shortcut on the keys a sequence starts with, like `g`, runs once the sequence can't follow anymore. `formatShortcut` shows a sequence as `G I`, and `ariaKeyshortcuts` leaves it out, so omit the attribute when it is empty.
- Add `ShortcutDispatcher` and `ShortcutCandidate`, for renderers whose shortcut registries share their key presses, and `SdkShortcutRegistry.interrupt` for a press that went elsewhere.
- Add `ReorderDragPosition`, which finds where a drag puts its item from the item's edges instead of the pointer.
- An agent's step can wait for a modal that is still opening. Set the new `surroundingOpening` of `ObservationPlacement` in a renderer of your own.
- An agent that selects a tab can follow its link. Pass `follow` to `TabsController.bindObservation`, or call `TabsApi.bindFollowHandler`.
- Follow Vercel UI SDK at revision `80d26d9`.

## 0.1.0-dev.24

- **Breaking:** typing in a combobox or autocomplete highlights a match by default, so Enter chooses it instead of keeping the typed text. An option whose label is the text wins over an earlier partial match. Set `autoHighlight: false` to keep the old behavior, like in a search field, or `ComboboxAutoHighlight.none` in `SdkComboboxOptions.declarative`. A combobox with `allowCustomValue` highlights nothing unless you turn it on.
- Text that is set from code or emptied highlights nothing, also with `autoHighlight: true`. Only `ComboboxAutoHighlight.always` still highlights a match then.
- An autocomplete whose app passes the same `value` again keeps the option that the arrow keys highlighted.
- **Breaking:** `parseNumber` and number inputs take a group separator only where the locale writes one. In English, `1,234` is still 1234, but `12,5` now gives null instead of 125, and a number input with such text goes back to its last value.
- A focused number input shows its value without group separators. Add `setFocused` to `NumberInputController` and `NumberInputApi`, which the Jaspr and Flutter packages call for you. Call it from a renderer of your own. `displayUngrouped` gives that text.
- Follow Vercel UI SDK at revision `cd76faa`.

## 0.1.0-dev.23

- Follow Vercel UI SDK at revision `02514dc`.
- `Virtualizer` takes `lanes`, for masonry grids: each row goes in the lane that ends first and stays in it as rows measure. `laneOf` returns the lane of a row, and setting `lanes` later lays every row out again.

## 0.1.0-dev.22

- Follow Vercel UI SDK at revision `4f2cdaf`.
- Decimal steps keep moving on a grid that starts off zero, like from 36 in steps of 0.1. `NumberRange.maxOnGrid` reaches a decimal maximum and never goes past it.
- `Virtualizer` keeps the scroller still when a measured row across the top edge changes size.
- The `empty` slots of `selectPrimitive`, `comboboxPrimitive`, `autocompletePrimitive`, `commandPrimitive` and `triggerMenuPrimitive` are empty only once the status is idle, not while items load or after a load fails.
- `TriggerMenuController.openTrigger` right after a word types a space before the trigger, so the menu opens. Where the trigger can't match, it types nothing.
- `ToastEntry.order` counts across toasters. Add `ToastShortcutRegion`, which picks the toast region that a shared shortcut goes to, for renderers.
- `StickToBottom.scrolled` takes `fromReader`. Pass false for a scroll that no input of the reader made, and a log that follows goes back to its end.

## 0.1.0-dev.21

- An agent closes a dialog or popover only while a person can close it too. It stays open while its action runs, while it can't be dismissed and no trigger in reach closes it, and while one like that is open inside it. An agent can still press a button in it. `close()` and the other calls of the app work as before.
- A cancelled agent call is checked again after each wait and before the step runs. A step that already ran counts as done.
- An undo and the `revert` of a stage change only the control the change was made on, not another one that took over its name. They know it by its controller, also with another label or `confirm`, or by its name in the same record.
- **For apps:** a control that leaves the page and comes back takes an undo only when the app keeps its controller, or puts it in the new `SdkObservationRecord` of the renderers. Without either, the undo leaves it as it is and reports the change as failed.
- `stageChanges` sets values only. A change that names a button is left out. A number that the control moved to its nearest step is in `applied` with the value it holds, and `revert` restores it.
- A change that an agent asked for has the agent as its source in the history, also when the app hands the value over later in the same step.
- When an agent picks an entry of a closed menu, the entry is checked again once the menu is open. If it is gone, disabled, renamed or needs another approval, the menu closes and the step is refused. The menu doesn't open for an entry it doesn't have or whose action still runs.
- An agent can set a calendar or date picker range of up to 3660 days, unless `maxDays` says otherwise. Ranges that a person picks or the app sets have no such limit.
- Add `surroundingRecord`, `readingShowsItems` and `rendered` to `ObservationPlacement`, `limits`, `takes`, `resolveHolder` and `resolveRecord` to `attach`, `limits` and `takes` to `ValueObservationBinding.bind`, `agentLimits` and `agentTakes` to `PrimitiveDefinition`, `closeLimit` and `closesOnLeave` to `DialogController`, `agentLimit` to `CalendarController`, `triggerInReach` to `DialogController.bindObservation` and `onAgentOpen` to `SdkMenuController.bindObservation`, for renderers and custom components.

## 0.1.0-dev.20

- An agent's step on a control that a person can't use now is refused, and the message says why: a disabled field set, toolbar, toolbar group or trigger around it, a disabled or read-only editor of a trigger menu, or a modal over a text input. The app's own code changes these controls as before, apart from the trigger menu below.
- A closed menu, dialog or popover goes by its triggers. When all of them are disabled, an agent doesn't open it or pick from it. Each trigger part on the page counts on its own.
- Two of these stop a person too: a headless tree in a disabled field set takes no press, and a trigger menu inserts nothing while its editor is locked, also through `accept` and `choose` of its controller.
- An agent dismisses only toasts that are shown and can be dismissed.
- An agent's undo needs what its own step needs. It leaves a control that is disabled, read-only or behind a modal as it is, and doesn't bring back a disabled item. An undo by the app or a person isn't held to this, and works again in groups with an item that is off limits or secret.
- When the app throws during an agent's tool call, the agent only hears that it failed. Debug builds print the error with its stack, and the new `onError` of `AgentToolDispatcher` and `AgentToolRegistration` gets both in release builds too.
- `none` as the lightness of an `oklch` or `oklab` color counts as 0, as in CSS, and no longer throws.
- The docs of `safeHref` say that Flutter's `onNavigate` still gets the addresses it refuses.
- Add `surroundingDisabled` to `ObservationPlacement`, `ObservationRegistry.pass`, `unavailable` and `locked` to `attach`, `unavailable` to `ValueObservationBinding.bind`, `agentUnavailable` and `agentRefusal` to `PrimitiveDefinition`, `enabled` to `DialogController.registerTrigger`, `bindFormDisabled` to `ToolbarController`, `bindLocked` to `TokenInputController` and `bindEditorLocked` to `TriggerMenuController`, for renderers and custom components.

## 0.1.0-dev.19

- What is secret or off limits for agents stays so in more places: the results and refusals of steps, the lists of closed and off-page places, and the parts and members of a private control. Controls that nobody marked work as before.
- The checkboxes and toggles of a secret or off-limits group are private too, also in a toolbar. A secret in the group's own controller counts as well.
- A step that checks a whole checkbox group leaves alone the checkboxes that an agent may not see or that the page disables. One that names such a checkbox is refused.
- A secret control lists none of its buttons, items or closed places, and a refused step on it doesn't name them.
- The first change after a secret or off-limits mark goes doesn't tell agents the value before it. A private control that leaves the page isn't remembered with its value.
- Passwords are secret in every field that holds a `PasswordController`, also while they are shown.
- Headless tabs, segmented controls and radio groups leave out the items an agent may not see.
- Add `ToolbarGroup.secret`, `offLimitsParent` to `PrimitiveDefinition`, `resolveRenderedOffLimits` to `PrimitiveInstance`, `surroundingOffLimits` and `isPlaced` to `ObservationPlacement`, `resolveOffLimits` to `attach`, `bindItemPrivacy` to the tabs and radio group, `renderedDisabled` to the checkbox group and `notePassword` to `InputController`, for renderers and custom components.

## 0.1.0-dev.18

- A step reads the marks of the items it picks or takes out before it runs, also before `clear` and a menu's `press`. When a mark can't be read, a person is asked. Steps on anything unmarked run without asking, as before.
- Add `confirm` to `ToggleItem`, for one toggle that a person must approve. A step on a toggle group also asks for the marks of toggles that the page hides.
- `close` on a navigation menu asks for the mark of the open panel.
- An approved step on a marked text input stops when a modal covered the input while the person decided.
- A confirmation takes no second approval within half a second of the last one, so a double press doesn't approve the next question. Saying no works at once.
- Add `AgentToolRegistration`, which connects a transport to the agent tools. Its `end` cancels the calls that still wait or run. A step that ends its own registration is the last one of its call.
- Add `readItemMarks` to `ObservationPlacement`, `itemConfirm` to `ToggleGroupController.bindObservation`, `agentOption` to the combobox, `agentCommands` to the command, `agentPressed` to the menu and `ancestorsOf` to the tree, for renderers.

## 0.1.0-dev.17

- An agent's step asks for every mark it meets: the control's own, its group's, the ones on each item it picks or takes out, and those of the items that change with them. A chosen combobox or select option keeps its mark after its list was replaced. Steps on anything unmarked run without asking, as before.
- Add `confirm` to `SelectOption`, `MenuEntry`, `CommandItem`, `TreeItem`, `TriggerOption`, `ToastAction` and `ListboxItemProps`, for items a person must approve. `destructive` only changes how a menu entry looks, so add `confirm` where a person should decide.
- Checkbox and toggle groups and their members in one registry share their marks, also those of a checkbox that the page hides. The headless listbox, tree and menu read the marks of their items. `confirm` on a submenu or a group of a menu covers the entries inside.
- What runs after an approval is what the person approved. `allow` gets the value of an item and the whole text of a button. The step stops when its control, item or button changed or left while the person decided, and it asks again when a new mark appeared.
- A label that several items share is refused, and the message lists their values.
- `stageChanges`, its `revert` and the undo and seek of an `SdkHistory` with `allow` take their turn with an agent's steps, so no step, also a later one in the same call, runs while one of them waits for a person. Called from an `allow` callback, like to preview what a person decides on, they run at once. An undo or seek that nobody answers within `confirmationTimeout` ends without restoring more.
- Add `surroundingConfirm` to `ObservationPlacement`, `AgentButton.key`, and `stepConfirms` and `stepItems` to `attach` and `ValueObservationBinding.bind`, for renderers and custom components.

## 0.1.0-dev.16

- `cropPng` and `exportImage` leave out the photo's location, camera and other metadata, and keep its color profile when it fits the export. An image of another size than the crop's is refused before it's decoded.
- Add `safeHref`, the check the renderers use for links. It refuses `javascript`, `data` and `vbscript` addresses, and every other one passes.
- `monthGrid` always returns, up to the last month an ISO date can hold.
- `SdkColor.parse` only returns colors that every conversion can hold.
- Reading colors, pasted dates and pasted tokens stays fast for text of any length.
- `pasteClipboard` uses the tokens marked in the HTML only when they read the same as the plain text.
- `cellsToText` and `CellRangeController.text` take `escapeFormulas`, for cells with text from other people that go to a spreadsheet.
- A waterfall draws any finite span times, and traces nested to any depth.
- `stackSpans` stays fast when many spans overlap.
- `treeFromPaths` builds at most 256 levels. A deeper path keeps the rest of its segments in the last level's label.
- `ui_sdk_mcp` recommends the `UI_SDK_VM_SERVICE_URI` environment variable for the VM Service URI, which keeps its token out of the command's arguments.

## 0.1.0-dev.15

- Follow Vercel UI SDK at revision `b17cfa8`.
- Select, Combobox, Autocomplete and Command load more again when a search comes back to text that already loaded a page, like typing another word and then the first one again.

## 0.1.0-dev.14

- Search and filter long lists faster, most of all when labels are plain ASCII text. Matches stay the same.

## 0.1.0-dev.13

- Follow Vercel UI SDK at revision `d85944b`.
- `Virtualizer.scrollToIndex` and `reveal` keep their row in place as the rows around it measure, so a jump to the end reaches the last row when rows are bigger than their estimate. `replaceKeys` keeps it in place too when rows are replaced or reordered. A scroll, `clearFound` or removing the row lets it go.
- Pasting a time into a `TimeInputController` accepts it as the locale writes it, like `7:05 PM` or `下午7:05`.
- An agent can't choose a trigger menu suggestion missing from the rendered items a page reports through `renderedItemMarks`, since its confirmation mark can't be read.

## 0.1.0-dev.12

- Grouped checkboxes and their parent checkbox build on the change just asked of a controlled group, so presses in one tick no longer undo each other. `CheckController` takes a `latest` reader for this.

## 0.1.0-dev.11

- Follow Vercel UI SDK at revision `cb749d2` (`@ui-sdk/core@0.1.0-beta.26`).
- Submit the chosen label from a controlled autocomplete through `submittedText`, restore the full async list after a combobox choice, and let an off-center slider drag reach both ends with `SliderDrag.updateFraction`.
- `AsyncOptions.setQuery` accepts a `SuggestionReason`.
- Commands that run before a controlled owner renders build on the value just asked for, so two steps in one tick no longer undo each other. Getters still return the rendered value.
- Read more locale dates: weekday names with hyphens, month names marked beside a year, Chinese, Japanese and Korean dates without spaces, Buddhist two-digit years and either numeric field order.
- **Changed:** calendar cells show only the day number, without the unit or period some locales add, like `16` for `16日`.
- Listbox, Select, Combobox, Command and Toolbar keys skip options a renderer reports as hidden through `hidesOption` or `bindHidden`.
- Agents reach a tooltip that shares its trigger with a button, and a wrong guess reads at most two pages of a paginated list.
- Keep `SpansController.update` within the minimum and maximum size, and keep a submenu open when the pointer leaves its row without moving.

## 0.1.0-dev.10

- Add `StepperController`, `stepperPrimitive`, explicit `withSource` attribution, the hue spectrum and configurable toast pauses. Correct highlight indices, selected labels, trigger spacing, carousel snap margins and scroll following.

## 0.1.0-dev.8

- Add `agentTools` (`act`, `query`, `snapshot` JSON Schema definitions with annotations) and `AgentToolDispatcher` for transport-agnostic JSON-in / JSON-out agent tool execution.
- Add `ui_sdk_core:ui_sdk_mcp`, a zero-dependency stdio MCP server bridging external MCP clients to a running Flutter/Dart app's VM Service.

## 0.1.0-dev.7

- Follow Vercel UI SDK at revision `1237923` (through `@ui-sdk/core@0.1.0-beta.25` and subsequent commits on `main`).
- Add `previewOnHover` to `RatingController` and `SdkRatingOptions`.
- Support `mixed` pressed state on `ToggleOptions`, `ToggleApi`, `ToggleController`, `ToggleRoot`, and `toggle` schema parsing.
- Add `maxVisible` to `TriggerDefinition` to cap filtered items.
- Reset non-collapsible Resizable handles to their starting layout position on double-click (`ResizeReason.handleReset`).
- Restore `SdkHistory.undoSource` and `undoSourceAsync` keys newest-first, exclude agent look-behind peeks from history, check outgoing toggle confirmation in single-select toggle groups, and report `[start, end]` guidance for range date pickers.
- Lower `PopupHoverBridge` default `restTimeout` to `100ms`, and include the prior `c0159a7` alignment (retained dialog viewports, timed toast progress, cancellable confirmations, controlled reorder previews, and Menu arrow slot).

## 0.1.0-dev.6

- Follow Vercel UI SDK at revision `5afb362`. Every upstream core test case is classified: 2,420 are ported to Dart tests, 521 are covered by existing tests and 292 have no Dart counterpart.
- Typed primitives with authored slots for toolbars, toggles and toggle groups, checkboxes, switches and checkbox groups, radio groups, segmented controls, tabs, sliders, ratings, number inputs, pagination, calendars, overlays, inputs, collections, pickers, color pickers, file inputs, image croppers and token inputs.
- Typed feature parts for optional pieces: select-all, create and chips for Select and Combobox, and checkbox, radio, indicator and context-trigger parts for Menu.
- Agents: section-qualified targets and qualified labels, refusals that say why, a set to the current value passes, steps resolve inside an open modal before the page behind it, and Checkbox Group lists its checkboxes.
- Port input history, list data with separators, popup presets, ISO date helpers, persisted preferences, calendar date matchers, `cropImage` and the other upstream exports.
- **Breaking:** `SelectParts`, `ComboboxParts`, `MenuParts` and `TriggerMenuItemState` have new fields, so code that builds or destructures these records must be updated.
- **Breaking:** inserting a single token into a token input now adds a space after it, as upstream does.

## 0.1.0-dev.4

- Keep agent resize operations from moving disabled handles.
- Refuse single Tree expand or collapse actions when the branch already has the requested state.
- Display Apple keyboard shortcut modifiers in platform order.
- Allow popup adapters to resolve live agent openers and keep Date Picker editing separate from opening its popup.

## 0.1.0-dev.3

- Require a live trigger for renderer-backed agent Menu actions.
- Resolve Tree actions by exact ID or unique visible label.
- Keep automatic Select highlighting in sync with async results while preserving manual navigation.

## 0.1.0-dev.2

- Let affected toggles veto agent-driven selection changes before the group commits.
- Preserve disabled toggle selections, refuse read-only adapter edits, and retain the caret when an owner reapplies a canceled token edit.

## 0.1.0-dev.1

- Initial preview of the Dart port of Vercel UI SDK.
- Expose app-defined reveal paths, typed agent actions, confirmation, and redaction through the shared observation registry.
- Provide renderer-independent controllers and primitive definitions.
