# Behavioral parity with upstream core tests

These group reports record the earlier case-by-case audit of upstream `packages/core/test`. See the [December 17](../upstream-review.md#upstream-review-through-de7f3e9), [December 18](../upstream-review.md#upstream-review-through-c6507be), [December 23](../upstream-review.md#upstream-review-through-cb749d2), [second December 23](../upstream-review.md#upstream-review-through-d85944b), [December 24](../upstream-review.md#upstream-review-through-b17cfa8), [December 26](../upstream-review.md#upstream-review-through-4f2cdaf), [December 27](../upstream-review.md#upstream-review-through-02514dc) and [December 28](../upstream-review.md#upstream-review-through-cd76faa) reviews for subsequent changes. The totals below exclude those additions.

- **PORTED**: re-expressed as a Dart test in `packages/ui_sdk_core/test/upstream/`, named after the upstream file. Cases that record a known difference are ported but skipped, with the reason.
- **COVERED**: an existing Dart core, Jaspr browser or Flutter test checks the same behavior (cited).
- **N/A**: depends on something with no Dart counterpart (JS server rendering, Web Component parsing, console debug logging).
- **GAP**: core behavior differs or is missing.
- **GAP-RENDERER**: DOM or widget behavior that is missing or has no renderer test.

| Group | Ported | Covered | N/A | Gap | Renderer gap |
| --- | --- | --- | --- | --- | --- |
| [Popups](popups.md) (rows) | 253 | 60 | 29 | 0 | 0 |
| [Menus and navigation](menus.md) | 208 | 19 | 22 | 0 | 0 |
| [Choice lists](choice.md) | 340 | 37 | 31 | 0 | 0 |
| [Forms and inputs](forms.md) | 581 | 102 | 14 | 0 | 0 |
| [Structure, media and gestures](structure.md) | 527 | 100 | 24 | 0 | 0 |
| [Agent observation and infrastructure](infra.md) | 511 | 203 | 172 | 0 | 0 |
| **Total** | **2420** | **521** | **292** | **0** | **0** |

Rows group related cases, so a title-by-title match finds 191 upstream titles with no row of their own at `5afb362`. All 191 are accounted for: 181 are Dart tests under the same title, counted in a grouped row (such as "placement (12 cases)"), and the other 10 have rows under a shortened title.

Public exports: [exports.md](exports.md) matches each upstream core export with no same-named Dart symbol to its Dart counterpart.

The GAP and GAP-RENDERER rows are the remaining parity work. The renderer pass closed 368 GAP-RENDERER rows with Jaspr browser tests (and fixes such as keyless keydown tolerance in every key handler, scrollbar-aware outside presses, select list naming, find-in-page stand-ins in row order, iframe-aware layers and context-menu long press); the last 9 followed: a pending roving rebind, cancelled clicks on unavailable commands, agent buttons on toasts and toolbars, Buttons shared with tooltip and menu triggers, and a modal layer that keeps outside children and live regions usable. No GAP or GAP-RENDERER rows remain. Fixed since the audit: the spring easing, the grid focus export, agent items on the typed select and combobox, form reset on disabled and controlled select, combobox and listbox, the hover bridge hull, select trigger labels, select and combobox open results and signals, encoded menu group ids, group labels named only while bound, item-icon slots and value icons, the change event on `ValueChange`, color picker page and edge keys, gamut fitting on commit and gamut-aware swatches, popup presets with `popupPrimitive`, disabled triggers mid-delay for submenus and navigation menus, trigger menu rows and empty parts that unbind, typed agent step values, input history (core, Jaspr and Flutter), list data with separators and a navigator that can skip or rest on disabled items, listbox ranges from a disabled anchor, select values outside the items (`valueToLabel`), value labels joined in a given language, crop ratio changes fitted about the middle, a shared pointer-kind store, toast swipe axis lock, resistance and focus after close, a Jaspr `keepFocus`, tree key events carried into a loading branch, submenus that refuse to close, ISO date helpers, a scroll picker, separators that move date segments on, toggle groups in disabled toolbars, a `checkPattern` APG checker, a reusable `createListbox`, iOS gesture golden replay, building blocks (grid focus, cell ranges, undo stack, inline edit, stick-to-bottom, layers), form-state restore, a Jaspr mount/checkDirection kit, off-page agent memory, press through popups and per-option marks, a carousel that waits for measuring, app-placed toast regions, `pressKeepsFocus`, write verbs that say whether they changed anything, persisted preferences (local, session and cookie storage, `Preference`, `ColorSchemePreference`, with a Jaspr `webStorageHost`), calendar date matchers, page keys, tab stops and range rules, agent calls run one at a time, steps refused behind an open modal (core), agent looks behind closed tabs, sections, collapsibles and pages (core), and the trigger menu's dismissed range.
