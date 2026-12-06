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
