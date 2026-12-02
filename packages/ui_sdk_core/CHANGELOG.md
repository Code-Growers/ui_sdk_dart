## Unreleased

- Expose named section paths in agent snapshots and let agents target controls by qualified label.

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
