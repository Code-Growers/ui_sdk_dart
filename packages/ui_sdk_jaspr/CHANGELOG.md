## 0.1.0-dev.30

- A dialog, drawer, popover, menu, select or date picker that a plain button opens from code gives focus back to that button in Safari when it closes.
- A headless textarea with `autoResize` grows with its text in browsers that support `field-sizing`, like Chrome. Before, it grew only in the others.
- The indicator of tabs, segmented controls and navigation menus follows its item when an item's padding changes.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.29.

## 0.1.0-dev.29

- When a headless stepper has `item` or `trigger` parts but leaves some steps out, an agent asks before it enters or leaves one of those, since its mark can't be read. To let an agent go on without asking, render a part for each step. It can be hidden.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.28.

## 0.1.0-dev.28

- When a step's panel in a stepper leaves while a field in it has focus, focus moves to the current step instead of falling to the page.
- An agent asks before it enters or leaves a step with `StepperItem.confirm`, or a headless one with `data-agent-confirm`.
- An agent can't select an inert tab in headless tabs, and doesn't follow the link of a tab that is hidden.
- An agent can't change a component with `display: contents` whose controls are all inert when only its value shows beside them, like a slider's.
- Enter on a link has the keyboard as its source in Firefox too. Before, it took the source of the last pointer.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.27. An agent's `press` that names only text from a button's row is now refused.

## 0.1.0-dev.27

- Shortcuts can be sequences, like `g then i`: press G, then I within a second. This works in `SdkShortcutHost`, menus, commands and trigger shortcuts, but not for toast regions. A shortcut on the keys a sequence starts with, like `g`, runs once the sequence can't follow anymore.
- A dragged item in `SdkReorderList` moves past another once its edge passes that item's middle, wherever you grabbed it. It no longer jumps back while the others still glide to their places.
- An agent that selects a tab rendered as a link also follows the link.
- A `tabindex` in the `attributes` of an `SdkButton` or `SdkToggle` with another `tag` is kept. In a toggle group or toolbar, the group still sets it.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.25.

## 0.1.0-dev.26

- **Breaking:** typing in a combobox or autocomplete highlights a match by default, so Enter chooses it instead of keeping the typed text. Set `autoHighlight: false` to keep the old behavior, like in a search field. A combobox with `allowCustomValue` highlights nothing unless you turn it on.
- **Breaking:** `parseNumber` and number inputs take a group separator only where the locale writes one. In English, `12,5` now gives null instead of 125, and a number input with such text goes back to its last value.
- A focused number input shows its value without group separators, and the caret stays at the same digit.
- An authored field without a control part no longer gives its name to an input inside a menu, popover or dialog in it.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.24.

## 0.1.0-dev.25

- `SdkVirtualList` places rows side by side when its `Virtualizer` has `lanes`. A list that scrolls sideways needs a height for it.
- A press on the trigger of an open tooltip or hover card closes a popover open beneath it, as it does when nothing is showing.
- A held step button of a number input stops when its pointer lifts or the browser cancels it, also inside a parent that stops `pointerup` or `pointercancel`. So does a press on `bindHold`.
- In development, a typed checkbox or switch warns when its root renders as an `<input>`, which can't show its checked state.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.23.

## 0.1.0-dev.24

- While a modal is open inside a dialog, only the text of that dialog's title stays live to name it. Links, buttons and other controls in the title can't be used until the modal closes, by a person or by an agent.

## 0.1.0-dev.23

- When several toast regions share a shortcut, like the default F6, it moves focus to the region with the newest toast. In a region that has focus, it still goes back out.
- A drag ends when its pointer lifts or the browser cancels it, also inside a parent that stops `pointerup` or `pointercancel`.
- A sheet stays still when a tap focuses what it lands on.
- A dialog keeps its accessible name while a modal inside it is open.
- `connectStickToBottom` keeps following through a scroll up that no reader made, like when content shrinks and grows back within one frame. Call `release()` before you scroll the log up from code.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.22.

## 0.1.0-dev.22

- Add `SdkObservationRecord`, which says which record the controls inside it show. Put it around controls that leave the page and come back, or keep their controllers, so that an undo still finds them. For native controls, put the id in `data-agent-record` on an element around them.
- A step on a closed headless list asks about the marks that are known before the list opens to read the others.
- A context menu whose `open` the app controls opens at the pointer, also when an agent reads the page in between.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.21.

## 0.1.0-dev.21

- Native controls in a disabled `<fieldset>` are out of an agent's reach, as they are out of a person's: in every headless primitive and every finished component. Links there keep working for both.
- The area of a color picker and the handles of an image cropper stop in a disabled `<fieldset>` too, for a person as well.
- `disabled` on `SdkMenuPart` and `SdkMenuTriggerPart` counts for agents too. `SdkMenu.disabled` also disables an `externalTrigger`, with `aria-disabled` on its element, and the `triggerShortcut`.
- A trigger menu waits while the `SdkTokenInput` on its controller is disabled or read-only.
- A toggle group in a disabled toolbar or toolbar group takes no steps.
- A step on an `SdkInput`, `SdkPasswordInput`, headless text input or native text field stops while a modal covers it.
- Add `onError` to `registerTools`, which gets what the app throws during an agent's call, also in release builds.
- A headless select, combobox, autocomplete, menu or tree can open for a moment during an agent's step, to read the marks of items that aren't on the page. Its `onOpenChange`, `onExpand` and similar handlers run for that.
- Snapshots of long pages with many rows are fast again.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.20.

## 0.1.0-dev.20

- `data-agent-secret` and `data-agent-hidden` around the place an `SdkPortal` is declared in count for its content, also for the titles of dialogs and popovers.
- Both marks count for a headless primitive without an element of its own, and on the part that stands for the whole primitive.
- Both marks count on a single tab, segment or radio of a headless group. A listbox leaves out the options its page hides from agents.
- A password stays secret while the page shows it, in `SdkInput`, the headless inputs and native fields. `autocomplete` hints for passwords, one-time codes and payment cards keep a field or a select secret.
- The menus of a private `menubarPrimitive` and the toggles of a private group in a toolbar are private too.
- The text of a row leaves out headless controls that are secret or off limits in their options, and a select that its `autocomplete` hint keeps secret.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.19.

## 0.1.0-dev.19

- `data-agent-confirm` in the markup of a single option counts while its select, combobox, menu, command palette or trigger menu is closed, for every step that picks it or takes it out. A headless command palette and navigation menu don't read the mark of a single item. The person's focus and scroll position stay. When a mark can't be read, a person is asked.
- `data-agent-confirm` on a tree row counts while the row is collapsed or outside the rendered window, in `SdkTree` and the headless tree.
- `data-agent-confirm` on one toggle of an `SdkToggleGroup` counts for the steps that press or release it. `ToggleItem.confirm` does the same in the data.
- An approved step on a marked text input stops when a modal covered the input while the person decided.
- Agents can't see, open or answer the dialog of `SdkConfirmHost`, and without a question it renders nothing. A double click doesn't approve the next question.
- Ending a `registerTools` registration cancels its waiting and running calls.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.18.

## 0.1.0-dev.18

- `data-agent-confirm` counts around every component, on its outermost element and in the attributes it takes, like `SdkMenu.triggerAttributes`, for every step on it. It's read for each step, so a mark can come and go. Steps on anything unmarked run without asking, as before.
- `data-agent-confirm` on a single listbox option, tree row, radio, tab, accordion section, navigation menu item or toolbar button counts for the steps that pick it.
- `SdkDomObservation` reads the marks of single `<option>`s, leaves hidden and secret ones out, and asks for the mark of the radio that a new choice takes out.
- Agents only see and press the toolbar buttons a person can see.
- Content of an `SdkPortal` keeps the `data-agent-confirm` around the place the portal is declared in.
- `confirm` in the data of select, combobox, listbox, menu, command, tree and trigger menu items, and on a `ToastAction`, asks a person before an agent picks or presses them.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.17.

## 0.1.0-dev.17

- Links in tabs, pagination, menu triggers, navigation menus, hover cards, popover triggers, toasts and toolbars refuse `javascript`, `data` and `vbscript` addresses. Every other address works as before.
- A double click on `SdkConfirmHost`'s confirm button answers only the question it began on.
- Reading a dropped folder stops after 10,000 entries, counting folders and skipped files.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.16.

## 0.1.0-dev.16

- Escape on the trigger of an open popover, tooltip or hover card closes it before the trigger's ancestors hear the key, so they see it as handled.
- Escape on a date picker's trigger closes a tooltip open on it first, and the calendar with the next press.

## 0.1.0-dev.15

- Holding a step button of an `SdkNumberInput` no longer clicks on iOS, where the click comes shortly after the release.

## 0.1.0-dev.14

- `SdkVirtualList` keeps the row of a jump in place as rows measure, until someone scrolls, presses a key or touches the list.
- Time inputs accept a pasted time as the locale writes it, like `7:05 PM`.
- A card dropped on an `SdkTransferBoard` list that renders only the items in view lands where the pointer is.
- Escape during an `SdkImageCropper` drag leaves a dialog around the cropper open, and a touch scrolls the page where there is nothing to drag.
- A held touch press no longer clicks on iOS, where the click comes shortly after the release.
- Agents leave a component with `display: contents` alone while all its controls are inert.

## 0.1.0-dev.13

- A field no longer throws in debug mode when a dialog inside it closes while one of the dialog's controls has focus.

## 0.1.0-dev.12

- Radio and checkbox groups keep an `aria-label` or `aria-labelledby` the page sets itself when they rebuild.
- A shorter window no longer counts as an open on-screen keyboard on a device without a touch screen.
- A menu opened over a dialog keeps focus when the dialog's owner closes it.

## 0.1.0-dev.11

- Require Jaspr `0.24.0-beta.3`, whose changed `ChildSlotRenderObject` constructor stopped `SdkPortal` from compiling.
- Submit and validate the chosen label of a controlled autocomplete, and let an off-center slider drag reach both ends.
- `checkPattern` accepts a combobox whose list is always open.
- Arrow keys, Home, End and typing skip list options and toolbar buttons that CSS or `inert` hides.
- Keep a sheet still when a mouse press focuses a control, reveal a focused scroll area without scrolling it, and let a sheet that can't be dismissed give under a swipe.
- A dialog its owner closes no longer takes focus from one opened over it, a menu keeps its highlight when the pointer leaves without moving, and a field ignores validity changes inside a popover or dialog.
- Search fields show the text their owner kept after a refused edit.

## 0.1.0-dev.10

- Add `SdkStepper`, configurable toast pauses and `--color-slider-spectrum`. Update keyboard activation, date picker form events, carousel measurements, modal scroll locking and list and tab scrolling.

## 0.1.0-dev.8

- Add `registerTools(registry, allow: ...)` to register `act`, `query`, and `snapshot` with the browser's WebMCP (`document.modelContext` / `navigator.modelContext`) API.

## 0.1.0-dev.7

- Follow Vercel UI SDK at revision `1237923` and `ui_sdk_core` `0.1.0-dev.7`.
- Support `mixed` pressed state (`aria-pressed="mixed"`, `data-mixed`) on `SdkToggle`.
- Add `initialFocus`, `initialFocusSelector`/`initialFocusTarget`, `finalFocusSelector`/`finalFocusTarget`, and `returnFocus` to `SdkSelect`.
- Set `--carousel-page-height` on `SdkCarousel` and rotate looping tracks during mouse drags.
- Keep `SdkToastRegion` hovered while a closing toast under the pointer finishes exiting and expand on focus only for keyboard/shortcut focus.
- Return focus to `SdkMenu`'s trigger after an outside press on blank space, preserve explicit `role="link"` on button parts, unhide findable panels shown before re-render, and refine `SdkLabel` control discovery for hidden fields and toggles.

## 0.1.0-dev.6

- Follow Vercel UI SDK at revision `5afb362` and the matching `ui_sdk_core` 0.1.0-dev.6.
- Target individual checkboxes and switches by section and discover controls without IDs by their accessible names.
- Qualify native controls, SDK buttons, radio, checkbox and toggle groups, and the navigation and popup controls with their labelled sections and fieldset legends.
- Close the renderer gaps found by the upstream suite, with Chrome tests for each: popup transform origins on the anchor edge, drawer variables including `--drawer-stack`, mouse presses on roving items that don't drag a sheet, Escape for a dialog opened above a menu, and drawers caught while settling.
- Bind the new typed primitives and feature parts, and export `bindPersistentLayer` for app layers that stay above modals.
- **Breaking:** pressing Enter or Space on a menu item is now a click, so Shift held with it no longer reaches `ActionInput`.

## 0.1.0-dev.5

- Preserve agent attribution when an enabled trigger opens a dialog or popover.

## 0.1.0-dev.4

- Respect live enabled triggers when agents open dialogs, drawers, popovers, and choice popups. Use the enabled detached trigger’s payload.

## 0.1.0-dev.3

- Use an enabled Menu trigger for agent activation, including native disabled fieldsets and detached anchors.
- Use the shared Tree label resolution and Select highlight behavior.

## 0.1.0-dev.2

- Resolve agent names within their DOM tree and exclude private label text across shadow boundaries.
- Respect focus in a shadow root in Trigger Menu and preserve page-owned inert state when a modal closes.

## 0.1.0-dev.1

- Initial preview of the Dart port of Vercel UI SDK.
- Expose app-defined reveal paths, typed agent actions, confirmation, and redaction through the shared observation registry.
- Render semantic HTML and hydrate interactions with Jaspr.
