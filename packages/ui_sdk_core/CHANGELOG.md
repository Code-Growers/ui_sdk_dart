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
