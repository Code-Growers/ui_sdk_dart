## 0.1.0-dev.25

- Left and Right in `SdkMenubar` go through all its menus. Before, they stopped at the menu next to the one opened first.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.28 and 0.1.0-dev.29.

## 0.1.0-dev.24

- When a step's panel in `SdkStepper` leaves while a field in it has focus, focus moves to the current step.
- An agent asks before it enters or leaves a step with `StepperItem.confirm`.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.27.

## 0.1.0-dev.23

- Shortcuts can be sequences, like `g then i`: press G, then I within a second. This works in `SdkShortcutHost`, menus, commands and trigger shortcuts, but not for toast regions. A shortcut on the keys a sequence starts with, like `g`, runs once the sequence can't follow anymore.
- A dragged item in `SdkReorderList` moves past another once its edge passes that item's middle, wherever you grabbed it. It no longer jumps back while the others still glide to their places.
- An agent that opens a modal can no longer write to a text input behind it in the next step. The step waits until the modal shows, and is then refused.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.25.

## 0.1.0-dev.22

- **Breaking:** typing in a combobox or autocomplete highlights a match by default, so Enter chooses it instead of keeping the typed text. Set `autoHighlight: false` to keep the old behavior, like in a search field. A combobox with `allowCustomValue` highlights nothing unless you turn it on.
- **Breaking:** `parseNumber` and number inputs take a group separator only where the locale writes one. In English, `12,5` now gives null instead of 125, and a number input with such text goes back to its last value.
- A focused number input shows its value without group separators, and the caret stays at the same digit.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.24.

## 0.1.0-dev.21

- `SdkVirtualList` places rows side by side when its `Virtualizer` has `lanes`. A list that scrolls sideways needs a height for it.
- Includes the changes of `ui_sdk_core` 0.1.0-dev.23.

## 0.1.0-dev.20

- When several toast regions share a shortcut, like the default F6, it moves focus to the region with the newest toast. In a region that has focus, it still goes back out.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.22.

## 0.1.0-dev.19

- Add `SdkObservationRecord`, which says which record the controls inside it show. Put it around controls that leave the page and come back, or keep their controllers, so that an undo still finds them.
- The history names the agent as the source of its change when the app holds the value in its own state.
- A context menu whose `open` the app controls opens at the pointer, also when an agent reads the page in between.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.21.

## 0.1.0-dev.18

- Everything in a disabled `SdkFieldSet` is out of an agent's reach, as it is out of a person's: every headless primitive and every finished component, also `SdkCommand`, `SdkPagination`, `SdkCarousel` and `SdkResizable`.
- `disabled` on `SdkMenuPart`, `SdkMenuTriggerPart`, `SdkDialogTrigger` and `SdkPopoverTrigger` counts for agents too. A popup whose triggers are all disabled stays closed for them, also a headless one in `SdkPopoverPart`, `SdkDialogPart` or `SdkDrawerPart`, and the app can still open it.
- A trigger menu waits while the `SdkTokenInput` on its controller is disabled or read-only.
- A toggle group in a disabled toolbar or toolbar group takes no steps.
- A step on an `SdkInput`, `SdkPasswordInput` or headless text input stops while a modal or another route covers it.
- Add `onError` to `registerFlutterAgentTools`, which gets what the app throws during an agent's call, also in release builds.
- `observe: false` on `SdkColorPicker` and `SdkImageCropper` leaves out their sliders too. Add `observe` to `SdkSlider`.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.20.

## 0.1.0-dev.17

- The menus of a menubar, the sliders of a color picker and an image cropper, and the month and year selects of a calendar are private when the component around them is secret or off limits. With `observe: false` on a calendar or date picker, agents don't see its selects either.
- A password stays secret while it is shown, also when a field reveals it through `obscure`. Autofill hints for passwords, one-time codes and payment cards keep a field secret.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.19.

## 0.1.0-dev.16

- The new `ToggleItem.confirm` asks a person before an agent presses or releases that toggle. `confirm` also works on combobox options and command items since 0.1.0-dev.15, which its entry left out.
- Agents can't see, open or answer the dialog of `SdkConfirmHost`. Without a question it shows no button to approve.
- A double tap on a confirmation doesn't approve the next question.
- An approved step on a headless text input with `confirm` stops when a modal or another route covered the input while the person decided.
- Ending a `registerFlutterAgentTools` registration, or registering again, cancels its waiting and running calls.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.18.

## 0.1.0-dev.15

- `confirm` on select, listbox, menu, tree and trigger menu items asks a person before an agent picks them.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.17.

## 0.1.0-dev.14

- Links in navigation menus, popover triggers and pagination no longer report `javascript`, `data` and `vbscript` addresses to the semantics tree, which the web renders as anchors. Every other address works as before. `onNavigate` still gets every address.
- Keyboards no longer correct, suggest or learn the text of a shown password, a `secret` input or one with a sensitive autofill hint.
- On Android, the names and relative paths of files picked from a directory always stay inside it.
- Picking an Android directory stops measuring a file once it's larger than `maxSize`. It fails with an error after 100,000 entries, or after reading 1 GiB to measure files without a known size.
- Includes the fixes of `ui_sdk_core` 0.1.0-dev.16.

## 0.1.0-dev.13

- `SdkVirtualList` keeps the row of a jump in place as rows measure, until someone scrolls, presses a key or touches the list.
- A key or a press on an `SdkVirtualList` clears the mark of a found row, as in Jaspr.
- A card dropped on an `SdkTransferBoard` list that builds only the items in view lands where the pointer is.
- Escape during an `SdkImageCropper` drag puts the crop back wherever focus is, and a dialog around the cropper stays open.

## 0.1.0-dev.12

- A menu opened over a dialog keeps focus when the dialog's owner closes it.

## 0.1.0-dev.11

- Let an off-center `SdkSlider` drag reach both ends, and follow the combobox fixes in `ui_sdk_core` 0.1.0-dev.11.
- Lists no longer scroll when the pointer highlights a partly visible option.
- A dialog its owner closes no longer takes focus from one opened over it, and a popover leaves focus where its content or a nested popup already took it.
- Escape on a focused dismissible toast stays with the toast instead of running a page shortcut.

## 0.1.0-dev.10

- Add `SdkStepper` with keyboard navigation and retained panels. Support independent hover and window blur pauses in `SdkToastRegion` and keep the radio tab stop on the focused item.

## 0.1.0-dev.9

- Include `extension/devtools/build/index.html` in the published package archive via `.pubignore`.

## 0.1.0-dev.8

- Add `registerFlutterAgentTools(registry)` exposing `ext.ui_sdk.tools` and `ext.ui_sdk.call` over the Dart VM Service for external MCP clients and DevTools.
- Bundle a Flutter DevTools extension tab (`extension/devtools/`) showing a live semantic overview of mounted controls, state, actions, tool schemas, and an interactive `act` runner.

## 0.1.0-dev.7

- Follow Vercel UI SDK at revision `1237923` and `ui_sdk_core` `0.1.0-dev.7`.
- Support `mixed` pressed state on `SdkToggle` and `GroupedToggleControl`.
- Add `initialFocus`, `initialFocusNode`, `finalFocus`, and `returnFocus` to `SdkSelect`.
- Include the prior `c0159a7` alignment (retained dialog viewports, timed toast progress, cancellable confirmations, and keyboard focus recovery).

## 0.1.0-dev.6

- Follow Vercel UI SDK at revision `5afb362` and the matching `ui_sdk_core` 0.1.0-dev.6.
- Android Back closes the top open menu, Select, Combobox or Date Picker instead of popping the route below it.
- Bind the new typed primitives and feature parts, and export `PersistentOverlay` for app layers that stay above modals.
- Drawers let a mouse press reach tap items in their body and let a tap that catches a settling drawer leave it going where it was heading.
- Document every public widget.
- **Breaking:** file inputs hand out `SdkNativeFile` instead of `cross_file`'s `XFile`, and the package no longer depends on `cross_file`. `NativeFileInputController` is now `FileInputController<SdkNativeFile>`; build test files with `SdkNativeFile.fromData`.

## 0.1.0-dev.4

- Use the shared Core fixes for locked resize handles, Tree expansion results, and Apple shortcut formatting.

## 0.1.0-dev.3

- Guard agent Menu activation and preserve an enabled detached trigger’s anchor and payload.
- Use the shared Tree label resolution and Select highlight behavior.

## 0.1.0-dev.2

- Use the shared agent toggle veto, read-only editor adapter, and token caret fixes.

## 0.1.0-dev.1

- Initial preview of the Dart port of Vercel UI SDK.
- Expose app-defined reveal paths, typed agent actions, confirmation, and redaction through the shared observation registry.
- Render native Flutter widgets around the shared Dart controllers.
