# Behavioral parity with upstream core tests

Every case in upstream `packages/core/test` (at the revision pinned in
`UPSTREAM.md`) is classified in one of the group reports below:

- **PORTED**: re-expressed as a Dart test in `packages/ui_sdk_core/test/upstream/`, named after the upstream file. Cases that record a known difference are ported but skipped, with the reason.
- **COVERED**: an existing Dart core, Jaspr browser or Flutter test checks the same behavior (cited).
- **N/A**: depends on something with no Dart counterpart (JS server rendering, Web Component parsing, console debug logging).
- **GAP**: core behavior differs or is missing.
- **GAP-RENDERER**: DOM or widget behavior that is missing or has no renderer test.

| Group | Ported | Covered | N/A | Gap | Renderer gap |
| --- | --- | --- | --- | --- | --- |
| [Popups](popups.md) (rows) | 124 | 48 | 33 | 0 | 84 |
| [Menus and navigation](menus.md) | 132 | 17 | 32 | 0 | 36 |
| [Choice lists](choice.md) | 270 | 38 | 35 | 0 | 43 |
| [Forms and inputs](forms.md) | 493 | 94 | 19 | 0 | 53 |
| [Structure, media and gestures](structure.md) | 406 | 83 | 38 | 0 | 65 |
| [Agent observation and infrastructure](infra.md) | 333 | 195 | 212 | 0 | 96 |
| **Total** | **1758** | **475** | **369** | **0** | **377** |

The GAP and GAP-RENDERER rows are the remaining parity work. Fixed since the audit: the spring easing, the grid focus export, agent items on the typed select and combobox, form reset on disabled and controlled select, combobox and listbox, the hover bridge hull, select trigger labels, select and combobox open results and signals, encoded menu group ids, group labels named only while bound, item-icon slots and value icons, the change event on `ValueChange`, color picker page and edge keys, gamut fitting on commit and gamut-aware swatches, popup presets with `popupPrimitive`, disabled triggers mid-delay for submenus and navigation menus, trigger menu rows and empty parts that unbind, typed agent step values, input history (core, Jaspr and Flutter), list data with separators and a navigator that can skip or rest on disabled items, listbox ranges from a disabled anchor, select values outside the items (`valueToLabel`), value labels joined in a given language, crop ratio changes fitted about the middle, a shared pointer-kind store, toast swipe axis lock, resistance and focus after close, a Jaspr `keepFocus`, tree key events carried into a loading branch, submenus that refuse to close, ISO date helpers, a scroll picker, separators that move date segments on, toggle groups in disabled toolbars, a `checkPattern` APG checker, a reusable `createListbox`, iOS gesture golden replay, building blocks (grid focus, cell ranges, undo stack, inline edit, stick-to-bottom, layers), form-state restore, a Jaspr mount/checkDirection kit, off-page agent memory, press through popups and per-option marks, a carousel that waits for measuring, app-placed toast regions, `pressKeepsFocus`, write verbs that say whether they changed anything, persisted preferences (local, session and cookie storage, `Preference`, `ColorSchemePreference`, with a Jaspr `webStorageHost`), calendar date matchers, page keys, tab stops and range rules, agent calls run one at a time, steps refused behind an open modal (core), agent looks behind closed tabs, sections, collapsibles and pages (core), and the trigger menu's dismissed range.
