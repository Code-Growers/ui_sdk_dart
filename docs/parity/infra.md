# Parity audit: agent observation and primitive infrastructure

Upstream: core tests (packages/core/test) at the revision pinned in UPSTREAM.md.

Classes: COVERED (existing Dart test, cited), PORTED (new passing test in packages/ui_sdk_core/test/upstream/), N/A (no Dart counterpart), GAP (missing or different behavior), GAP-RENDERER (DOM behavior without a Jaspr/Flutter test). "partial" in a citation means the cited test checks the core of the behavior but not every assertion of the upstream case.

`debug.test.ts` does not exist upstream at the pinned revision (listed in the brief; nothing to classify).

## Counts

Total cases: 886

| Class | Count |
| --- | --- |
| COVERED | 203 |
| PORTED | 511 |
| N/A | 172 |
| GAP | 0 |
| GAP-RENDERER | 0 |

| Upstream file | Cases | COVERED | PORTED | N/A | GAP | GAP-RENDERER |
| --- | --- | --- | --- | --- | --- | --- |
| agent | 222 | 46 | 153 | 23 | 0 | 0 |
| agent-changed-nothing | 13 | 3 | 9 | 1 | 0 | 0 |
| agent-command-run | 2 | 1 | 1 | 0 | 0 | 0 |
| agent-field-errors | 1 | 0 | 1 | 0 | 0 | 0 |
| agent-file-input | 3 | 0 | 3 | 0 | 0 | 0 |
| agent-hidden-items | 5 | 4 | 1 | 0 | 0 | 0 |
| agent-late-take | 1 | 0 | 1 | 0 | 0 | 0 |
| agent-later | 1 | 1 | 0 | 0 | 0 | 0 |
| agent-look-open | 5 | 0 | 5 | 0 | 0 | 0 |
| agent-marks | 35 | 13 | 16 | 6 | 0 | 0 |
| agent-security | 7 | 4 | 2 | 1 | 0 | 0 |
| agent-server | 1 | 1 | 0 | 0 | 0 | 0 |
| agent-sheet-label | 2 | 0 | 2 | 0 | 0 | 0 |
| agent-sweep | 1 | 1 | 0 | 0 | 0 | 0 |
| agent-toggle-value | 2 | 0 | 2 | 0 | 0 | 0 |
| agent-trigger-order | 1 | 1 | 0 | 0 | 0 | 0 |
| agent-list-args | 3 | 3 | 0 | 0 | 0 | 0 |
| agent-one-item-label | 2 | 2 | 0 | 0 | 0 | 0 |
| agent-secret-groups | 6 | 0 | 6 | 0 | 0 | 0 |
| agent-section-landmarks | 6 | 0 | 6 | 0 | 0 | 0 |
| agent-tree-item-names | 5 | 0 | 3 | 2 | 0 | 0 |
| agent-waterfall-spans | 2 | 0 | 2 | 0 | 0 | 0 |
| observe | 16 | 9 | 7 | 0 | 0 | 0 |
| accessible-name | 15 | 2 | 12 | 1 | 0 | 0 |
| name-check-hidden | 2 | 0 | 2 | 0 | 0 | 0 |
| slot-role-messages | 1 | 0 | 0 | 1 | 0 | 0 |
| slot-roles | 10 | 1 | 9 | 0 | 0 | 0 |
| slot-types | 1 | 0 | 0 | 1 | 0 | 0 |
| part | 5 | 1 | 2 | 2 | 0 | 0 |
| part-keys | 6 | 0 | 2 | 4 | 0 | 0 |
| part-props-types | 1 | 0 | 0 | 1 | 0 | 0 |
| part-shortcut | 3 | 0 | 3 | 0 | 0 | 0 |
| primitive-direct | 5 | 0 | 0 | 5 | 0 | 0 |
| primitive-features | 4 | 0 | 3 | 1 | 0 | 0 |
| primitive-props | 9 | 0 | 2 | 7 | 0 | 0 |
| store | 21 | 0 | 1 | 20 | 0 | 0 |
| store-fanout | 5 | 0 | 0 | 5 | 0 | 0 |
| store-order | 4 | 3 | 1 | 0 | 0 | 0 |
| storage | 9 | 0 | 9 | 0 | 0 | 0 |
| storage-script | 7 | 0 | 7 | 0 | 0 | 0 |
| storage-server | 3 | 0 | 3 | 0 | 0 | 0 |
| server-kept-work | 5 | 1 | 0 | 4 | 0 | 0 |
| server-references | 10 | 1 | 7 | 2 | 0 | 0 |
| server-references-everywhere | 2 | 0 | 2 | 0 | 0 | 0 |
| debug-production | 1 | 0 | 1 | 0 | 0 | 0 |
| dev | 11 | 0 | 10 | 1 | 0 | 0 |
| dev-events | 2 | 0 | 2 | 0 | 0 | 0 |
| production | 2 | 0 | 2 | 0 | 0 | 0 |
| testing-kit | 24 | 0 | 16 | 8 | 0 | 0 |
| testing-settle | 1 | 0 | 1 | 0 | 0 | 0 |
| leaks | 1 | 1 | 0 | 0 | 0 | 0 |
| destroy | 5 | 0 | 2 | 3 | 0 | 0 |
| follow-after-destroy | 1 | 0 | 1 | 0 | 0 | 0 |
| follow-sync-copy | 1 | 0 | 1 | 0 | 0 | 0 |
| after-mount | 1 | 0 | 0 | 1 | 0 | 0 |
| asleep | 5 | 0 | 0 | 5 | 0 | 0 |
| building-blocks | 34 | 13 | 19 | 2 | 0 | 0 |
| canvas-blocks | 36 | 19 | 15 | 2 | 0 | 0 |
| editor-blocks | 37 | 16 | 20 | 1 | 0 | 0 |
| experiment-blocks | 17 | 5 | 10 | 2 | 0 | 0 |
| rebuilt-blocks | 54 | 19 | 35 | 0 | 0 | 0 |
| unchanged-render | 1 | 0 | 1 | 0 | 0 | 0 |
| write-from-script | 1 | 0 | 1 | 0 | 0 | 0 |
| web-css-has | 1 | 0 | 0 | 1 | 0 | 0 |
| color-scheme | 20 | 0 | 20 | 0 | 0 | 0 |
| color-scheme-server | 5 | 0 | 5 | 0 | 0 | 0 |
| preference | 11 | 0 | 9 | 2 | 0 | 0 |
| viewport | 20 | 10 | 10 | 0 | 0 | 0 |
| author-ids | 23 | 0 | 1 | 22 | 0 | 0 |
| second-copy-ids | 2 | 0 | 0 | 2 | 0 | 0 |
| release-attrs | 13 | 0 | 0 | 13 | 0 | 0 |
| restore-guards | 10 | 0 | 10 | 0 | 0 | 0 |
| restore-late-items | 11 | 0 | 11 | 0 | 0 | 0 |
| first-write | 4 | 0 | 0 | 4 | 0 | 0 |
| change-callbacks | 5 | 4 | 1 | 0 | 0 | 0 |
| action-source | 6 | 4 | 2 | 0 | 0 | 0 |
| disabled-everywhere | 3 | 3 | 0 | 0 | 0 | 0 |
| hidden-guard | 3 | 0 | 3 | 0 | 0 | 0 |
| controller-swap | 10 | 3 | 0 | 7 | 0 | 0 |
| controller-writes | 13 | 3 | 10 | 0 | 0 | 0 |
| order | 9 | 4 | 0 | 5 | 0 | 0 |
| indicator-template-list | 1 | 1 | 0 | 0 | 0 | 0 |
| mount-announcements | 2 | 0 | 2 | 0 | 0 | 0 |
| input-hints | 2 | 0 | 2 | 0 | 0 | 0 |
| input-tracking | 2 | 0 | 1 | 1 | 0 | 0 |
| style-ahead | 3 | 0 | 0 | 3 | 0 | 0 |
| focus-from-surroundings | 2 | 0 | 2 | 0 | 0 | 0 |

## Lib changes

- `packages/ui_sdk_core/lib/src/primitive.dart`: an observed primitive now registers under the kebab-case form of its definition name (`date-picker`, `color-picker`, `trigger-menu`, `token-input`, `navigation-menu`, `file-input`, `image-cropper`, `date-input`, `time-input`), matching upstream snapshots and the Dart controller views that already used kebab case. Part ids still use the definition name.
- `packages/ui_sdk_core/lib/src/observation.dart`:
  - `query(text:)` names a control by whole words of its label, row, kind and ref (upstream `wordsOf`), so "save" no longer finds "Saved replies". Item matching inside a list is unchanged.
  - A step ref matches whole words of a control's label even when it has no row ("name" finds "Display name", not "Username"). Before, word matching applied only with row text.
  - `AgentStep.expect` on a value held as a one-entry list (single Select) compares against that entry and its item label.
- New `packages/ui_sdk_core/lib/src/storage.dart`, `preference.dart` and `color_scheme.dart`: `ValueStorage` (local, session, cookie) over a renderer's `StorageHost`, `Preference` with `preferencesScript`, and `ColorSchemePreference` with `colorSchemeOf` over a `MediaQueryView`. `MediaQueryWatch` gained `media` ("not all" for an unknown feature). Jaspr supplies `webStorageHost()` (packages/ui_sdk_jaspr/lib/src/web_storage.dart, untested in a browser).

- Look behind closed places (`observation.dart`, agent 1635, 4617-5776): a holder registers its closed places with `attach(places:)`, an `AgentPlaces` (`action`, `closed` `AgentPlace`s with value, label, swaps, paged and confirm, `read`, `open`, `restore`; factories `choices`, `disclosure`, `pages`). Tabs, accordion, collapsible and pagination primitives supply them through the new `PrimitiveDefinition.agentPlaces`, and the `TabsController`/`AccordionController` views through `ValueObservationBinding.bind(places:)`. A step whose component isn't on the page opens each place in turn (sections before tabs and pages, asking `allow` with the place's step, skipping confirm-marked places and disabled tabs, at most 24 looks), puts it back, and enters the one way that holds it; two ways are refused with the places listed. `act(cancel:)` stops looking. `AgentResult` gained `appeared` and `gone`, and failed steps now carry upstream's messages (`No component ... Its labels`, `No item ... Its items`, `Needs a person`, "Behind what is closed"). `snapshot()` ends with a `closed` entry, and the new `queryClosed` reads what closed places hold (three rows per place in a full listing, with a `more` entry). `ObservationRegistry` gained `settle` and `placePatience`.
- Smaller registry changes that came with it: a ref no label has can name a kind ("accordion"); "Email > Name" matches when every word of the place is in the control's sections, not only the exact qualified label; a step that names a tab or section with no value, or a press with its label, selects or opens it; `AgentItem.confirm` (tabs read a tab part's `confirm` property) marks an item a person must approve; `ObservationPlacement.surroundingRowKey` and `attach(resolveRowKey:)` identify a row.
- Cases added at revision f59feeae (`observation.dart`, `accordion.dart`, `toggle_group.dart`, `check_control.dart`, `tree.dart`, `waterfall.dart`; Jaspr `observation_names.dart`, `testing/aria.dart`, `tree.dart`; Flutter `tree.dart`): `attach(explainRefusal:)` and `ValueObservationBinding.bind(explainRefusal:)` take an `AgentRefusalReason`, through which toggle and checkbox groups say "keeps one toggle pressed" and "\"<label>\" in <name> is disabled now", and trees and waterfalls say a setExpanded item "has none" (children); a secret group with a disabled item says it "has a disabled item, so its value can't be replaced"; a step the app cancels says "changed nothing: it is still ..."; an accordion's open or close of a section already there passes; setExpanded names an item no tree has; a slider, number input or rating refuses an object, flag, list or non-finite number with "takes a number"; Jaspr names read an element's own hidden styles only once it has child elements.

Tried and reverted: serializing `ObservationRegistry.act` (see agent line 1727 in the agent table).

Verification after the changes: `dart test` in ui_sdk_core (all passing), `dart analyze` in ui_sdk_core and ui_sdk_jaspr (clean), `flutter test` in ui_sdk_flutter (500 passing). Jaspr browser tests were not run (per the rules). Jaspr `registry.query(text:)` callers in observation_browser_test.dart and selection_browser_test.dart were read: all use whole labels, so the whole-word change should not affect them, but this is unverified in a browser.

## Ported test files

- ui_sdk_core/test/upstream/agent_part1_test.dart (agent.test.ts, first half; fixed from the half-written WIP: DateTime month, `controller.selected`, typed allow callback; select and combobox cases use the same `ValueObservationBinding` the renderers use, because the typed select/combobox primitives expose no agent items)
- ui_sdk_core/test/upstream/agent_part2_test.dart (agent.test.ts, second half)
- ui_sdk_core/test/upstream/agent_closed_places_test.dart (agent.test.ts looks behind closed tabs, sections, collapsibles and pages, with the real tabs, accordion, collapsible and pagination primitives)
- ui_sdk_core/test/upstream/{storage,storage_script,storage_server,preference,color_scheme,color_scheme_server}_test.dart (storage, preference and color scheme over fake `StorageHost` and `MediaQueryView`; shared fakes in storage_fakes.dart)
- ui_sdk_core/test/upstream/{destroy,follow_after_destroy,part,part_keys,primitive_props,store,store_order,testing_kit}_test.dart

## GAP list (grouped)

Fixes that need non-owned files:
- Typed `selectPrimitive` and `comboboxPrimitive` define no `agentItems`, so a primitive-mounted Select or Combobox exposes no items to the registry. Labels do not resolve, `expect` by label fails, and `query(within:)` returns no items. Proposed fix (select_primitive.dart, combobox_primitive.dart): `agentItems: (_, api) => api.controller.formOptions.map((o) => o.agentItem)`. The same applies to the combobox options list. The renderer controller views already do this.
- `SelectOption` refuses an empty value, so a disabled empty placeholder option cannot exist in a typed select (select.dart). Agent 1518 is ported with a renderer-bound select whose placeholder is an agent item.
- Jaspr and Flutter `date_input.dart` controller views name components `timeInput`/`dateInput`. Upstream and the primitives now use `time-input`/`date-input` (renderer files).

- Fixed: concurrent `act` calls run one at a time (agent 1727). Upstream queues them. Dart's Flutter button test relies on concurrent calls, so changing this needs a product decision and a renderer test update.

Missing features (no Dart counterpart):
- Done in core (observation.dart, with ports in agent_part5, agent_small_files, agent_marks and agent_closed_places tests): off-page memory (the 50 most recent components that left stay listed with `offPage`, and a closed query reads them), closed-list looks (agent-look-open), refs kept for 500 labels that leave and come back, the 100-entry snapshot cap, the find tie-breaks, the modal-covers message, press through popups (open, exact/whole-word/word-prefix match, disabled, `allow`, close on failure), the `click` alias, popover text and buttons in the snapshot, per-item confirm marks on rendered items, field errors, readings, toast regions while they hold a toast, checkbox/switch submit values, password `visible`/`setVisible`, settle waits for a late parent take or a turned-down move, per-step `steps` reports and the call's `values`, and the "stay done ... Send it again" suffix. `SdkHistory` asks an `allow` in `undoSourceAsync`/`seekAsync` (forms history rows).
- Jaspr passes the mark around a component through `surroundingConfirm`, and the marks on the rendered listbox options, tree rows, radios, tabs, accordion sections, navigation menu items and toolbar buttons, on toggles in a group, and on those of a headless listbox, tree, radio group, tabs and accordion. `ItemMarks` also reads the marks in the markup of a closed select, combobox, menu, command or trigger menu, and of tree rows that aren't rendered. The headless select, combobox, autocomplete, menu, trigger menu and tree read theirs too. What can't be read is asked about. Both renderers read `confirm` in the data of select, combobox, listbox, menu, command, tree, trigger menu and toggle group items. GAP: a mark on one item of a headless navigation menu or command isn't read, and rendered text and errors come only from tests. Neither renderer marks an ending panel's content hidden (agent 5727) or sets `ObservationRegistry.settle` to wait for its rebuild after a look opens a place.
- Text-to-number option coercion at the registry.
- Building blocks: ported to core with tests (UndoStack, InlineEdit, StickToBottom, CellRangeController with cellsToText/textToCells, ConnectController, OptionPreview, LassoController, SelectionModel, RovingFocus with a custom move, FocusRecovery, nearestInDirection/spatialMove, LayerStack/bindLayer; GridFocus and Virtualizer scrollMargin/items now tested). No renderer uses the new blocks yet; in particular nothing forwards page Escape, pointerdown and click to LayerStack.

GAP-RENDERER (DOM behavior with no Jaspr/Flutter test): accessible-name details (title-only, labelledby whitespace, hidden labelledby target, icon alt/title, nested labels, block vs inline words), aria-hidden/inert/visibility:hidden exclusion, rendered-only list items, sheet-mode name retention, date segment placeholder, number input name vs step button, table header rows, author-id references for field set and trigger menu, server references for unlabelled parts, viewport safe areas and scroll/focus measurement details, mount announcements after unmount, multi-touch second-finger handling, drag preview copies of radios/details, focus deferral to unbound roving items, layers in iframes, stick-to-bottom rows inside a wrapper, and exit ending styles.

## agent

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 70 | lists the components on the page with their label, state and actions | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent lists the components on the page with their label, state and actions |
| 85 | a step changes the component, reports the source agent and returns what changed | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a step changes the component, reports the source agent and returns what changed |
| 116 | a step whose value the option's kind doesn't take fails and changes nothing | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart: the registry checks a `set<Key>` step against the option's schema kind (`AgentStatus.invalidArgument`, `AgentResult.message`) |
| 139 | a value its parent takes a moment later did take | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent a value its parent takes a moment later did take |
| 154 | a number option given text takes the number | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart: text with a number in it is read as the number for a number option |
| 167 | the app can refuse a step in its change callback, since it knows the agent asked | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent the app can refuse a step in its change callback, since it knows the agent asked |
| 194 | a set whose component unmounts in its change callback takes | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a set whose component unmounts in its change callback takes |
| 220 | a set to the value a field already holds, or one it formats, takes | PORTED | ui_sdk_core/test/upstream/agent_set_folded_test.dart (same name): a set the field asked for and then canceled or formatted takes when the field holds the value up to case and surrounding spaces |
| 237 | an empty field lists its placeholder, and a filled one doesn't | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: native and SDK text editors disclose empty placeholders and redact sensitive fields immediately |
| 257 | an empty date field's segment dashes aren't its placeholder | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: an empty date field's segment dashes aren't its placeholder |
| 282 | a step on what an open modal covers is refused, with what is open | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart: `attach(inert:)` and `AgentStatus.covered` with the upstream message. The renderers do not pass `inert` yet. |
| 297 | allow refuses an action before it runs | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent allow refuses an action before it runs |
| 323 | a disabled component takes no actions, and a call says what it takes | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a disabled component takes no actions, and a call says what it takes |
| 334 | a component inside a disabled fieldset takes no actions | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a component inside a disabled fieldset takes no actions |
| 362 | a %s inside a disabled fieldset takes no actions | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a input inside a disabled fieldset takes no actions; ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a textarea inside a disabled fieldset takes no actions |
| 392 | a read-only %s takes no actions, and a required one says so | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a read-only input takes no actions, and a required one says so; ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a read-only textarea takes no actions, and a required one says so |
| 422 | a date picker whose input a disabled fieldset disables takes no actions | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a date picker whose input a disabled fieldset disables takes no actions |
| 447 | a date picker whose keyed input a disabled fieldset disables takes no actions, as adapters bind it | COVERED | ui_sdk_core/test/date_input_primitive_test.dart / ui_sdk_jaspr/test/menu_browser_test.dart :: agent opening respects disabled fieldsets (fieldset gating of keyed inputs is Jaspr-specific; date-picker keyed input not separately tested -> partial) |
| 471 | a number input at its max still takes actions, though its increment button is disabled | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a number input at its max still takes actions, though its increment button is disabled |
| 491 | a number input takes its field's name, not the name of a step button before it | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a number input takes its field's name, not the name of a step button before it |
| 517 | a component that leaves the page stays in the snapshot as off the page, with the state it had | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent a component that leaves the page stays in the snapshot as off the page, with the state it had |
| 539 | a password field isn't kept once it leaves the page | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a password field isn't kept once it leaves the page |
| 555 | a toast's action and close are pressed by their text, a link action too | PORTED | ui_sdk_jaspr/test/agent_buttons_gaps_browser_test.dart :: a toast's action and close are pressed by their text, a link action too |
| 613 | a toolbar's buttons are pressed by their text | PORTED | ui_sdk_jaspr/test/agent_buttons_gaps_browser_test.dart :: a toolbar's buttons are pressed by their text |
| 638 | a password's value never reaches the agent, even while it's shown | COVERED | ui_sdk_core/test/text_input_primitive_test.dart :: a password toggles its visibility, hides on submit and stays secret; ui_sdk_jaspr/test/observation_browser_test.dart :: text editor history restores its native value and redacts a revealed password |
| 670 | how a private field shows isn't redacted: a password's visible and a list's open | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent how a private field shows isn't redacted: a password's visible and a list's open |
| 718 | registerTools registers the three methods as WebMCP tools, and unregisters them | N/A | WebMCP: registerTools hands act/query/snapshot to navigator.modelContext; Dart has no browser model-context API to register with |
| 806 | an expect step checks a value or its item's label, changes nothing, and stops the call when it differs | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent an expect step checks a value or its item's label, changes nothing, and stops the call when it differs |
| 839 | setValue refuses an item a select doesn't have, and lists its items | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent setValue refuses an item a select doesn't have, and lists its items |
| 858 | setValue names an item of a select whose values are numbers by its label | N/A | Dart select values are always String keys (SelectOption.value is a String); a list whose values are numbers can't be built |
| 882 | setValue by a label sets that item's own value, not a disabled item's number that reads like it | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent setValue by a label sets that item's own value, not a disabled item's number that reads like it |
| 903 | setValue by a label sets that item's own value when the values are objects | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 924 | setValue by a label refuses a disabled item of a select with its own keys | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent setValue by a label refuses a disabled item of a select with its own keys |
| 964 | a combobox refuses a value that isn't in its list, unless it allows custom values | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a combobox refuses a value that isn't in its list, unless it allows custom values |
| 1004 | a combobox takes an item it shows while its query is empty, by its value or its label | COVERED | ui_sdk_core/test/combobox_test.dart :: agent labels resolve before custom values and preserve retained option keys |
| 1033 | a combobox or select whose data has no items refuses any value | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a combobox or select whose data has no items refuses any value |
| 1064 | a combobox that renders its own items and shows none refuses a value, unless it allows custom values | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent a combobox that renders its own items and shows none refuses a value, unless it allows custom values |
| 1094 | a combobox takes the value it holds, even one its list no longer has | COVERED | ui_sdk_core/test/combobox_test.dart :: agent labels resolve before custom values and preserve retained option keys (retained option keys) |
| 1118 | setValue takes labels in a list of values, like a multiple combobox's | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent setValue takes labels in a list of values, like a multiple combobox's |
| 1144 | setValue takes one value or label for a list, like a multiple combobox's | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent setValue takes one value or label for a list, like a multiple combobox's |
| 1169 | setValue reads a token input's text as tokens, not as a list of one | COVERED | ui_sdk_core/test/agent_test.dart :: token edits validate whole values and preserve generated identity through undo |
| 1191 | setValue refuses a disabled item, by its label or its value, as a person can't choose it | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent setValue refuses a disabled item, by its label or its value, as a person can't choose it |
| 1216 | setValue compares object values by their contents, not as text | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 1241 | setValue keys object values the way the select does, so other fields can't pass a disabled item | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 1292 | setValue by an item's key or label sets the item's own object value in a select | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 1313 | setValue by an item's key sets the item's own object value in a combobox | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 1332 | setValue by keys and labels sets each item's own object value in a multiple listbox | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 1358 | a list whose data holds object values lists each by its key, and setValue by that key sets the object | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 1383 | an item's label puts a space between its blocks, as it reads on the page | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: an item's label puts a space between its blocks, as it reads on the page (authored tabs: Dart listbox items take their labels from data) |
| 1412 | setValue refuses a disabled option that renders only while its select is open | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: setValue refuses a disabled option that renders only while its select is open (items from data; single value) |
| 1489 | setValue refuses a list of values holding a disabled option that renders only while open | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: setValue refuses a disabled option that renders only while its select is open (the list-of-values variant) |
| 1499 | an item enabled after a failed step can be chosen, since disabled items are read anew each step | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent an item enabled after a failed step can be chosen, since disabled items are read anew each step |
| 1518 | opening a select names no item, so a disabled empty placeholder doesn't stop it | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent opening a select names no item, so a disabled empty placeholder doesn't stop it (the empty placeholder is a renderer-bound item, since `SelectOption` refuses an empty value) |
| 1543 | opening a dialog with a payload opens it once, since a payload names no item | COVERED | ui_sdk_core/test/dialog_primitive_test.dart :: triggers open the content, close parts run actions, agents toggle it |
| 1561 | setValue refuses a disabled object-valued option named by its label | N/A | Dart select/combobox/listbox values are always the item's String key; app objects sit beside the control (SelectCollection.byValue, ListItem.value) and are never its value, so setValue has no object value to set, key or compare |
| 1589 | setValue takes text that matches a disabled suggestion in an autocomplete, as a person can type it | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent setValue takes text that matches a disabled suggestion in an autocomplete, as a person can type it |
| 1607 | setValue takes an item's label ignoring accents and case | COVERED | ui_sdk_core/test/radio_group_primitive_test.dart :: agents choose radios by value or visible label; ported accent/case naming in upstream/agent_part2_test.dart |
| 1621 | a label two items share is refused, with their values | COVERED | ui_sdk_core/test/agent_test.dart :: duplicate labels, off-limits entries and unmount during confirmation |
| 1635 | a name two closed sections share is refused, with the sections, and opening one first finds it | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: a name two closed sections share is refused, with the sections, and opening one first finds it |
| 1686 | act finishes in a hidden tab, where the browser runs no frames | N/A | Tests that upstream act's settle doesn't wait on requestAnimationFrame, which a hidden tab never runs; Dart act settles on futures/microtasks and never waits on a frame |
| 1702 | registerTools warns when a tool name is taken, and not when the page turns WebMCP off | N/A | WebMCP registerTools (navigator.modelContext tool names, page opt-out); no Dart counterpart |
| 1727 | acts run one at a time, so one can't answer the confirm another waits on | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart: `ObservationRegistry.act` runs calls one at a time, starting at once when idle |
| 1751 | a tree's items reach inside collapsed branches, and come from paths too | COVERED | ui_sdk_core/test/tree_test.dart :: agent Tree writes resolve unique known labels even inside collapsed branches |
| 1797 | a component whose elements are all hidden, like one in a closed dialog, isn't on the page | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a component whose elements are all hidden, like one in a closed dialog, isn't on the page |
| 1813 | a component in a popup that's animating out, like a menu after a choice, isn't on the page | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: private $kind reads current DOM privacy and item availability (panels animating out excluded per docs/upstream-review 9945702); partial |
| 1831 | a component inside aria-hidden isn't on the page | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a component inside aria-hidden isn't on the page |
| 1846 | a reading, like a progress bar's value, is in the snapshot | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent a reading, like a progress bar's value, is in the snapshot (a reading is attached with state and no actions) |
| 1860 | a step without a ref or an action fails with a message the model can act on | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: a step without a ref or an action fails with a message the model can act on (an empty ref/action String; lib: observation.dart validates before any step) |
| 1862 | expect checks a %s's reading, the value the snapshot shows | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent readings and numbers expect checks a $kind's reading, the value the snapshot shows (progress and meter readings attached with state and no actions) |
| 1879 | a call that isn't { steps } fails before anything runs, and says what act takes | N/A | Dart act takes Iterable<AgentStep>; a call that isn't a list of steps is a compile error, so there's no call shape to check at run time |
| 1912 | a step with a key it doesn't take, or args that aren't a list, fails before any step runs | N/A | AgentStep has only ref, action and a List arguments; an extra key or non-list args can't be written in Dart |
| 1977 | a number past a slider's range is refused, not clamped, and one off its steps fails the step | COVERED | ui_sdk_core/test/slider_primitive_test.dart :: a controlled vertical slider waits for its owner and agents set it (range refusal); partial |
| 2004 | a range slider's numbers that moved fail the step too | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: JSON arrays update live slider thumbs and history restores them |
| 2026 | a range slider refuses %s and keeps its thumbs | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: JSON arrays update live slider thumbs and history restores them |
| 2051 | a private field a callback keeps as it is passes a right guess and a wrong one alike | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a private field a callback keeps as it is passes a right guess and a wrong one alike |
| 2075 | a number field with only a max says so | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a number field with only a max says so |
| 2092 | a number is text to a field that holds text | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: a number is text to a field that holds text (lib: observation.dart turns a number into text for a string-valued component) |
| 2099 | a single slider refuses %j and changes nothing | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent readings and numbers a single slider refuses $value and changes nothing (lib: observation.dart refuses an object, flag, list or non-finite number for one number with "setValue on <name> takes a number.") |
| 2105 | a file input takes no text, so a set fails and its value stays as it was | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a file input takes no text, so a set fails and its value stays as it was |
| 2130 | a number is text to a list of text with nothing chosen, and a number to a list of numbers | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: a number is text to a list of text with nothing chosen, and a number to a list of numbers (first half; numeric item values don't exist in Dart) |
| 2157 | the bridge carries its tools, for an agent that finds it on the page | N/A | agent.tools is the JS window bridge's tool list for page-discovered WebMCP agents; Dart exposes ObservationRegistry methods, no tool descriptors |
| 2170 | a reading inside data-agent-secret is redacted | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent a reading inside data-agent-secret is redacted (a reading is attached with state and no actions) |
| 2189 | a date picker takes a date without opening its calendar to look for an item | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a date picker takes a date without opening its calendar to look for an item |
| 2206 | a date picker is named by its input's label, not by the month its calendar shows | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a date picker is named by its input's label, not by the month its calendar shows |
| 2226 | a select keeps its trigger's name when its popup's search field mounts | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a select keeps its trigger's name when its popup's search field mounts (SdkCombobox with inputInPopup: SdkSelect has no search field) |
| 2246 | a dialog without a title is named by its content's label, not by a button inside it | COVERED | ui_sdk_jaspr/test/popup_agent_browser_test.dart :: popover targets follow the live panel label and a unique trigger (dialog naming fallback per docs 12af339); partial |
| 2269 | item labels read as text: spaces collapsed, and without a nested item's text | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: item labels read as text: spaces collapsed, and without a nested item's text (the tabs half; Dart tree items take their labels from data) |
| 2311 | a single tab doesn't name its tabs over the list's label | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: composites follow names on their own roots, including with one item |
| 2335 | an item's label leaves out text a screen reader skips, like its check mark | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: an item's label leaves out text a screen reader skips, like its check mark (authored tabs) |
| 2374 | a button whose text a screen reader skips is pressed by its name | COVERED | ui_sdk_jaspr/test/button_browser_test.dart :: agent activation uses the accessible name and the native submit path |
| 2400 | a button with no text but what's off-limits isn't named by it | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: private label text never enters live agent control names |
| 2420 | of two components on one field, the step goes to the one that takes its action | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent of two components on one field, the step goes to the one that takes its action |
| 2449 | a press waits for the button's action, and a failed action fails the step | COVERED | ui_sdk_flutter/test/button_test.dart :: a scoped agent awaits button actions and cannot press a pending button |
| 2489 | a button rendered as a link lists press and takes it | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a button rendered as a link lists press and takes it |
| 2514 | a press takes a button's own text | COVERED | ui_sdk_jaspr/test/button_browser_test.dart :: agent activation uses the accessible name and the native submit path |
| 2544 | a closed select's items come from its data, without opening it | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent a closed select's items come from its data, without opening it |
| 2605 | finds components by the words of their label, and lists with matching items under them | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent query finds components by the words of their label, and lists with matching items under them |
| 2624 | kind keeps one kind of component, and a query needs something to look for | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent query kind keeps one kind of component, and a query needs something to look for |
| 2644 | a long list's items stop at 50 and say how many more there were | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent query a long list's items stop at 50 and say how many more there were |
| 2657 | from skips items, so a long list reads past its first 50 | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent query from skips items, so a long list reads past its first 50 |
| 2688 | from needs within and a count of items to skip | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent query from needs within and a count of items to skip |
| 2700 | a list with more items than a snapshot lists says how many it has | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: agent query a list with more items than a snapshot lists says how many it has |
| 2725 | a long page's snapshot stops at 100, keeps what's open and ends with how many were left out | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent a long page's snapshot stops at 100, keeps what's open and ends with how many were left out |
| 2749 | presses the button a component is, and a button inside an open one | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent presses the button a component is, and a button inside an open one |
| 2788 | a component on a row carries the row's text, so rows with the same controls differ | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: row text distinguishes native and SDK buttons with the same label |
| 2798 | a row's text is whole on its first component and brief on the next, and a press with the row's name and a button's text is on that button | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: row text names SDK editors and custom primitives without including their contents (brief second-row text not checked: partial) |
| 2832 | a table's header row adds no row text, so a header button is found by its label | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a table's header row adds no row text, so a header button is found by its label |
| 2858 | an expect step checks a row's text and a checked state | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent rows an expect step checks a row's text and a checked state |
| 2874 | a component that leaves and comes back, like a tab's, keeps its ref | COVERED | ui_sdk_flutter/test/primitive_test.dart :: snapshots follow keyed widgets as records move around a nested control (refs preserved); Jaspr remount ref reuse untested |
| 2920 | twins with the same label that leave and come back keep their own refs, with no off-page copy left | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent refs twins with the same label that leave and come back keep their own refs, with no off-page copy left |
| 2947 | only the last 500 labels that left keep a ref for when they come back | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent refs only the last 500 labels that left keep a ref for when they come back |
| 2982 | a row's text leaves out the component's own label | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: row text names SDK editors and custom primitives without including their contents |
| 2991 | a component keeps its ref when its row's text changed before it left | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent refs a component keeps its ref when its row's text changed before it left |
| 3020 | runs several steps in order, finds components by label or row text, and reports what they changed | COVERED | ui_sdk_core/test/agent_test.dart :: awaits an action before starting the next and stops on refusal |
| 3057 | names a component by whole words of its label, so part of a word matches nothing | PORTED | ui_sdk_core/test/upstream/agent_part1_test.dart :: names a component by whole words of its label, so part of a word matches nothing |
| 3073 | names a component ignoring accents and case | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act names a component ignoring accents and case |
| 3097 | labels that differ only by an accent name both components, with their refs | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act labels that differ only by an accent name both components, with their refs |
| 3116 | an exact label doesn't beat a row that holds the same words, since page text can be anyone's | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act an exact label doesn't beat a row that holds the same words, since page text can be anyone's |
| 3144 | an open component whose label only holds the words doesn't beat the exact label | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press an open component whose label only holds the words doesn't beat the exact label |
| 3177 | a label that matches exactly still wins when nothing else holds its words | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act a label that matches exactly still wins when nothing else holds its words |
| 3188 | stops at the first step that fails and says which | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act stops at the first step that fails and says which |
| 3206 | a label that names two components is refused, with their refs | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act a label that names two components is refused, with their refs |
| 3216 | a press by label on a Button that opens a tooltip and a menu presses the Button | PORTED | ui_sdk_jaspr/test/agent_buttons_gaps_browser_test.dart :: a press by label on a Button that opens a tooltip and a menu presses the Button |
| 3238 | the snapshot leaves out a closed tooltip whose trigger is a listed Button | PORTED | ui_sdk_jaspr/test/agent_buttons_gaps_browser_test.dart :: the snapshot leaves out a closed tooltip whose trigger is a listed Button |
| 3264 | a press with the text of a button in the dialog a Button opens is on the dialog | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a press with the text of a button in the dialog a Button opens is on the dialog |
| 3290 | setValue takes an item's label as well as its value | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act setValue takes an item's label as well as its value |
| 3313 | an accordion's open takes a section's label, and "dialog" names an alert dialog | COVERED | ui_sdk_core/test/accordion_primitive_test.dart :: observed custom items accept names and preserve disabled selections (alert dialog kind alias untested: partial) |
| 3348 | a step finds a component inside a closed accordion section and opens it | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: a declared path reveals a closed section before applying an agent step (Dart needs an app-declared path) |
| 3389 | a step's change commits once, like a drag that ended or text typed and left | COVERED | ui_sdk_core/test/observation_test.dart :: staged edits settle once, secrets are redacted, and detach stops reporting |
| 3439 | a change that didn't take, or one code makes, commits nothing | COVERED | ui_sdk_core/test/observation_test.dart :: history respects vetoes, replays through the API and drops the redo branch |
| 3463 | what a private field's commit throws reads redacted, and a public field's reads as it is | COVERED | ui_sdk_core/test/agent_test.dart :: committing a newly private control redacts the buffered previous value |
| 3497 | only the component a step names commits, so a private one its callback mounts and changes commits nothing | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent commits only the component a step names commits, so a private one its callback mounts and changes commits nothing |
| 3542 | a step that fails after it moved the value still commits where it landed | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent commits a step that fails after it moved the value still commits where it landed |
| 3558 | a slider given text takes the number in it | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: a slider given text takes the number in it (lib: observation.dart reads the leading number for numeric components) |
| 3580 | a number field refuses text with grouped digits, which would read as the first group | COVERED | ui_sdk_core/test/number_input_test.dart (observed numeric field rejects nonnumeric values per docs 02a1369); partial |
| 3599 | a select with a few items shows them | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act a select with a few items shows them |
| 3682 | press opens a closed popup to press a button inside it | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press press opens a closed popup to press a button inside it |
| 3702 | press takes a button whose words the text holds in order from its first, and refuses any other near miss | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press press takes a button whose words the text holds in order from its first, and refuses any other near miss |
| 3735 | press with no text clicks a closed popup's trigger, which opens it | COVERED | ui_sdk_jaspr/test/popup_agent_browser_test.dart :: agent opener checks all attached dialog and popover triggers |
| 3745 | press with no text opens a popup whose one trigger has a key, like a web component's id | N/A | Keys a trigger by a custom element's id attribute (Web Components adapter); Dart triggers are bound by the renderer, not keyed by a host element id |
| 3755 | a press on a disabled button fails, and closes the popup it opened | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a press on a disabled button fails, and closes the popup it opened (Dart buttons carry one disabled flag a renderer sets from `disabled` or `aria-disabled`) |
| 3770 | a press on an aria-disabled button fails, and closes the popup it opened | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a press on an aria-disabled button fails, and closes the popup it opened (Dart buttons carry one disabled flag a renderer sets from `disabled` or `aria-disabled`) |
| 3785 | a press on a disabled button in a popup the person opened fails, and leaves it open | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a press on a disabled button in a popup the person opened fails, and leaves it open |
| 3800 | a press on a button a disabled fieldset disables fails | COVERED | ui_sdk_jaspr/test/menu_browser_test.dart :: agent opening respects disabled fieldsets and uses the enabled detached trigger; ui_sdk_flutter/test/toggle_group_test.dart :: fieldset blocks Toggle Group controller and observed presses until release |
| 3813 | a press on a button disabled while its confirmation is pending fails, and closes the popup | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: individual Toggle observation checks the rendered button again after confirmation |
| 3841 | a press allow refuses doesn't open the popup | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a press allow refuses doesn't open the popup |
| 3857 | a press refused once its button shows closes the popup it opened | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a press refused once its button shows closes the popup it opened |
| 3882 | a dialog shared by many triggers lists them, and a press opens it through the one it names | COVERED | ui_sdk_jaspr/test/popup_agent_browser_test.dart :: agent opener checks all attached dialog and popover triggers |
| 3911 | a refused press returns once the dialog it opened has left the page | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a refused press returns once the dialog it opened has left the page |
| 3961 | query and a refused step's message read a closed popup without opening it | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press query and a refused step's message read a closed popup without opening it |
| 3976 | a click is a press, and so is a value that names a button on a component with only buttons | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a click is a press, and so is a value that names a button on a component with only buttons |
| 4024 | a list whose items show only while it's open is opened for a label only once allow lets the step | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a list whose items show only while it's open is opened for a label only once allow lets the step (items from data: the refused step leaves it closed) |
| 4045 | query on a list whose items show only while it's open leaves it closed and says how act reaches them | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press query on a list whose items show only while it's open leaves it closed and says how act reaches them |
| 4058 | on a long page, act's values keep the fields it touched or changed, then others up to 100, and how many more | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent values on a long page, act's values keep the fields it touched or changed, then others up to 100, and how many more |
| 4098 | is still running when the step ends | COVERED | ui_sdk_flutter/test/button_test.dart :: a scoped agent awaits button actions and cannot press a pending button |
| 4107 | fails the step when it rejects before the step ends | COVERED | ui_sdk_core/test/agent_test.dart :: awaits an action before starting the next and stops on refusal |
| 4152 | without one, the actions are the api's methods named like a change | N/A | Derives actions by reflecting over the api object's method names; Dart has no runtime reflection here, primitives declare agentActions explicitly |
| 4158 | its items show in the snapshot when none are on the page | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: a primitive's agent key its items show in the snapshot when none are on the page |
| 4168 | the items its agent key gives show in the snapshot for any action | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: a primitive's agent key the items its agent key gives show in the snapshot for any action |
| 4200 | an item on the page goes by the label its agent key gives, which act takes | COVERED | ui_sdk_core/test/primitive_test.dart / upstream/agent_part2_test.dart :: the items its agent key gives show in the snapshot for any action |
| 4238 | its actions are the only ones an agent sees and takes | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: a primitive's agent key its actions are the only ones an agent sees and takes |
| 4249 | a closed list refuses text that names none of its items | COVERED | ui_sdk_core/test/agent_test.dart :: scoped menu actions use item labels and await the selected action; partial |
| 4266 | an action with no option in the schema takes its arguments unchecked | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: a primitive's agent key an action with no option in the schema takes its arguments unchecked |
| 4276 | an input in a group with a clear button is one input, and clears by its label | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: an input in a group with a clear button is one input, and clears by its label |
| 4310 | shown hides it from the agent while it returns false | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent shown shown hides it from the agent while it returns false |
| 4321 | a separator on the page is never listed, since it has nothing to read or change | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: a primitive's agent key a separator on the page is never listed, since it has nothing to read or change |
| 4332 | a toast region is listed only while it holds a toast | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent shown a toast region is listed only while it holds a toast |
| 4349 | names where the app writes a component, from the nearest stamped element | N/A | Reads source locations stamped on elements by JS bundler plugins (data-source attrs); Dart builds have no such stamping |
| 4368 | reads Svelte's element locations | N/A | Svelte's __svelte_meta element locations; Svelte-only |
| 4385 | names where the app uses a Svelte component with no element of its own around it | N/A | Svelte component locations; Svelte-only |
| 4409 | skips the Svelte adapter's own files for the app's | N/A | Svelte adapter file filtering; Svelte-only |
| 4432 | leaves it out when nothing says where | N/A | Part of the bundler source-location stamping feature, which Dart builds don't have |
| 4617 | a step finds its component on another tab, selects the tab and says what came with it | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a step finds its component on another tab, selects the tab and says what came with it |
| 4640 | a step finds its component in a closed section of another tab | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a step finds its component in a closed section of another tab |
| 4652 | a name with its tab or section in front and no > finds the component there | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: rendered roots qualify text fields, controller views and custom primitives in repeated sections (section > name form); no-">" form untested |
| 4677 | snapshot ends by naming the closed tabs and sections, which act reaches | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section snapshot ends by naming the closed tabs and sections, which act reaches |
| 4695 | snapshot has no closed entry on a page with nothing closed | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section snapshot has no closed entry on a page with nothing closed |
| 4703 | a name two sections behind a tab share is refused, and the page goes back | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a name two sections behind a tab share is refused, and the page goes back |
| 4714 | a section before the name picks between look-alikes, by the words it shares with where each is | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: named sections distinguish duplicate native and SDK controls |
| 4736 | a place that only half fits is refused, with what each closed place holds | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a place that only half fits is refused, with what each closed place holds |
| 4749 | a wrong guess says what the closed tabs and sections hold, so the steps after it can be fixed with it | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a wrong guess says what the closed tabs and sections hold, so the steps after it can be fixed with it |
| 4773 | a closed query reads what the other tabs and closed sections hold, and goes back | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a closed query reads what the other tabs and closed sections hold, and goes back |
| 4810 | a closed query asks allow before each look, and a browser agent's asks registerTools' allow too | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a closed query asks allow before each look, and a browser agent's asks registerTools' allow too (partial: registerTools' allow is the browser's modelContext, N/A) |
| 4855 | a closed query whose look nobody answers says so and leaves the page as it was | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a closed query whose look nobody answers says so and leaves the page as it was |
| 4873 | a wrong guess still fails as a step when the look for what is closed isn't answered | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a wrong guess still fails as a step when the look for what is closed isn't answered |
| 4890 | a browser agent's call that is cancelled or throws gets an error it can read | N/A | Goes through registerTools' WebMCP execute(input, {signal}) and a BigInt JSON failure; no WebMCP in Dart (act's own cancel is ported under agent-marks) |
| 4934 | a set with no value, or a call with no steps, fails | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act behind a closed tab or section a set with no value, or a call with no steps, fails |
| 4948 | look-alikes in two sections keep their own refs, and say their section | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act behind a closed tab or section look-alikes in two sections keep their own refs, and say their section |
| 4980 | a row whose text holds a place and a name doesn't take the step for them | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act behind a closed tab or section a row whose text holds a place and a name doesn't take the step for them |
| 4999 | a step that names a tab or a section and gives no value means that one | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a step that names a tab or a section and gives no value means that one |
| 5026 | values keep a field its framework hasn't let go of yet | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent values values keep a field its framework hasn't let go of yet |
| 5048 | a section isn't named by a heading inside data-agent-hidden, and one that holds some names it with its other text | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: private label text never enters live agent control names; heading-in-hidden section naming partial |
| 5080 | a component isn't named by text inside data-agent-hidden | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: private label text never enters live agent control names |
| 5119 | what a field holds, or what hidden takes off the page, is never read as a name or as a row's text | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: row text names SDK editors and custom primitives without including their contents |
| 5161 | a confirm mark on a part alone in its slot with a key of its own asks on every step, and shows in the snapshot | PORTED | ui_sdk_core/test/upstream/agent_part2_test.dart :: agent act behind a closed tab or section a confirm mark on a part alone in its slot with a key of its own asks on every step, and shows in the snapshot |
| 5185 | a field that was never shown isn't in a call's values, on a failed call either | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent values a field that was never shown isn't in a call's values, on a failed call either (hidden via `surroundingHidden`) |
| 5217 | a failed step says the steps before it stay done and what to send again | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a failed step says the steps before it stay done and what to send again |
| 5239 | allow is asked before each tab or section opens to look, and a no keeps it closed | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section allow is asked before each tab or section opens to look, and a no keeps it closed |
| 5257 | a tab its parent selects a moment later is still looked behind | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a tab its parent selects a moment later is still looked behind |
| 5266 | a tab its parent selects a moment later is back before the next one opens | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a tab its parent selects a moment later is back before the next one opens |
| 5285 | a tab inside data-agent-confirm isn't opened to look, and a step on it needs a person | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a tab inside data-agent-confirm isn't opened to look, and a step on it needs a person (the tab's `confirm` part property stands for data-agent-confirm) |
| 5313 | a look that allow stops part way puts the tab back | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a look that allow stops part way puts the tab back (what allow throws reaches the act caller after the tab goes back) |
| 5329 | a disabled tab isn't opened to look | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a disabled tab isn't opened to look |
| 5337 | sections open to look before tabs do, and tabs stay when a section has it | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section sections open to look before tabs do, and tabs stay when a section has it |
| 5353 | a name the page has twice is refused without opening anything | COVERED | ui_sdk_core/test/agent_test.dart :: ambiguous reveal routes and private values do not run actions |
| 5425 | a section and a collapsible inside data-agent-confirm aren't opened to look, and a step on one needs a person | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a section and a collapsible inside data-agent-confirm aren't opened to look, and a step on one needs a person (AgentItem.confirm and the collapsible's confirm stand for data-agent-confirm) |
| 5454 | what a closed section still holds as it animates out isn't taken for the next one's | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section what a closed section still holds as it animates out isn't taken for the next one's (leaving content attached with `inert`) |
| 5514 | a step finds its component on another page of a pagination and goes there | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a step finds its component on another page of a pagination and goes there |
| 5533 | a step finds its component in a closed collapsible and opens it | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a step finds its component in a closed collapsible and opens it |
| 5542 | a wrong guess says what the other pages and a closed collapsible hold, and the page goes back | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a wrong guess says what the other pages and a closed collapsible hold, and the page goes back |
| 5553 | what one step's look found is not said again by a later step that looks nowhere | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section what one step's look found is not said again by a later step that looks nowhere |
| 5564 | a press that names a button and no component presses it in the popup that is open | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a press that names a button and no component presses it in the popup that is open |
| 5598 | an open popover says its own text beside its buttons, up to a limit | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press an open popover says its own text beside its buttons, up to a limit |
| 5622 | an open popover's text leaves out what a private field or region inside it says | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press an open popover's text leaves out what a private field or region inside it says |
| 5649 | a name the page lacks under an open modal says what is open over it, with its buttons | PORTED | ui_sdk_core/test/upstream/agent_part5_test.dart :: agent press a name the page lacks under an open modal says what is open over it, with its buttons |
| 5671 | a name can put a component around it first, by its label or its kind | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: rendered roots qualify text fields, controller views and custom primitives in repeated sections (by label); by kind untested |
| 5708 | a cancelled call stops looking behind what is closed | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a cancelled call stops looking behind what is closed |
| 5727 | what a closing panel still holds counts as gone | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: what a closing panel still holds counts as gone |
| 5739 | a listing of the whole page shows three rows of each closed place and counts the rest, and text finds them all | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a listing of the whole page shows three rows of each closed place and counts the rest, and text finds them all |
| 5762 | a listing of one kind shows every row of a closed place | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a listing of one kind shows every row of a closed place |
| 5776 | two controls on one row count as one of a closed place's three rows | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section two controls on one row count as one of a closed place's three rows |
| 5799 | a long list of what left the page stops at ten and counts the rest | PORTED | ui_sdk_core/test/upstream/agent_closed_places_test.dart :: agent act behind a closed tab or section a long list of what left the page stops at ten and counts the rest |

## agent-changed-nothing

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 61 | a clear the app cancels fails, and the step after it doesn't run | COVERED | ui_sdk_core/test/agent_test.dart :: snapshots and scoped actions respect disabled state, redaction and veto (vetoed write refuses, later steps stop per "awaits an action before starting the next and stops on refusal") |
| 81 | a clear of an empty field passes | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing a clear of an empty field passes |
| 89 | a clear of files the app cancels fails | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing a clear of files the app cancels fails |
| 109 | a close the app cancels fails, and a close of a closed popover passes | COVERED | ui_sdk_core/test/dialog_primitive_test.dart :: triggers open the content, close parts run actions, agents toggle it; vetoed close: GAP partial |
| 129 | a close of a menubar with no menu open passes | COVERED | ui_sdk_core/test/menubar_primitive_test.dart :: a menubar switches open menus and lets agents open and close (closing with none open untested: partial) |
| 140 | an increment the app turns down and makes itself a moment later passes | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing an increment the app turns down and makes itself a moment later passes (the app's later write runs under `withChangeSource(programmatic)`, since a Dart zone carries the agent source into timers) |
| 161 | an increment at the max fails and says what the field holds | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing an increment at the max fails and says what the field holds |
| 177 | a private field's increment at the max says nothing | N/A | Dart's registry gives a secret field no value-changing actions (ObservedControl._methods keeps only setVisible/setOpen/open/close), so a private increment can't run and there's no result to redact |
| 207 | an open the app cancels fails and says what the accordion holds | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing an open the app cancels fails and says what the accordion holds (lib: observation.dart says "changed nothing: it is still ..." for a step the app canceled) |
| 218 | an open of a section that is open already passes | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing an open of a section that is open already passes (lib: accordion.dart open/close of a section already there returns true) |
| 226 | a set to the value a field already holds passes and says so | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing a set to the value a field already holds passes and says so |
| 237 | a zoom to the level a cropper already shows passes and says so | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing a zoom to the level a cropper already shows passes and says so (the cropper reads its zoom through `PrimitiveDefinition.agentReads`; also ui_sdk_core/test/image_cropper_test.dart :: an agent zoom to the level the cropper shows says so for the controller binding) |
| 260 | an app's own action that answers false and changes nothing fails | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-changed-nothing an app's own action that answers false and changes nothing fails |

## agent-command-run

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 12 | an agent runs a command by its label | COVERED | ui_sdk_jaspr/test/choice_popup_browser_test.dart :: an observed command runs only while its result is shown; ui_sdk_flutter/test/command_test.dart :: same |
| 42 | a run names one command, so a list can't reach a marked one | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-command-run a run names one command, so a list can't reach a marked one |

## agent-field-errors

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 12 | a field's errors reach the agent as their text | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-field-errors a field's errors reach the agent as their text (the field is attached with `errors:`, the text a renderer reads from its error part; no renderer passes it yet) |

## agent-file-input

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 19 | an agent removes one file by its name or its item's value | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-file-input an agent removes one file by its name or its item's value (a Dart file's item value is its relative path, so name and value are the same here) |
| 36 | naming no file fails the step and lists the files | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-file-input naming no file fails the step and lists the files |
| 49 | a step's text isn't a file, so setValue and addFiles refuse it | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: a step's text isn't a file, so setValue and addFiles refuse it (lib: observation.dart says it takes files) |

## agent-hidden-items

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 47 | a query doesn't list an item in a hidden part of the page | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: private $kind reads current DOM privacy and item availability |
| 56 | a step doesn't reach an item in a hidden part of the page by its text | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: queries and pending actions follow privacy changes on the rendered ancestor |
| 92 | setValue refuses a disabled option that is hidden %s | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: setValue refuses a disabled option that is hidden (a closed SdkSelect renders none of its options) |
| 131 | a step doesn't open a navigation menu item whose trigger is disabled | COVERED | ui_sdk_jaspr/test/navigation_menu_browser_test.dart :: agent navigation panels follow live trigger order, names and availability |
| 141 | a step doesn't open an accordion section whose trigger is disabled | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: custom Accordion actions resolve live visible trigger labels and availability |

## agent-late-take

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 32 | a step after a change its parent takes late waits for the page to render it | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-late-take a step after a change its parent takes late waits for the page to render it (with a registry `settle` of two frames, as a renderer sets it) |

## agent-later

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 9 | an agent created later finds the components already on the page | COVERED | Dart ObservationRegistry is the page scope; controls attach on mount independent of when a reader queries (core agent_test.dart :: renderer positions preserve registration slots...) |

## agent-look-open

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 48 | a component without an open state isn't opened to look | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-look-open a component without an open state isn't opened to look |
| 59 | a list that stays closed isn't waited on, and is asked once | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-look-open a list that stays closed isn't waited on, and is asked once |
| 70 | a multiple select whose items show only while open takes them by label | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a multiple select whose items show only while open takes them by label |
| 140 | looking at a closed list's items moves no focus${modal ? ", modal" : ""} | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-look-open looking at a closed list's items moves no focus, and its `, modal` variant (the look and the value; focus and `inert` are the renderer's, with no Jaspr test) |
| 166 | looking at a closed list's items leaves focus on the page | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-look-open looking at a closed list's items leaves focus on the page (the look and the value; focus is the renderer's, with no Jaspr test) |

## agent-marks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 76 | without allow, a marked press fails, says what it does and leaves the click to the person | COVERED | ui_sdk_core/test/agent_test.dart :: confirmation expires and a late reply cannot run the action (confirmationRequired without allow) |
| 96 | the snapshot says which component needs a person | COVERED | ui_sdk_core/test/upstream/agent_part2_test.dart :: a confirm mark on a part ... shows in the snapshot; AgentComponent.confirm |
| 112 | with allow, a marked press waits for the answer and carries what it does | COVERED | ui_sdk_core/test/agent_test.dart :: a stage reads after confirmation and revert keeps newer changes |
| 139 | a mark on a region covers every control inside it, for any action | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: marked native controls join observation and honor dynamic privacy and confirmation |
| 156 | through WebMCP, a refusal by registerTools' allow isn't reported as the person's | N/A | WebMCP registerTools' own allow; no Dart counterpart |
| 188 | through WebMCP, registerTools' allow answers for the person | N/A | WebMCP registerTools' own allow; no Dart counterpart |
| 222 | through WebMCP, a call the browser cancels stops waiting and frees the next call | N/A | WebMCP execute's signal; no Dart counterpart (act's cancel is ported below) |
| 269 | aborting act's signal ends a step waiting on allow, skips the rest and frees the next call | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: aborting act's signal ends a step waiting on allow, skips the rest and frees the next call (cancel future; lib: AgentStatus.cancelled, _ask races cancel) |
| 301 | act with a signal that already aborted runs no step | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: act with a signal that already aborted runs no step |
| 315 | aborting a call waiting for its turn settles it at once, and it never runs | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: aborting a call waiting for its turn settles it at once, and it never runs |
| 354 | a call cancelled while it waits for its turn rejects when its input can't be read | N/A | Needs input whose read throws (a BigInt arg JSON can't hold); Dart AgentStep arguments are already-built values, nothing to read lazily |
| 381 | a step nobody answers fails after the timeout, aborts allow's signal and frees the next call | COVERED | ui_sdk_core/test/agent_test.dart :: confirmation expires and a late reply cannot run the action (confirmationTimeout) |
| 430 | a listbox step that picks a marked option among others, or every option, needs a person | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items a listbox step that picks a marked option among others, or every option, needs a person |
| 450 | a listbox step that takes a marked option out, by setValue or clear, needs a person | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items a listbox step that takes a marked option out, by setValue or clear, needs a person |
| 470 | replacing one marked option with another shows both warnings to allow | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items replacing one marked option with another shows both warnings to allow |
| 498 | a tree's setChecked with a marked row needs a person, and refuses a disabled one | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items a tree's setChecked with a marked row needs a person, and refuses a disabled one (the rendered rows include the disabled one, which the page shows) |
| 529 | a toggle group's step reads each toggle's own mark and disabled state | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: custom group observation reads live names and rechecks member availability after approval (disabled); a headless toggle's `confirm`: ui_sdk_core/test/agent_approval_test.dart :: marks on groups and items a single choice asks for the mark of the one it releases; a toggle inside `SdkToggleGroup`: ui_sdk_jaspr/test/agent_unseen_marks_browser_test.dart :: a mark on one toggle of a group counts when it is pressed and released |
| 577 | a marked option that renders only while its select is open needs a person | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items a marked option that renders only while its select is open needs a person (the select is attached the way a renderer binds its trigger, with rendered items only) |
| 639 | a select with items data still reads the mark on an option that renders while it's open | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items a select with items data still reads the mark on an option that renders while it's open |
| 663 | a select whose values are numbers keeps an option's mark and disabled state when it's named by its label | N/A | Dart select values are always String keys (SelectOption.value is a String); a list whose values are numbers can't be built |
| 696 | a combobox's empty-query suggestion still reads the mark on its option, with no items of its own | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items a combobox's empty-query suggestion still reads the mark on its option, with no items of its own |
| 760 | one a query hides isn't chosen, since its marks can't be read | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items one a query hides isn't chosen, since its marks can't be read |
| 775 | a marked one that mounts after the list opens still needs a person | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-confirm on items a marked one that mounts after the list opens still needs a person |
| 790 | a mark the page adds asks again, and a field disabled meanwhile refuses the step | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: marked native controls join observation and honor dynamic privacy and confirmation; ui_sdk_jaspr/test/primitive_browser_test.dart :: individual Toggle observation checks the rendered button again after confirmation |
| 826 | a component inside is left out of the snapshot, and a step that names it is told so | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: queries and pending actions follow privacy changes on the rendered ancestor |
| 840 | its buttons can't be pressed, and its fields aren't kept after they leave | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: queries and pending actions follow privacy changes on the rendered ancestor (buttons); kept-after-leave N/A in Dart |
| 853 | a hidden input is left out too, and isn't kept after it leaves | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a hidden input is left out too, and isn't kept after it leaves |
| 863 | the agent doesn't hear its changes, and the app's observe does | PORTED | ui_sdk_core/test/upstream/agent_marks_test.dart :: data-agent-hidden the agent doesn't hear its changes, and the app's observe does |
| 888 | text inside a marked element doesn't reach the agent | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: private label text never enters live agent control names |
| 906 | the agent sees a value is filled, never what it is, and can still type it | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: native and SDK text editors disclose empty placeholders and redact sensitive fields immediately |
| 923 | a failed action's error stays out of the snapshot and the step | N/A | Dart button actions return bool and an action's thrown error isn't carried into AgentResult or the snapshot, so there is no error text to redact |
| 943 | a password field is secret whatever the case of its type | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a password field is secret whatever the case of its type |
| 951 | observe redacts it too | COVERED | ui_sdk_core/test/observation_test.dart :: staged edits settle once, secrets are redacted, and detach stops reporting |
| 971 | covers the controls in its shadow root | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: shadow roots resolve local labels and honor private host ancestry |
| 990 | development warns about a misspelled mark, and not about an app's own data-agent attribute | PORTED | ui_sdk_jaspr/test/agent_marks_na_gaps_browser_test.dart :: development warns about a misspelled mark, and not about an app's own data-agent attribute (lib: ui_sdk_jaspr observation_names.dart checkAgentMarks, debug-only) |

## agent-security

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 64 | changes nothing for a step allow refused, whatever the action | COVERED | ui_sdk_core/test/agent_test.dart :: snapshots and scoped actions respect disabled state, redaction and veto; ported allow refusal in upstream/agent_part1_test.dart |
| 92 | is out of an agent's reach inside data-agent-hidden | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: queries and pending actions follow privacy changes on the rendered ancestor |
| 118 | takes nothing from an agent inside an inert region, like a person | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: takes nothing from an agent inside an inert region, like a person |
| 145 | takes no method it inherits as an action | N/A | JS prototype inheritance of api methods; Dart actions are explicit agentActions maps |
| 167 | never tells an agent a value it holds inside data-agent-secret | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: private $kind reads current DOM privacy and item availability |
| 200 | the secret check held a value in every component that takes text or a number | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: native and SDK text editors disclose empty placeholders and redact sensitive fields immediately (text/number editors; not every component) |
| 218 | a component hidden with visibility: hidden isn't on the page | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: a component hidden with visibility: hidden isn't on the page |

## agent-server

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 8 | an agent on a server hears no components | COVERED | ui_sdk_jaspr/test/server_listener_test.dart :: server requests do not keep listeners on controllers shared between requests (Jaspr subscribes only in client render) |

## agent-sheet-label

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 83 | an autocomplete open as a sheet keeps its field's name | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: agent-sheet-label an autocomplete open as a sheet keeps its field's name (a combobox whose field is its editor) |
| 95 | a combobox open as a sheet keeps its trigger's name over its search field | PORTED | ui_sdk_jaspr/test/agent_gaps_browser_test.dart :: agent-sheet-label a combobox open as a sheet keeps its trigger's name over its search field |

## agent-sweep

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 90 | no tool reads what is private, and no step or look changes what needs a person | COVERED | Aggregate sweep; Dart equivalents spread over ui_sdk_jaspr/test/observation_browser_test.dart privacy tests and core agent_test.dart redaction/confirmation tests; no single sweep test (partial) |

## agent-toggle-value

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 28 | a switch or checkbox lists no value when it submits the default | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-toggle-value a switch or checkbox lists no value when it submits the default |
| 39 | a checkbox the page gives a value keeps it | PORTED | ui_sdk_core/test/upstream/agent_small_files_test.dart :: agent-toggle-value a checkbox the page gives a value keeps it |

## agent-trigger-order

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 13 | a closed popup lists its triggers in page order, whatever order they bind in | COVERED | ui_sdk_jaspr/test/popup_agent_browser_test.dart :: agent opener checks all attached dialog and popover triggers (page order partial) |

## agent-list-args

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 33 | a set of a list refuses %j and changes nothing | COVERED | ui_sdk_core/test/tree_test.dart :: agent Tree list actions take one key and validate before writing (true, 3, a map and a mixed list are refused before any callback; the "takes a list, not ..." wording: partial) |
| 48 | a set of a list takes one value as a list of one | COVERED | ui_sdk_core/test/tree_test.dart :: agent Tree list actions take one key and validate before writing (setChecked 'readme' checks it) |
| 57 | a set of a list whose option reads text still takes the text | COVERED | ui_sdk_core/test/resizable_test.dart :: agent layouts and panel actions respect disabled handles (setLayout '40, 28, 32' takes the comma-separated text as the layout) |

## agent-one-item-label

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 16 | a tree that shows one item is named by its own label | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: composites follow names on their own roots, including with one item (a one-item SdkTree is found within its root's name and renamed with its aria-label) |
| 32 | an accordion with one section is named by its own label | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: composites follow names on their own roots, including with one item (a one-section SdkAccordion is named by its root) |

## agent-secret-groups

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 82 | an empty replacement never names a held disabled selection | PORTED | ui_sdk_jaspr/test/agent_secret_groups_browser_test.dart :: $kind group an empty replacement never names a held disabled selection (checkbox, toggle and single toggle groups) |
| 93 | a secret replacement rechecks items disabled during authorization | PORTED | ui_sdk_jaspr/test/agent_secret_groups_browser_test.dart :: $kind group a secret replacement rechecks items disabled during authorization (lib: observation.dart says "has a disabled item, so its value can't be replaced") |
| 111 | a non-secret replacement keeps the disabled-release behavior | PORTED | ui_sdk_jaspr/test/agent_secret_groups_browser_test.dart :: $kind group a non-secret replacement keeps the disabled-release behavior (lib: toggle_group.dart and check_control.dart say "\"<label>\" in <name> is disabled now" and "keeps one toggle pressed", through a new AgentRefusalReason hook in observation.dart) |
| 125 | secret replacements reveal no selection when allow returns %s | PORTED | ui_sdk_jaspr/test/agent_secret_groups_browser_test.dart :: $kind group secret replacements reveal no selection when allow returns $allowed |
| 153 | secret groups with enabled items can still replace their selection | PORTED | ui_sdk_jaspr/test/agent_secret_groups_browser_test.dart :: $kind group secret groups with enabled items can still replace their selection |
| 164 | a secret single toggle's empty replacement doesn't reveal whether it holds a value | PORTED | ui_sdk_jaspr/test/agent_secret_groups_browser_test.dart :: a secret single toggle's empty replacement doesn't reveal whether it holds a value |

## agent-section-landmarks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 34 | %s tells two buttons of one name apart | PORTED | ui_sdk_jaspr/test/agent_section_landmarks_browser_test.dart :: $kind tells two buttons of one name apart (a labelled section and a fieldset with a legend) |
| 82 | a legend inside %s names no section | PORTED | ui_sdk_jaspr/test/agent_section_landmarks_browser_test.dart :: a legend inside $mark names no section (data-agent-hidden and data-agent-secret) |
| 96 | a legend names its section without its hidden text | PORTED | ui_sdk_jaspr/test/agent_section_landmarks_browser_test.dart :: a legend names its section without its hidden text |
| 109 | a legend names its section without its secret text | PORTED | ui_sdk_jaspr/test/agent_section_landmarks_browser_test.dart :: a legend names its section without its secret text |
| 122 | a secret element a legend points to names nothing | PORTED | ui_sdk_jaspr/test/agent_section_landmarks_browser_test.dart :: a secret element a legend points to names nothing |
| 137 | an element inside a secret region that a fieldset points to names nothing | PORTED | ui_sdk_jaspr/test/agent_section_landmarks_browser_test.dart :: an element inside a secret region that a fieldset points to names nothing |

## agent-tree-item-names

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 63 | %s %s takes an item's label | PORTED | ui_sdk_jaspr/test/agent_tree_item_names_browser_test.dart :: agent-tree-item-names $kind $action takes an item's label ($value) (tree setExpanded and setChecked, waterfall setExpanded; a label or a list of one) |
| 73 | %s %s refuses a name no item has | PORTED | ui_sdk_jaspr/test/agent_tree_item_names_browser_test.dart :: agent-tree-item-names $kind $action refuses a name no item has (lib: observation.dart names the missing item for setExpanded too) |
| 85 | %s setExpanded refuses an item with no children, as expand does | PORTED | ui_sdk_jaspr/test/agent_tree_item_names_browser_test.dart :: agent-tree-item-names $kind setExpanded refuses an item with no children, as expand does (lib: TreeController.agentRefusal, wired into the Jaspr and Flutter trees and the waterfall) |
| 102 | a set keeps a name it already holds that no item has now | N/A | A TreeController holds only keys its items have: its constructor and setters throw 'Unknown tree value.' and replaceItems drops keys that left, so no tree holds a name no item has |
| 115 | a secret tree's %s answers a name it holds as one it doesn't | N/A | Same as above: a Dart tree never holds a name no item has, so there is no held unknown name for a secret tree to hide |

## agent-waterfall-spans

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 35 | %s with %j fails and changes nothing | PORTED | ui_sdk_jaspr/test/agent_tree_item_names_browser_test.dart :: agent-waterfall-spans $action with $value fails and changes nothing |
| 50 | setValue with a span's label selects it | PORTED | ui_sdk_jaspr/test/agent_tree_item_names_browser_test.dart :: agent-waterfall-spans setValue with a span's label selects it |

## observe

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 101 | reports a person's change with the component's label, the reason and the source | COVERED | ui_sdk_core/test/observation_test.dart :: scoped history folds a continuous key edit and describes its final value (ObservedChange label/reason/source) |
| 119 | reports an agent's change with the source agent and the ref its snapshot uses | COVERED | ui_sdk_core/test/dialog_test.dart :: imperative popup results distinguish agent calls from ambient input; observation_test.dart source undo |
| 139 | reports a controlled component's change when it's asked for, before the owner passes it back | COVERED | ui_sdk_core/test/checkbox_group_primitive_test.dart :: a controlled group waits for its owner and agents set values; partial |
| 148 | leaves out a change the app canceled | COVERED | ui_sdk_core/test/observation_test.dart :: history respects vetoes, replays through the API and drops the redo branch |
| 158 | redacts a password field's value | COVERED | ui_sdk_core/test/observation_test.dart :: staged edits settle once, secrets are redacted, and detach stops reporting |
| 176 | stops when the returned function runs | COVERED | ui_sdk_core/test/observation_test.dart :: staged edits settle once, secrets are redacted, and detach stops reporting |
| 185 | createCommit fires on<Key>Commit with the reason, the event, the source and what else it's given | PORTED | ui_sdk_core/test/upstream/observe_commit_test.dart :: createCommit fires on<Key>Commit with the reason, the event, the source and what else it's given (typed slider onValueCommit: reason, event, source via currentChangeSource, thumb; Dart has no generic createCommit) |
| 201 | reports a key the component commits once per commit, from the value before the interaction | COVERED | ui_sdk_core/test/observation_test.dart :: staged edits settle once, secrets are redacted, and detach stops reporting |
| 227 | with live, reports every step and no commits | COVERED | ui_sdk_core/test/observation_test.dart :: scoped history folds a continuous key edit and describes its final value (live) |
| 241 | reports a committed key set from code as it changes, and the next commit starts from it | PORTED | ui_sdk_core/test/upstream/observe_keys_test.dart (same name) |
| 262 | reports every change to a key the component doesn't commit | PORTED | ui_sdk_core/test/upstream/observe_keys_test.dart (same name) |
| 275 | a slider's drag is one change when it ends, and onValueCommit names its thumb | COVERED | ui_sdk_core/test/slider_primitive_test.dart :: a range slider drags, steps with keys and commits once |
| 301 | agent.subscribe hears the same changes | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: agent.subscribe hears the same changes (ObservationRegistry.subscribe) |
| 312 | agent.subscribe leaves out a change to a hidden component, which observe reports | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: agent.subscribe leaves out a change to a hidden component, which observe reports |
| 328 | agent.subscribe hears a component before its element binds | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: agent.subscribe hears a component before its element binds |
| 338 | agent.subscribe hears a panel open and close while it's hidden | PORTED | ui_sdk_core/test/upstream/infra_na_test.dart :: agent.subscribe hears a panel open and close while it's hidden |

## accessible-name

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 15 | an input with only a title is named by it | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: an input with only a title is named by it |
| 19 | an input's labels join in order | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: an input's labels join in order |
| 27 | aria-labelledby text collapses its whitespace | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: aria-labelledby text collapses its whitespace |
| 35 | an element's content leaves out what's hidden inside it | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: an element's content leaves out what's hidden inside it |
| 51 | a hidden element aria-labelledby points at still names it | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: a hidden element aria-labelledby points at still names it |
| 58 | an icon button is named by its image's alt or its icon's label or title | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: an icon button is named by its image's alt or its icon's label or title |
| 77 | an element inside another's content adds its own label | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: an element inside another's content adds its own label |
| 88 | a field inside its label doesn't repeat in its name | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: a field inside its label doesn't repeat in its name |
| 94 | aria-labelledby inside a shadow root finds its label there | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: shadow roots resolve local labels and honor private host ancestry |
| 102 | an untitled dialog opened from an icon trigger is named by the icon, without a warning | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: a popup with an unnamed trigger can use its hidden panel name (icon trigger naming partial) |
| 131 | asking whether a button its text names has a name reads no labels | N/A | Asserts JS name computation skips reading <label> elements (a DOM query count); Dart names come from the renderer's label resolvers, no such query to count |
| 138 | a button only its label names has a name | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: a button only its label names has a name |
| 145 | children that aren't plain inline read as separate words, inline ones run together | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: children that aren't plain inline read as separate words, inline ones run together |
| 170 | a label of plain text names without reading styles | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: a label of plain text names without reading styles (counts getComputedStyle calls; lib: testing/aria.dart and observation_names.dart read an element's own hidden state only once it has a child element) |
| 178 | a hidden label still gives all its text | PORTED | ui_sdk_jaspr/test/accessible_name_gaps_browser_test.dart :: a hidden label still gives all its text |

## name-check-hidden

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 16 | a part hidden from assistive tech needs no name | PORTED | ui_sdk_jaspr/test/slot_roles_gaps_browser_test.dart :: name-check-hidden a part hidden from assistive tech needs no name (Jaspr `checkName` in lib/src/slot_checks.dart, rule `checkPartName` in core slot_roles.dart; SdkDomPart runs it on triggers) |
| 25 | an unnamed part still warns | PORTED | ui_sdk_jaspr/test/slot_roles_gaps_browser_test.dart :: name-check-hidden an unnamed part still warns |

## slot-role-messages

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 48 | type errors name what a slot leaves out or can't have | N/A | TypeScript type-error message text |

## slot-roles

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 29 | writes the declared role, from state too, over one in attrs | PORTED | ui_sdk_core/test/upstream/slot_roles_test.dart :: writes the declared role, from state too, over one in attrs (`SlotRole`, `slotRoleAttrs`, `checkSlotRole`; Jaspr SdkButton reports an app role over its own via `checkAppAttributes`) |
| 55 | warns once per need a role's slot doesn't meet | PORTED | ui_sdk_core/test/upstream/slot_roles_test.dart :: warns once per need a role's slot doesn't meet (`checkSlotRoles` with upstream's role tables) |
| 87 | warns about keys no keydown handles, on a role the types don't ask for keys | PORTED | ui_sdk_core/test/upstream/slot_roles_test.dart :: warns about keys no keydown handles, on a role the types don't ask for keys |
| 102 | warns when a role picked from state isn't one the slot lists | PORTED | ui_sdk_core/test/upstream/slot_roles_test.dart :: warns when a role picked from state isn't one the slot lists |
| 120 | warns once about ARIA a part's role doesn't take, or a state it renders without | PORTED | ui_sdk_core/test/upstream/slot_roles_test.dart :: warns once about ARIA a part's role doesn't take, or a state it renders without (`ariaProblems`, `checkPartAria`; Jaspr checks app aria-* on SdkButton and rendered ARIA on SdkDomPart) |
| 179 | checks the element can take focus the way the slot says | PORTED | ui_sdk_jaspr/test/slot_roles_gaps_browser_test.dart :: slot-roles checks the element can take focus the way the slot says (SdkDomPart `focus`, `checkElementFocus`; SdkButton checks its own tag) |
| 220 | throws instead of warning when strict, as in tests | PORTED | ui_sdk_core/test/upstream/slot_roles_test.dart :: throws instead of warning when strict, as in tests (`SdkDevtools.strict`) |
| 236 | doesn't ask a part that can't take focus now for a tabindex, like a disabled list's option | PORTED | ui_sdk_jaspr/test/slot_roles_gaps_browser_test.dart :: slot-roles doesn't ask a part that can't take focus now for a tabindex, like a disabled list's option |
| 249 | listbox declares its roles and what they need | COVERED | ui_sdk_core/test/primitive_schema_test.dart :: pinned primitive definitions carry public schemas and bind inherited slot properties (role metadata partial) |
| 258 | every component's slots meet what their roles need | PORTED | ui_sdk_jaspr/test/slot_roles_gaps_browser_test.dart :: slot-roles every component's slots meet what their roles need: <component> (sweeps the rendered ARIA of 23 Jaspr components, open and closed parts, with `checkRenderedRoles`) |

## slot-types

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 8 | slot names are typed, features included | N/A | TypeScript typing |

## part

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 33 | renders of one key share a part, which reads the newest render's props | PORTED | ui_sdk_core/test/upstream/part_test.dart :: renders of one key share a part, which reads the newest render's props |
| 43 | reads with the props they're given, like the ones a framework committed | PORTED | ui_sdk_core/test/upstream/part_test.dart :: reads with the props they're given, like the ones a framework committed |
| 52 | a part's selected keys are empty without selects, and change with the values it selects on | N/A | JS part selects (per-part store subscriptions); Dart slots resolve from the primitive's immutable state |
| 73 | element() finds only an element in the page, by key or not | N/A | part.element() DOM lookup on a JS part; Dart renderers own element binding and core has no element handle |
| 83 | every onProps listener hears each render | COVERED | ui_sdk_core/test/upstream/part_test.dart :: renders of one key share a part, which reads the newest render's props (binding.update per render) |

## part-keys

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 31 | parts valued 1 and 2 are two parts, and a press reads its own part's props | PORTED | ui_sdk_core/test/upstream/part_keys_test.dart :: parts valued 1 and 2 are two parts, and a press reads its own part's props |
| 41 | a value that isn't a string keys its part by its text | PORTED | ui_sdk_core/test/upstream/part_keys_test.dart :: a value that isn't a string keys its part by its text |
| 51 | two elements in the page binding parts of one key warn | N/A | Part elements are bound by the renderer, never by app code: SdkObservationScope.of/SdkPrimitive in ui_sdk_jaspr/lib/src/primitive.dart take the node from the component's own render object (context.slot.target), so one key can't be handed two elements |
| 63 | a framework's ref handing parts of one key two elements in the page warns | N/A | Part elements are bound by the renderer, never by app code: SdkObservationScope.of/SdkPrimitive in ui_sdk_jaspr/lib/src/primitive.dart take the node from the component's own render object (context.slot.target), so one key can't be handed two elements |
| 73 | an element that replaces one that left the page, or parts with no key, don't warn | N/A | Part elements are bound by the renderer, never by app code: SdkObservationScope.of/SdkPrimitive in ui_sdk_jaspr/lib/src/primitive.dart take the node from the component's own render object (context.slot.target), so one key can't be handed two elements |
| 91 | an update that hands a part to another element before that element's next part binds doesn't warn | N/A | Part elements are bound by the renderer, never by app code: SdkObservationScope.of/SdkPrimitive in ui_sdk_jaspr/lib/src/primitive.dart take the node from the component's own render object (context.slot.target), so one key can't be handed two elements |

## part-props-types

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 26 | part props are typed only when named | N/A | TypeScript typing |

## part-shortcut

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 31 | registers nothing while the part has none, so key presses never ask it | PORTED | ui_sdk_core/test/upstream/part_shortcut_test.dart :: registers nothing while the part has none, so key presses never ask it |
| 41 | registers when a render adds one, again when one changes it, and unregisters when one drops it | PORTED | ui_sdk_core/test/upstream/part_shortcut_test.dart :: registers when a render adds one, again when one changes it, and unregisters when one drops it |
| 60 | unregisters when the part unbinds, and stops hearing its renders | PORTED | ui_sdk_core/test/upstream/part_shortcut_test.dart :: unregisters when the part unbinds, and stops hearing its renders |

## primitive-direct

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 41 | render, so the server and every render have them | N/A | JS direct attribute channel and server markup |
| 51 | follow state on an element a framework rendered, without a render | N/A | JS direct attribute channel: Jaspr re-renders a part's attributes from state, there's no framework-rendered element core writes to directly |
| 65 | are removed when the framework wrote them, not core | N/A | JS framework-vs-core attribute ownership |
| 80 | are removed from an element a framework reuses for a part that doesn't have them | N/A | JS element reuse attribute cleanup |
| 103 | are left to elements core renders, like web components, which write every attribute | N/A | Web Components |

## primitive-features

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 38 | a feature's slots read like the primitive's own once it's used | PORTED | ui_sdk_core/test/upstream/primitive_features_test.dart :: a feature's slots read like the primitive's own once it's used |
| 51 | using a feature again extends the api once | PORTED | ui_sdk_core/test/upstream/primitive_features_test.dart :: using a feature again extends the api once |
| 60 | features belong to the instance that used them | PORTED | ui_sdk_core/test/upstream/primitive_features_test.dart :: features belong to the instance that used them |
| 68 | a part whose feature no one used warns in development and renders as a plain element | N/A | In Dart a feature's slots exist only once the feature is applied (PrimitiveFeature); reading an unused feature's slot is a missing-key error in code, not a render-time plain element |

## primitive-props

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 44 | binding and unbinding 100 parts with new keys keeps nothing of them | PORTED | ui_sdk_core/test/upstream/primitive_props_test.dart :: binding and unbinding 100 parts with new keys keeps nothing of them |
| 65 | a part that binds again in the same task, like a moved element, keeps its props and ref | N/A | JS ref rebinding in the same task |
| 78 | an unbound part that still listens, like closed content kept mounted, keeps its props | N/A | JS framework subscription lifecycle |
| 90 | a ref called again after its part was forgotten, like content Suspense showed again, binds with the props it last rendered with | N/A | React Suspense |
| 106 | a part that renders again before it's forgotten and binds after keeps the props it rendered with | N/A | JS ref timing |
| 120 | a part that subscribes again after it was forgotten gets its props back | N/A | JS subscription |
| 131 | a part whose key changes needs a new subscription, so the old key is let go | PORTED | ui_sdk_core/test/upstream/primitive_props_test.dart :: a part whose key changes needs a new subscription, so the old key is let go |
| 138 | a part bound again while it unbinds, like a web component rebinding as its state changes, keeps its element | N/A | Web Components |
| 157 | a part that never binds, like one rendered on the server, keeps its props | N/A | N/A: JS server rendering/hydration |

## store

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 15 | setting a value the state already has reaches no listener | PORTED | ui_sdk_core/test/upstream/store_test.dart :: setting a value the state already has reaches no listener |
| 26 | a selected listener runs only when the key takes or leaves its value | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 39 | a selected listener on an array runs when its value joins or leaves it | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 51 | no value joins or leaves an array unheard, whatever else moves | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 83 | a selected listener on a record runs when its entry is added, removed or changed | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 111 | a new record with the same entries reaches no selected listener | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 128 | entries named like Object's own properties are diffed as entries | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 139 | a selected listener on an array hears its value join when the array was null | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 149 | a selected listener on a record hears its entry added when the record was undefined | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 162 | a selected listener on a value hears it taken from null | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 171 | listeners that skip keys hear a key named like an Object.prototype member | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 182 | a write while a view is read keeps the viewed state out of the store | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 193 | listeners that skip keys miss only changes to those keys | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 207 | listeners that hear every change run before those that skip or select | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 220 | listeners hear whether a change touched only live keys | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 235 | unsubscribing frees every listener | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 296 | changes with state that renders, and not with live keys alone | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 308 | plain objects and arrays with the same values are the same, however deep | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 320 | a list changed in place is never the same as another | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 325 | distinct cyclic objects and arrays compare without overflowing, and still see differences | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |
| 349 | other objects compare by identity | N/A | JS keyed store internals (createStore/select/subscribeSkipping/sameSlotState); the Dart kernel holds one immutable state value with Dart equality (PrimitiveContext.setState/watch) |

## store-fanout

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 13 | a highlight change notifies two items (n=${n}) | N/A | Dart part views carry fresh closures on every resolve (e.g. MenuItemState.highlight/press in ui_sdk_core/lib/src/menu_primitive.dart) and renderers rebuild a primitive's parts from one controller notification; there is no per-part subscription whose notifications could be counted |
| 24 | a checkbox toggle notifies its item and its indicator (n=${n}) | N/A | Dart part views carry fresh closures on every resolve (e.g. MenuItemState.highlight/press in ui_sdk_core/lib/src/menu_primitive.dart) and renderers rebuild a primitive's parts from one controller notification; there is no per-part subscription whose notifications could be counted |
| 75 | a move in a grid notifies the cell it leaves and the one it lands on (n=${n}) | N/A | Dart part views carry fresh closures on every resolve (e.g. MenuItemState.highlight/press in ui_sdk_core/lib/src/menu_primitive.dart) and renderers rebuild a primitive's parts from one controller notification; there is no per-part subscription whose notifications could be counted |
| 83 | a range growing by a row notifies that row and the one that was its bottom edge (n=${n}) | N/A | Dart part views carry fresh closures on every resolve (e.g. MenuItemState.highlight/press in ui_sdk_core/lib/src/menu_primitive.dart) and renderers rebuild a primitive's parts from one controller notification; there is no per-part subscription whose notifications could be counted |
| 92 | a toolbar button rendered as another element notifies only itself (n=${n}) | N/A | Dart part views carry fresh closures on every resolve (e.g. MenuItemState.highlight/press in ui_sdk_core/lib/src/menu_primitive.dart) and renderers rebuild a primitive's parts from one controller notification; there is no per-part subscription whose notifications could be counted |

## store-order

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 39 | an api listener writes before the narrowed parts hear a change | PORTED | ui_sdk_core/test/upstream/store_order_test.dart :: an api listener writes before the narrowed parts hear a change |
| 64 | a component listener that subscribes after a narrowed part still hears first | COVERED | ui_sdk_core/test/upstream/store_order_test.dart (listeners registered on PrimitiveContext run in order; api listener first) |
| 82 | a component listener that subscribes after a part without selects still hears first | COVERED | ui_sdk_core/test/upstream/store_order_test.dart (same mechanism) |
| 91 | a tab panel is exiting by the time any panel hears the switch | COVERED | ui_sdk_core/test/tabs_primitive_test.dart :: controlled tabs wait for their owner, and agents pick by label (exiting panel partial); store_order port covers ordering |

## storage

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 23 | needs an ID | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: needs an ID |
| 27 | keeps, reads and removes a value in localStorage | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: keeps, reads and removes a value in localStorage |
| 38 | localStorage and sessionStorage keep separate values | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: localStorage and sessionStorage keep separate values |
| 46 | storages with the same ID hear each other's writes, and others don't | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: storages with the same ID hear each other's writes, and others don't |
| 65 | hears another tab's write through the storage event | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: hears another tab's write through the storage event |
| 89 | a blocked storage reads null and writes nothing | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: a blocked storage reads null and writes nothing |
| 104 | a full storage reports the write failed | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: a full storage reports the write failed |
| 123 | keeps a value in a cookie, encoded, and removes it | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: keeps a value in a cookie, encoded, and removes it |
| 134 | a storage that was full takes writes again once space frees up, and reads while full | PORTED | ui_sdk_core/test/upstream/storage_test.dart :: a storage that was full takes writes again once space frees up, and reads while full |

## storage-script

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 37 | puts the saved value on the root right before it | PORTED | ui_sdk_jaspr/test/storage_script_na_gaps_browser_test.dart :: puts the saved value on the root right before it (Chrome runs ValueStorage.script) |
| 49 | scripts with the same ID read the storage once and patch their own roots | PORTED | ui_sdk_jaspr/test/storage_script_na_gaps_browser_test.dart :: scripts with the same ID read the storage once and patch their own roots (Chrome runs ValueStorage.script) |
| 83 | leaves the root alone for a value it doesn't allow, or nothing saved | PORTED | ui_sdk_jaspr/test/storage_script_na_gaps_browser_test.dart :: leaves the root alone for a value it doesn't allow, or nothing saved (Chrome runs ValueStorage.script) |
| 100 | reads sessionStorage for a session storage | PORTED | ui_sdk_jaspr/test/storage_script_na_gaps_browser_test.dart :: reads sessionStorage for a session storage (Chrome runs ValueStorage.script) |
| 113 | keeps going when storage is blocked | PORTED | ui_sdk_jaspr/test/storage_script_na_gaps_browser_test.dart :: keeps going when storage is blocked (Chrome runs ValueStorage.script) |
| 136 | only sets data attributes, and can't be closed by its own text | PORTED | ui_sdk_core/test/upstream/storage_script_test.dart :: only sets data attributes, and can't be closed by its own text |
| 149 | a cookie needs no script, since the server renders its value | PORTED | ui_sdk_core/test/upstream/storage_script_test.dart :: a cookie needs no script, since the server renders its value |

## storage-server

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 8 | localStorage and sessionStorage are unavailable on the server | PORTED | ui_sdk_core/test/upstream/storage_server_test.dart :: localStorage and sessionStorage are unavailable on the server |
| 21 | a cookie reads the request's Cookie header on the server | PORTED | ui_sdk_core/test/upstream/storage_server_test.dart :: a cookie reads the request's Cookie header on the server |
| 30 | a cookie without the request's header reads nothing | PORTED | ui_sdk_core/test/upstream/storage_server_test.dart :: a cookie without the request's header reads nothing |

## server-kept-work

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 12 | an instance made on a server attaches no controller | COVERED | ui_sdk_jaspr/test/server_listener_test.dart :: server requests do not keep listeners on controllers shared between requests |
| 20 | an instance made on a server starts nothing whenKept waits on | N/A | whenKept (framework keep/release scheduling) has no Dart counterpart: Dart instances start their work when created; Jaspr server requests attach no listeners (row 12) |
| 37 | checkServer passes tabs in plain Node | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 46 | checkServer passes a checkbox in plain Node | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 52 | checkServer passes a collapsible in plain Node | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |

## server-references

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 19 | an open collapsible's trigger controls its panel in the server's HTML | PORTED | ui_sdk_jaspr/test/server_references_gaps_server_test.dart :: server-references an open collapsible's trigger controls its panel in the server's HTML |
| 31 | an open collapsible without a panel controls nothing once it binds | COVERED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: a collapsible opened after it binds controls its panel once the panel mounts (while no panel is rendered the trigger has no aria-controls; SdkCollapsible always has a panel part) |
| 42 | a collapsible opened after it binds controls its panel once the panel mounts | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: a collapsible opened after it binds controls its panel once the panel mounts |
| 58 | a %s is named by its label in the server's HTML | PORTED | ui_sdk_jaspr/test/server_references_gaps_server_test.dart :: server-references a %s is named by its label in the server's HTML |
| 76 | a %s without a label points at none once it binds | PORTED | ui_sdk_jaspr/test/server_references_gaps_server_test.dart :: server-references a %s without a label points at none |
| 93 | a timeline item is named by its title in the server's HTML | PORTED | ui_sdk_jaspr/test/server_references_gaps_server_test.dart :: server-references a timeline item is named by its title in the server's HTML |
| 105 | a timeline item without a title points at none once it binds | N/A | TimelineItem.title is required, so SdkTimeline always renders the title its item points at, and the timeline primitive writes no ARIA references (TimelineItemState has none): an authored item names itself |
| 121 | a command's search field controls its list in the server's HTML | PORTED | ui_sdk_jaspr/test/server_references_gaps_server_test.dart :: server-references a command's search field controls its list in the server's HTML |
| 129 | a command's search field controls its list once it binds | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: a command's search field controls its list once it binds |
| 138 | a command without a list controls nothing once it binds | N/A | SdkCommand always renders its list beside its search field, and no renderer binds the command primitive's input part on its own, so a Dart command has no search field without a list |

## server-references-everywhere

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 117 | $name: every reference names an element | PORTED | ui_sdk_jaspr/test/server_references_gaps_server_test.dart :: $name: every reference names an element (progress, meter, timeline, collapsible, checkbox, listbox, input, slider) |
| 124 | no part is named or described by a part that was left out | PORTED | ui_sdk_jaspr/test/server_references_gaps_server_test.dart :: no part is named or described by a part that was left out |

## debug-production

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 6 | in a production build, a button's debug logs nothing | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: in a production build, a button's debug logs nothing |

## dev

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 27 | hears instances and every change, with its reason and source | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook hears instances and every change, with its reason and source |
| 56 | hears a commit, with its reason and source | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook hears a commit, with its reason and source |
| 75 | hears a button's action going pending and failing, which no one can refuse | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook hears a button's action going pending and failing, which no one can refuse |
| 101 | details.event.preventDefault() in a change callback warns once that the change went on | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook details.event.preventDefault() in a change callback warns once that the change went on |
| 124 | details.cancel() with the event's preventDefault() doesn't warn | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook details.cancel() with the event's preventDefault() doesn't warn |
| 141 | the console view lists changes by component | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook the console view lists changes by component |
| 147 | a controlled value the owner never passes back warns once, naming the instance | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook a controlled value the owner never passes back warns once, naming the instance |
| 159 | a controlled value passed back after a slow navigation doesn't warn | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook a controlled value passed back after a slow navigation doesn't warn |
| 170 | a controlled value passed back doesn't warn | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook a controlled value passed back doesn't warn |
| 180 | a controlled value passed back and changed again before the check doesn't warn | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: devtools hook a controlled value passed back and changed again before the check doesn't warn |
| 195 | a slot no one defined warns once for its primitive, however often its parts read it | N/A | JS parts read slots by string name at runtime; Dart parts are typed PrimitiveSlot fields, so reading an undefined slot is a compile error |

## dev-events

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 6 | checks link-press, collapse, timeout and resize against the vocabulary | PORTED | ui_sdk_jaspr/test/infra_na_gaps_browser_test.dart :: dev-events checks link-press, collapse, timeout and resize against the vocabulary |
| 27 | admits a window blur that is a plain Event, as Chrome sends it | PORTED | ui_sdk_jaspr/test/infra_na_gaps_browser_test.dart :: dev-events admits a window blur that is a plain Event, as Chrome sends it |

## production

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 21 | have no devtools hook, console view or warnings | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: production builds have no devtools hook, console view or warnings (release simulated by SdkDevtools.debugBuildOverride = false; release builds strip asserts) |
| 27 | development builds have them | PORTED | ui_sdk_core/test/upstream/dev_na_test.dart :: production builds development builds have them |

## testing-kit

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 18 | tabs move with the arrow keys, as a person's keyboard changes | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: tabs move with the arrow keys, as a person's keyboard changes |
| 46 | a click selects with the mouse as its source | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: a click selects with the mouse as its source |
| 61 | Enter on a button clicks it with the keyboard as its source | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: Enter on a button clicks it with the keyboard as its source |
| 75 | Tab from elsewhere in the page goes into the markup | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: Tab from elsewhere in the page goes into the markup |
| 99 | a playlist reorders from the keyboard and announces it | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: a playlist reorders from the keyboard and announces it |
| 120 | a playlist reorders by a drag past the threshold | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: a playlist reorders by a drag past the threshold |
| 140 | tabs render on a server from state alone | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 147 | checkServer names a part whose attributes read the clock or an option | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 165 | checkServer fails a primitive whose state starts from randomness or the window | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 190 | tabs follow the reading direction | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: tabs follow the reading direction |
| 197 | a horizontal playlist follows the reading direction | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: a horizontal playlist follows the reading direction |
| 204 | checkDirection fails when arrows ignore the direction | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: checkDirection fails when arrows ignore the direction |
| 230 | a slider and a dialog render on a server from state alone | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 248 | an open dialog is named on the server | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 259 | a menu renders on a server from state alone | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 266 | a slider follows the reading direction | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: a slider follows the reading direction |
| 274 | a dialog with no title is named by its trigger once mounted, and points at no title | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |
| 314 | a mount that throws leaves no markup and gives announcements back to the page | PORTED | ui_sdk_core/test/upstream/testing_kit_test.dart :: a mount that throws leaves no markup and gives announcements back to the page |
| 325 | unmount runs every step when a cleanup throws, once | PORTED | ui_sdk_core/test/upstream/testing_kit_test.dart :: unmount runs every step when a cleanup throws, once |
| 351 | checkDirection puts the page's direction back when mounting throws | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: checkDirection puts the page's direction back when mounting throws |
| 358 | checks of the reading direction at once each get the page to themselves | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: checks of the reading direction at once each get the page to themselves |
| 371 | a toolbar follows the reading direction, though its tab stop is a generated id | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: a toolbar follows the reading direction, though its tab stop is a generated id |
| 379 | checkDirection compares values named left and right as they are | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: checkDirection compares values named left and right as they are |
| 410 | checkServer fails a primitive whose state reads the clock with new Date, randomness from crypto or the location | N/A | checkServer is a JS testing-kit helper that mounts a core primitive with no DOM, clock or randomness; Dart core primitives are pure Dart and cannot reach a DOM, and Jaspr server rendering is tested by *_server_test.dart files |

## testing-settle

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 4 | settle waits for a frame scheduled after an event | PORTED | ui_sdk_jaspr/test/testing_kit_browser_test.dart :: settle waits for a frame scheduled after an event |

## leaks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 30 | leaves nothing running after it unmounts | COVERED | ui_sdk_core/test/primitive_test.dart :: typed custom slots share one API and dispose resources in reverse order; ui_sdk_core/test/upstream/primitive_props_test.dart |

## destroy

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 15 | destroy() runs each onDestroy cleanup once, however often it's called | PORTED | ui_sdk_core/test/upstream/destroy_test.dart :: destroy() runs each onDestroy cleanup once, however often it's called |
| 32 | destroy() stops what whenKept started for an instance no framework releases | N/A | whenKept (work deferred until a framework keeps an instance) has no Dart counterpart; Dart dispose() runs every onDispose cleanup (destroy_test.dart) |
| 49 | a destroyed instance never takes its controller back | PORTED | ui_sdk_core/test/upstream/destroy_test.dart :: a destroyed instance never takes its controller back |
| 69 | an instance made while another is made has a lifecycle of its own, kept with the outer one | N/A | JS tracks the instance being created in a module-level stack so a nested create attaches its lifecycle to the outer one; Dart instances are created by explicit .create() with no ambient current instance |
| 114 | whenKept outside an instance's setup starts nothing and warns | N/A | whenKept and its ambient current-instance check have no Dart counterpart |

## follow-after-destroy

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 6 | a destroyed instance keeps what its framework last delivered, without asking again | PORTED | ui_sdk_core/test/upstream/follow_after_destroy_test.dart :: a destroyed instance keeps what its framework last delivered, without asking again |

## follow-sync-copy

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 4 | a followed option that sync copies, read by a listener that writes, settles | PORTED | ui_sdk_core/test/upstream/follow_sync_copy_test.dart :: a followed option that sync copies, read by a listener that writes, settles (Dart runs `sync` once per `updateOptions`, not on every read, so the copy can't loop) |

## after-mount

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 53 | names values for every option and prop it doesn't skip | N/A | JS meta-test that the after-mount case table supplies a value for every schema option; it checks the upstream test fixtures, not library behavior |

## asleep

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 36 | binds only `asleep` until an event reaches a part, which wakes it first | N/A | JS lazy instances that bind only an `asleep` handler and wake on the first event or api read; Dart primitives are created awake on mount and have no asleep state |
| 47 | wakes when its api is read, or options arrive that need it awake | N/A | JS lazy instances that bind only an `asleep` handler and wake on the first event or api read; Dart primitives are created awake on mount and have no asleep state |
| 55 | a part made while asleep reads the api once it wakes | N/A | JS lazy instances that bind only an `asleep` handler and wake on the first event or api read; Dart primitives are created awake on mount and have no asleep state |
| 64 | gives a part swept while it slept the api it woke with | N/A | JS lazy instances that bind only an `asleep` handler and wake on the first event or api read; Dart primitives are created awake on mount and have no asleep state |
| 77 | never sleeps with options that need it awake | N/A | JS lazy instances that bind only an `asleep` handler and wake on the first event or api read; Dart primitives are created awake on mount and have no asleep state |

## building-blocks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 214 | before items bind, one item claims the stop, so server markup has one | COVERED | ui_sdk_core/test/upstream/roving_test.dart :: the first enabled toolbar item claims it, whatever the part (another agent's port); server stop: ui_sdk_jaspr/test/toolbar_primitive_server_test.dart |
| 229 | once items bind, the stop goes to the preferred item, and follows focus | COVERED | ui_sdk_core/test/upstream/roving_test.dart :: a remembered item keeps it while it can take focus |
| 245 | items that can't take focus are skipped, and joining or leaving is reported | COVERED | ui_sdk_core/test/upstream/roving_test.dart :: a group where every item is disabled keeps a focusable one, unless none can take focus (join/leave reporting partial) |
| 259 | horizontal groups swap Left and Right right to left | COVERED | ui_sdk_core/test/upstream/roving_test.dart :: right to left, the arrows swap |
| 276 | both orientations use every arrow, with Left and Right swapped right to left | COVERED | ui_sdk_core/test/upstream/roving_test.dart :: right to left, the arrows swap (both orientations partial) |
| 301 | a custom move serves any shape, like a grid | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus a custom move serves any shape, like a grid |
| 312 | a move to an item that isn't rendered yet focuses it once it binds | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus a move to an item that isn't rendered yet focuses it once it binds |
| 332 | focus follows an item to its new element, like a card an undo moves to another list | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart / ui_sdk_core/test/transfer_test.dart (focus follows moved card) partial |
| 349 | an item that renders again doesn't take focus it didn't have | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus an item that renders again doesn't take focus it didn't have |
| 368 | a move to an item that can't take focus yet focuses it once it can | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus a move to an item that can't take focus yet focuses it once it can (RovingFocus.check re-reads after a render) |
| 385 | a pending move doesn't take focus that went elsewhere meanwhile | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus a pending move doesn't take focus that went elsewhere meanwhile (RovingFocus.activeElement) |
| 399 | a move to an item that never renders gives the stop back to the group's rules | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus a move to an item that never renders gives the stop back to the group's rules |
| 411 | focus on an item that isn't rendered yet waits for it | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus focus on an item that isn't rendered yet waits for it |
| 420 | remember moves the stop to an item whose focus went elsewhere | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus remember moves the stop to an item whose focus went elsewhere |
| 432 | Shift is reported, so a list can extend its selection | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createRovingFocus Shift is reported, so a list can extend its selection |
| 460 | choose, toggle and select all | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createSelection choose, toggle and select all |
| 477 | ranges start at the anchor, keep its base, skip disabled items and can shrink | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createSelection ranges start at the anchor, keep its base, skip disabled items and can shrink |
| 489 | a controlled value that comes back in another order keeps the anchor | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createSelection a controlled value that comes back in another order keeps the anchor |
| 513 | a value from outside starts ranges over, and a refused change moves no anchor | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createSelection a value from outside starts ranges over, and a refused change moves no anchor |
| 527 | single mode chooses, and toggling the selected item clears it | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createSelection single mode chooses, and toggling the selected item clears it |
| 540 | focus that leaves with its part goes to the fallback | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createFocusRecovery focus that leaves with its part goes to the fallback |
| 552 | focus that moved elsewhere first stays there | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createFocusRecovery focus that moved elsewhere first stays there |
| 582 | a part bound again with focus inside keeps focus | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createFocusRecovery a part bound again with focus inside keeps focus, after a fix in focus_recovery.dart |
| 589 | a part bound again with focus inside sends focus to the fallback when it leaves | PORTED | ui_sdk_core/test/upstream/building_blocks_test.dart :: createFocusRecovery a part bound again with focus inside sends focus to the fallback when it leaves |
| 571 | a closing panel settles, and an exiting one reports when its exit ends | COVERED | ui_sdk_core/test/collapsible_test.dart :: custom slots keep the closing panel present until exit completes; ui_sdk_core/test/accordion_primitive_test.dart :: keyed slots share selection and retain only mounted exiting panels |
| 621 | an exited element keeps its ending style until the framework unmounts it | PORTED | ui_sdk_jaspr/test/presence_gaps_browser_test.dart :: an exited element keeps its ending style until the framework unmounts it |
| 636 | an element still mounted after its exit loses its ending style and inert | PORTED | ui_sdk_jaspr/test/presence_gaps_browser_test.dart :: an element still mounted after its exit loses its ending style and inert |
| 648 | a scroll-driven animation inside doesn't hold the exit | PORTED | ui_sdk_jaspr/test/presence_gaps_browser_test.dart :: a scroll-driven animation inside doesn't hold the exit |
| 697 | an animation already running inside doesn't hold the exit | COVERED | ui_sdk_jaspr/test/presence_gaps_browser_test.dart :: an animation already running inside doesn't hold the exit |
| 721 | a paused animation inside doesn't hold the exit | COVERED | ui_sdk_jaspr/test/presence_gaps_browser_test.dart :: a paused animation inside doesn't hold the exit |
| 742 | a script animation the close starts with its start time set to now holds the exit | COVERED | ui_sdk_jaspr/test/presence_gaps_browser_test.dart :: a script animation the close starts with its start time set to now holds the exit |
| 780 | an enter animation already playing when the starting style ends holds done until it finishes | COVERED | ui_sdk_jaspr/test/presence_gaps_browser_test.dart :: an enter animation already playing when the starting style ends holds done until it finishes |
| 666 | an inert its owner writes during the exit stays, and one it had before comes back | COVERED | docs/upstream-review 0c63e51: Jaspr modal isolation preserves page-written inert (ui_sdk_jaspr/test/dialog_browser_test.dart) partial |
| 689 | attributes, state and presence, the way adapters read them | N/A | JS partAttrs/partState/partPresent read an untyped part's attribute map; Dart core parts resolve to typed state records via PrimitiveSlot.resolve and carry no attributes (renderers write data-slot/role), so there is no attribute map to read (uncertain: typed state reading is exercised in listbox_primitive_test.dart) |
| 704 | tags Intl rejects become ones it accepts | N/A | JS toLocale normalizes POSIX tags for Intl.Locale, which rejects them; Dart's intl accepts both forms through Intl.canonicalizedLocale/verifiedLocale, and there is no toLocale export |
| 718 | reads text through a live region, politely unless asked to interrupt | COVERED | ui_sdk_jaspr/test/announce_browser_test.dart :: live regions repeat and replace messages independently per document and priority |

## canvas-blocks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 53 | picks the wedge a stroke points into, clockwise from the top | COVERED | ui_sdk_core/test/gesture_test.dart :: stroke sectors wrap clockwise, rotate and share a radial dead zone |
| 60 | points nowhere inside the dead zone | COVERED | ui_sdk_core/test/gesture_test.dart :: stroke sectors wrap clockwise, rotate and share a radial dead zone |
| 127 | converts screen points to canvas points and back | COVERED | ui_sdk_core/test/canvas_viewport_test.dart :: zoom keeps the pointer over its canvas point as the surface moves |
| 142 | zooms around a point, keeping the canvas under it still, within bounds | COVERED | ui_sdk_core/test/canvas_viewport_test.dart :: zoom keeps the pointer over its canvas point as the surface moves |
| 151 | fits a box, and reveals one with the least pan | COVERED | ui_sdk_core/test/canvas_viewport_test.dart :: fit and reveal honor uniform and asymmetric screen-space padding |
| 166 | the wheel pans, and with Ctrl it zooms at the pointer | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart :: wheel and keyboard transform the world without remounting its child |
| 190 | +, - and 0 zoom from the keyboard | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart :: wheel and keyboard transform the world without remounting its child |
| 203 | style is one transform for the world | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart :: wheel and keyboard transform the world without remounting its child |
| 240 | rests the surface far from its origin, with the world offset to match, until it's unbound | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart :: native scroll reveals a canvas item and resets the pane (rtl=$rtl) |
| 262 | a scroll the browser makes, like to a find in page match, becomes a pan, and the surface goes back to rest | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart :: native scroll reveals a canvas item and resets the pane (rtl=$rtl) |
| 277 | reports a pan as find-in-page, or as focus-in when focus moved into the pane | PORTED | ui_sdk_jaspr/test/canvas_viewport_gaps_browser_test.dart :: reports a pan as find-in-page, or as focus-in when focus moved into the pane |
| 318 | a pane bound while hidden rests once it shows, and a lost rest doesn't pan | PORTED | ui_sdk_jaspr/test/canvas_viewport_gaps_browser_test.dart :: a pane bound while hidden rests once it shows, and a lost rest doesn't pan |
| 366 | right to left, the pane rests on the negative side, and the world follows | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart :: native scroll reveals a canvas item and resets the pane (rtl=$rtl) |
| 400 | unbinding before the next frame leaves the pane unbound | PORTED | ui_sdk_jaspr/test/canvas_viewport_gaps_browser_test.dart :: unbinding before the next frame leaves the pane unbound (findable turned off) |
| 414 | a scroll clamped because the spacer went missing puts it back without panning | PORTED | ui_sdk_jaspr/test/canvas_viewport_gaps_browser_test.dart :: a scroll clamped because the spacer went missing puts it back without panning |
| 434 | the keyboard starts from a port, arrows go to the nearest target that way, Enter connects | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: the keyboard starts from a port, arrows go to the nearest target that way, Enter connects |
| 465 | Escape lets go without connecting, and role marks each port | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: Escape lets go without connecting, and role marks each port |
| 482 | a port no target can take doesn't start | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: a port no target can take doesn't start |
| 521 | shows an option without choosing it, and Enter keeps it | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: shows an option without choosing it, and Enter keeps it |
| 537 | Escape puts the page back; the chosen and disabled options preview as nothing | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: Escape puts the page back; the chosen and disabled options preview as nothing |
| 661 | a rectangle selects every card it touches, once, when the pointer lifts | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: a rectangle selects every card it touches, once, when the pointer lifts |
| 686 | Shift adds to the selection, and cards that can't be selected are skipped | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: Shift adds to the selection, and cards that can't be selected are skipped |
| 699 | Escape lets go without selecting, and keeps the press from anything around it | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: Escape lets go without selecting, and keeps the press from anything around it |
| 721 | a second finger pressing the surface mid-rectangle leaves it to the first finger | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: a second finger pressing the surface mid-rectangle leaves it to the first finger |
| 750 | a press that doesn't move past the threshold selects nothing | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: a press that doesn't move past the threshold selects nothing |
| 761 | joins declarations into a style attribute, skipping empty ones | N/A | css() joins a JS style object into a CSS string; Jaspr renderers pass typed Styles/maps to the VDOM and never build a style string |
| 770 | records changes with their source, seeks back and forth, and undoes only the agent's | COVERED | ui_sdk_core/test/observation_test.dart :: source undo preserves a later human edit and seek skips reverted entries |
| 814 | a drag that commits is one entry, and every step without coalescing | COVERED | ui_sdk_core/test/observation_test.dart :: scoped history folds a continuous key edit and describes its final value |
| 841 | a change made from the past drops the future | COVERED | ui_sdk_core/test/observation_test.dart :: history respects vetoes, replays through the API and drops the redo branch |
| 855 | keeps a person's changes made while an undo waits for permission | COVERED | ui_sdk_core/test/observation_test.dart :: source undo preserves a later human edit and seek skips reverted entries (permission wait: see upstream/history_live_test.dart) |
| 897 | a refused restore leaves its entries applied and resolves with what stayed | COVERED | ui_sdk_core/test/observation_test.dart :: history respects vetoes, replays through the API and drops the redo branch |
| 916 | a seek puts back the controls still on the page and resolves with the ones that left | COVERED | ui_sdk_core/test/agent_test.dart :: a stage restores repeated edits in reverse and reports detached controls |
| 934 | a password's change is marked redacted, and seeking or undoing leaves it and reports it | COVERED | ui_sdk_core/test/observation_test.dart :: staged edits settle once, secrets are redacted, and detach stops reporting |
| 963 | revert leaves a filled password field as staged and resolves with it | COVERED | ui_sdk_core/test/agent_test.dart :: a stage reads after confirmation and revert keeps newer changes (password staged partial) |
| 981 | finds a control by ref past the snapshot's limit | PORTED | ui_sdk_core/test/upstream/canvas_blocks_test.dart :: finds a control by ref past the snapshot's limit |
| 993 | puts values on through the bridge and reverts them | N/A | window bridge object that JS adapters call to write values; Dart has no global window bridge |

## editor-blocks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 78 | overlapping spans share their track's width, and touching ones don't overlap | COVERED | ui_sdk_core/test/spans_test.dart :: tracks stack connected overlaps, reuse lanes and keep input order on ties |
| 160 | arrows move a span a step, Shift moves its end, across moves its day, each in one change | COVERED | ui_sdk_core/test/span_controller_test.dart :: keyboard respects RTL track order, resizes fixed edges and labels a cancellation |
| 185 | a span can't overlap another when overlap is off | COVERED | ui_sdk_core/test/spans_test.dart :: availability ignores the original, other tracks and touching endpoints |
| 204 | a drag moves a span across days in a draft, and only the drop commits | COVERED | ui_sdk_jaspr/test/spans_browser_test.dart (drag draft/drop) partial |
| 233 | a drop keeps the spans the owner changed during the drag, and a deleted span ends it | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: createSpans a drop keeps the spans the owner changed during the drag, and a deleted span ends it |
| 270 | a span the owner puts where a drag would drop ends the drag when overlap is off | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: createSpans a span the owner puts where a drag would drop ends the drag when overlap is off |
| 296 | a drag on an edge resizes, and Escape puts it back | COVERED | ui_sdk_core/test/span_controller_test.dart :: keyboard respects RTL track order, resizes fixed edges and labels a cancellation (Escape partial) |
| 328 | a drag on an empty track draws a span, and a click makes one of the default size | COVERED | ui_sdk_core/test/span_controller_test.dart :: drawing uses outer grid edges and a click uses its own duration |
| 367 | a press on a span that bubbles to its track still moves the span | PORTED | ui_sdk_jaspr/test/spans_gaps_browser_test.dart :: a press on a span that bubbles to its track still moves the span |
| 391 | a press the browser takes over for a scroll makes no span | PORTED | ui_sdk_jaspr/test/spans_gaps_browser_test.dart :: a press the browser takes over for a scroll makes no span |
| 418 | a press on a span the browser takes over says nothing and changes nothing | PORTED | ui_sdk_jaspr/test/spans_gaps_browser_test.dart :: a press on a span the browser takes over says nothing and changes nothing |
| 437 | spanStyle places a span along its track and in its lane | N/A | spanStyle returns a JS inline-style object for a framework to spread; the Dart timeline span geometry is computed in core and rendered as Jaspr typed styles |
| 491 | arrows on a handle move its edges, within the minimum size, one change each | COVERED | ui_sdk_core/test/resize_test.dart :: edge size keys use limits, preserve anchors and respect shortcuts |
| 525 | the box's own move ignores presses and keys from the handles inside it | PORTED | ui_sdk_jaspr/test/resize_gaps_browser_test.dart :: the box's own move ignores presses and keys from the handles inside it |
| 548 | a box stays inside its bounds, moved or resized | COVERED | ui_sdk_core/test/resize_test.dart :: Shift drawing uses the longer side, fits bounds and honors disabled keys |
| 567 | a ratio holds on corners and edges, and an edge grows about the middle | COVERED | ui_sdk_core/test/resize_test.dart :: an aspect-locked edge grows about its center within the bounds |
| 594 | a press on a handle that bubbles to its box still resizes from the handle | PORTED | ui_sdk_jaspr/test/resize_gaps_browser_test.dart :: a press on a handle that bubbles to its box still resizes from the handle |
| 617 | a drag resizes in a draft as custom properties, Escape puts it back, and the drop commits once | COVERED | ui_sdk_core/test/resize_test.dart :: snapped preview clears before one rounded, vetoable commit |
| 668 | a second finger pressing another box mid-drag leaves both boxes to the first finger | PORTED | ui_sdk_jaspr/test/resize_gaps_browser_test.dart :: a second finger pressing another box mid-drag leaves both boxes to the first finger |
| 713 | Shift on a corner drag keeps the box's ratio, and handles carry their cursor | COVERED | ui_sdk_core/test/resize_test.dart :: Shift drawing uses the longer side, fits bounds and honors disabled keys (cursor partial) |
| 780 | Shift with the arrows grows the range from the active cell, which keeps focus | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: Shift with the arrows grows the range from the active cell, which keeps focus |
| 800 | an arrow alone moves the active cell and drops the range, and Escape drops it too | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: an arrow alone moves the active cell and drops the range, and Escape drops it too |
| 816 | Space with Shift takes rows, with Control columns, and Control+A every cell | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: Space with Shift takes rows, with Control columns, and Control+A every cell |
| 830 | Control+A announces every cell when the range is controlled | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: Control+A announces every cell when the range is controlled |
| 863 | cells say whether they're selected and which sides of the range they sit on | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: cells say whether they're selected and which sides of the range they sit on |
| 890 | a drag paints the range to the cell under the pointer, and Shift with a press stretches it | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: a drag paints the range to the cell under the pointer, and Shift with a press stretches it |
| 927 | a drag paints from a press inside a cell, when the event's currentTarget is the document | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: a drag paints from a press inside a cell, when the event's currentTarget is the document (pure form: the press names its cell; an unjoined element under the pointer is skipped) |
| 953 | a range reads as tab-separated text, which reads back as cells | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: a range reads as tab-separated text, which reads back as cells |
| 1027 | a slow swipe past half the actions opens them, and short of half snaps back | COVERED | ui_sdk_core/test/swipe_actions_test.dart :: vertical movement stays a scroll, a short flick opens and a late release uses distance |
| 1043 | a swipe moves the row in a live draft, and a flick decides whichever way it went | COVERED | ui_sdk_core/test/swipe_actions_test.dart :: vertical movement stays a scroll, a short flick opens and a late release uses distance |
| 1072 | a second finger pressing another row mid-swipe leaves the first row to the first finger | PORTED | ui_sdk_jaspr/test/swipe_actions_gaps_browser_test.dart :: a second finger pressing another row mid-swipe leaves the first row to the first finger |
| 1107 | a second finger outside an open row leaves the first finger's swipe of it where it is | PORTED | ui_sdk_jaspr/test/swipe_actions_gaps_browser_test.dart :: a second finger outside an open row leaves the first finger's swipe of it where it is |
| 1136 | a swipe cut short by its component going away puts the row back | PORTED | ui_sdk_core/test/upstream/editor_blocks_test.dart :: createSwipeActions a swipe cut short by its component going away puts the row back |
| 1150 | a long swipe runs the first action, and only then | COVERED | ui_sdk_core/test/swipe_actions_test.dart :: full swipes respect direction, cancellation, disabled rows and the action result |
| 1158 | Left and Right open the actions and move through them, and Escape closes them | COVERED | ui_sdk_core/test/swipe_actions_test.dart :: keyboard opens one row, walks its actions in RTL, and returns focus to the row |
| 1195 | a press anywhere but the open row closes it | PORTED | ui_sdk_jaspr/test/swipe_actions_gaps_browser_test.dart :: a press anywhere but the open row closes it |
| 1207 | a row disabled mid-swipe neither opens nor runs its full-swipe action on release | COVERED | ui_sdk_core/test/swipe_actions_test.dart :: full swipes respect direction, cancellation, disabled rows and the action result |

## experiment-blocks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 45 | goes to the nearest box straight ahead | PORTED | ui_sdk_core/test/upstream/experiment_blocks_test.dart :: nearestInDirection goes to the nearest box straight ahead |
| 50 | prefers the cone ahead over a closer box off to the side | PORTED | ui_sdk_core/test/upstream/experiment_blocks_test.dart :: nearestInDirection prefers the cone ahead over a closer box off to the side |
| 64 | returns undefined when nothing lies that way | PORTED | ui_sdk_core/test/upstream/experiment_blocks_test.dart :: nearestInDirection returns undefined when nothing lies that way |
| 157 | arrows go to the nearest card on screen | PORTED | ui_sdk_core/test/upstream/experiment_blocks_test.dart :: spatialMove and createMove arrows go to the nearest card on screen |
| 173 | Alt with an arrow nudges the card a step, Shift a large step, in one change each | COVERED | ui_sdk_core/test/move_test.dart :: keyboard nudges respect vetoes and negative grid ties match the web |
| 196 | moveBy moves a group and reports imperative | PORTED | ui_sdk_core/test/upstream/experiment_blocks_test.dart :: spatialMove and createMove moveBy moves a group and reports imperative |
| 207 | a drag follows the pointer from the press, threshold included, and commits once | COVERED | ui_sdk_core/test/move_test.dart :: a scaled group drag previews guides and commits once after its draft ends |
| 225 | a second finger pressing another card mid-drag leaves the first card following the first finger | PORTED | ui_sdk_jaspr/test/move_gaps_browser_test.dart :: a second finger pressing another card mid-drag leaves the first card following the first finger |
| 255 | a second finger landing before the first has moved past the threshold leaves the card to the first finger | PORTED | ui_sdk_jaspr/test/move_gaps_browser_test.dart :: a second finger landing before the first has moved past the threshold leaves the card to the first finger |
| 280 | style gives dragged items their offset | N/A | style() returns a JS inline-style object for a framework to spread; Dart renderers apply drag offsets as typed styles |
| 293 | calls the option with change details, and reports a cancel | COVERED | ui_sdk_core/test/collapsible_test.dart :: change details preserve controller events, cancellation, and source (createChange equivalent ValueChange) |
| 315 | Escape and an outside press ask the topmost layer to close | PORTED | ui_sdk_core/test/upstream/experiment_blocks_test.dart :: bindLayer Escape and an outside press ask the topmost layer to close (core LayerStack; renderers do not forward page events to it yet) |
| 337 | a modal layer swallows the click of the press that closed it, even as the last layer | PORTED | ui_sdk_core/test/upstream/experiment_blocks_test.dart :: bindLayer a modal layer swallows the click of the press that closed it, even as the last layer (core LayerStack; renderers do not swallow the click yet) |
| 383 | a layer in an iframe hears Escape and outside presses there | PORTED | ui_sdk_jaspr/test/layer_gaps_browser_test.dart :: a layer in an iframe hears Escape and outside presses there (new Jaspr bindLayerElement, listening on the element's own document and window) |
| 427 | reports the value before, scopes to an element, and finds a component's element | N/A | elementOf/observe are JS DOM-registry helpers keyed by component refs; Dart has no ref-string element registry |
| 458 | a flick has velocity, a stop before release has none | COVERED | ui_sdk_core/test/pointer_velocity_test.dart :: release speed follows an accelerating flick at different sample rates |
| 466 | a throw lands further the faster it goes, and a spring settles at its target | COVERED | ui_sdk_core/test/gesture_test.dart :: projection preserves direction and snap selection can limit a fling to the next stop (spring settle partial) |

## rebuilt-blocks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 105 | renders only the rows in view and the overscan, in a box as tall as every row | COVERED | ui_sdk_core/test/virtualizer_test.dart :: batched measurements shift only later rows without re-estimating |
| 125 | items keeps its identity until something changes, and subscribers hear changes | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createVirtualizer items keeps its identity until something changes, and subscribers hear changes |
| 139 | a measured row moves every row after it, and keeps its size by key | COVERED | ui_sdk_core/test/virtualizer_test.dart :: measurements follow keys, focus can stay mounted and pagination fires once per count |
| 162 | keep renders a row out of view, and scrollToIndex brings one in | COVERED | ui_sdk_core/test/virtualizer_test.dart :: measurements follow keys, focus can stay mounted and pagination fires once per count |
| 178 | scrollToIndex puts a row below scrollMargin, as under a sticky header | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createVirtualizer scrollToIndex puts a row below scrollMargin, as under a sticky header |
| 195 | onEnd asks for more once per count as the end comes near | COVERED | ui_sdk_core/test/virtualizer_test.dart :: measurements follow keys, focus can stay mounted and pagination fires once per count |
| 245 | the first cell has the tab stop, then arrows, Home, End and pages move it | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createGridFocus the first cell has the tab stop, then arrows, Home, End and pages move it |
| 265 | Command on a Mac is Control, for Home and End | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createGridFocus Command on a Mac is Control, for Home and End |
| 276 | before the grid is entered, the first cell that isn't disabled has the tab stop and keys start there | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createGridFocus before the grid is entered, the first cell that isn't disabled has the tab stop and keys start there |
| 296 | a first row of disabled cells passes the tab stop to the next row, and follows new options | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createGridFocus a first row of disabled cells passes the tab stop to the next row, and follows new options |
| 312 | the tab stop is found once for all the cells, not once per cell | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createGridFocus the tab stop is found once for all the cells, not once per cell |
| 328 | skips disabled cells, reveals the target and reports Shift | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createGridFocus skips disabled cells, reveals the target and reports Shift |
| 339 | focus lands on a cell that binds after it was moved to | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createGridFocus focus lands on a cell that binds after it was moved to |
| 393 | Enter starts with the text selected, Enter saves and focus goes back | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createInlineEdit Enter starts with the text selected, Enter saves and focus goes back |
| 411 | an Enter that confirms an input method's text doesn't save, even Safari's | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createInlineEdit an Enter that confirms an input method's text doesn't save, even Safari's |
| 425 | typing starts over with the character, and Escape puts the text back | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createInlineEdit typing starts over with the character, and Escape puts the text back |
| 436 | text that doesn't save keeps editing | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createInlineEdit text that doesn't save keeps editing |
| 466 | %s after the button that started editing left goes to the focusable element around the input | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createInlineEdit Enter / Escape after the button that started editing left goes to the focusable element around the input |
| 480 | focus moved on purpose stays put when the button that started editing left | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createInlineEdit focus moved on purpose stays put when the button that started editing left |
| 495 | starts at the end, stops following when scrolled up, and follows again from scrollToBottom | COVERED | ui_sdk_core/test/scroll_area_primitive_test.dart :: a sticky scroll area follows content until scrolled away |
| 509 | a key a field or a widget inside uses keeps following, and one for the scroller lets go | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createStickToBottom a key a field or a widget inside uses keeps following, and one for the scroller lets go |
| 528 | content that pushes the end out of view while not following is unseen | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createStickToBottom content that pushes the end out of view while not following is unseen |
| 545 | rows removed or added above keep the rows in view still while not following | COVERED | ui_sdk_core/test/virtualizer_test.dart :: only changes above the viewport adjust its scroll position (partial) |
| 597 | rows in a wrapper, like Scroll Area's content, stay still when rows above them go | PORTED | ui_sdk_jaspr/test/stick_to_bottom_gaps_browser_test.dart :: rows in a wrapper, like Scroll Area's content, stay still when rows above them go (new Jaspr connectStickToBottom) |
| 630 | one row alone stays still when a row goes in above it | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createStickToBottom one row alone stays still when a row goes in above it |
| 656 | prepend called after older rows went in above leaves them where they are | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createStickToBottom prepend called after older rows went in above leaves them where they are |
| 683 | prepend keeps the distance from the end | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createStickToBottom prepend keeps the distance from the end |
| 699 | prepend while a change is still unmeasured keeps the distance it last measured | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createStickToBottom prepend while a change is still unmeasured keeps the distance it last measured |
| 715 | prepend right after a scroll, before its event, keeps the new position | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createStickToBottom prepend right after a scroll, before its event, keeps the new position |
| 766 | Space picks up, arrows move within and across lists, Space drops in one change | COVERED | ui_sdk_core/test/transfer_test.dart :: keyboard skips rejected columns, preserves height and reports one drop |
| 803 | without a group, the draft and the details name only the card picked up | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createTransfer without a group without a group, the draft and the details name only the card picked up |
| 802 | focus on a card's handle follows the card into another list, where a framework renders it as a new element | COVERED | ui_sdk_jaspr/test/transfer_browser_test.dart (focus follows card) partial |
| 828 | Escape puts it back, and a full list is skipped | COVERED | ui_sdk_core/test/transfer_test.dart :: keyboard skips rejected columns, preserves height and reports one drop |
| 846 | lists the owner changes mid-move stay changed, with the moved item where the user put it | COVERED | ui_sdk_core/test/transfer_test.dart :: rebases held items on owner edits and cancels if the destination disappears |
| 864 | an item the owner deletes mid-move ends the move | COVERED | ui_sdk_core/test/transfer_test.dart :: rebases held items on owner edits and cancels if the destination disappears |
| 876 | a list the owner fills mid-move ends the move into it | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createTransfer a list the owner fills mid-move ends the move into it |
| 896 | move commits at once, and the messages name the list | COVERED | ui_sdk_core/test/transfer_test.dart :: destination lookup, programmatic moves and immutable snapshots |
| 913 | a pointer drag shows a copy over the page, moves the item between lists, and drops once | COVERED | ui_sdk_jaspr/test/drag_preview_browser_test.dart; ui_sdk_flutter/test/drag_preview_test.dart |
| 1026 | Space gathers the group from every list under the card picked up, arrows carry it as one block, and Space drops it in one change | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createTransfer with a group Space gathers the group from every list under the card picked up, arrows carry it as one block, and Space drops it in one change |
| 1077 | a list that doesn't take every card in the group is skipped | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createTransfer with a group a list that doesn't take every card in the group is skipped |
| 1098 | cards in the group that are disabled, or that the picked-up card's list doesn't take, stay behind | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createTransfer with a group cards in the group that are disabled, or that the picked-up card's list doesn't take, stay behind |
| 1116 | lists the owner changes mid-move stay changed, with the group where the user put it | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createTransfer with a group lists the owner changes mid-move stay changed, with the group where the user put it |
| 1139 | announcements count the cards that move together | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createTransfer with a group announcements count the cards that move together |
| 1164 | a copy stays under the pointer when the app renders the gathered group at once | COVERED | Jaspr applies the offset correction, but it renders the gathered group after the copy is taken, so the correction is zero there; no test isolates it |
| 1202 | a pointer drag carries the group to another list, with the count on the copy, and drops once | COVERED | ui_sdk_jaspr/test/transfer_browser_test.dart :: a pointer drag carries the group to another list, with the count on the copy, and drops once; ui_sdk_flutter/test/transfer_test.dart :: a group gathers under the card picked up and crosses lists as one block (pointer=$pointer) |
| 966 | copies the element without ids, hidden from screen readers and the pointer, and follows it | COVERED | ui_sdk_jaspr/test/drag_preview_browser_test.dart (copy without ids, inert) partial |
| 999 | leaves a checked radio in the element checked, and shows it checked in the copy | PORTED | ui_sdk_jaspr/test/drag_preview_gaps_browser_test.dart :: leaves a checked radio in the element checked, and shows it checked in the copy |
| 1013 | takes the copy out of named details groups, its own root and any inside, and keeps them open | PORTED | ui_sdk_jaspr/test/drag_preview_gaps_browser_test.dart :: takes the copy out of named details groups, its own root and any inside, and keeps them open |
| 1037 | takes a radio inside a label out of its group in the copy only | PORTED | ui_sdk_jaspr/test/drag_preview_gaps_browser_test.dart :: takes a radio inside a label out of its group in the copy only |
| 1047 | keeps other names in the copy, like an icon's | PORTED | ui_sdk_jaspr/test/drag_preview_gaps_browser_test.dart :: keeps other names in the copy, like an icon's |
| 1086 | arrows step each axis without float noise, Shift ten steps, clamped | COVERED | ui_sdk_core/test/area_test.dart :: keyboard uses logical x, upward y, and the controlled owner value |
| 1100 | a press jumps to the point, with y from the bottom, and the thumb names both axes | COVERED | ui_sdk_core/test/area_test.dart :: keyboard uses logical x, upward y, and the controlled owner value (press jump partial) |
| 1120 | reports a press as track-press, a drag as drag and a key as step-key, like a slider | COVERED | ui_sdk_core/test/area_test.dart :: both axes snap and the last accepted input names a single commit |
| 1139 | undo and redo walk the recorded states, and mod+z matches per platform | PORTED | ui_sdk_core/test/upstream/rebuilt_blocks_test.dart :: createUndoStack undo and redo walk the recorded states, and mod+z matches per platform |

## unchanged-render

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 27 | does nothing when rendered again unchanged | PORTED | ui_sdk_core/test/upstream/unchanged_render_test.dart :: <primitive> does nothing when rendered again unchanged (46 primitives of after-mount.cases) |

## write-from-script

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 5 | state set from script quiets input and change on that element only | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: state set from script quiets input and change on that element only (a controller write dispatches nothing; a press on another does) |

## web-css-has

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 33 | a :has() that can match the root is never followed by a descendant combinator | N/A | lint over the shipped JS web.css stylesheet; Dart ships no stylesheet |

## color-scheme

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 70 | system follows the browser's preference, and shows it | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: system follows the browser's preference, and shows it |
| 86 | a chosen scheme shows whatever the browser prefers | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: a chosen scheme shows whatever the browser prefers |
| 99 | get returns the same object until something changes | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: get returns the same object until something changes |
| 108 | set changes the scheme through onValueChange, with its reason | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: set changes the scheme through onValueChange, with its reason |
| 128 | a canceled change keeps the scheme | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: a canceled change keeps the scheme |
| 136 | onSystemValueChange hears the browser while something subscribes | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: onSystemValueChange hears the browser while something subscribes |
| 152 | color schemes on one window share one query and one change listener | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: color schemes on one window share one query and one change listener |
| 167 | the same listener subscribed twice stops once per call | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: the same listener subscribed twice stops once per call |
| 180 | a browser without prefers-color-scheme keeps the initial preference, with no listener | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: a browser without prefers-color-scheme keeps the initial preference, with no listener |
| 192 | reads its initial preference without a matchMedia, as jsdom has none | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: reads its initial preference without a matchMedia, as jsdom has none |
| 202 | follow keeps the initial state until a microtask after it starts | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: follow keeps the initial state until a microtask after it starts |
| 224 | follow stopped before its microtask never subscribes | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: follow stopped before its microtask never subscribes |
| 234 | primitives render the preseeded state, then follow the color scheme once a part binds | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: primitives render the preseeded state, then follow the color scheme once a part binds |
| 265 | reads a saved choice back once something subscribes, with the reason restore | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: reads a saved choice back once something subscribes, with the reason restore |
| 282 | saves each choice, and hears another storage with the same ID | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: saves each choice, and hears another storage with the same ID |
| 299 | ignores a saved value that isn't a scheme | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: ignores a saved value that isn't a scheme |
| 309 | a cookie starts the choice right away, since the server reads it too | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: a cookie starts the choice right away, since the server reads it too |
| 320 | a choice removed while nothing subscribes goes back to the default on the next subscribe | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: a choice removed while nothing subscribes goes back to the default on the next subscribe |
| 336 | a choice saved elsewhere while nothing subscribes comes back on the next subscribe | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: a choice saved elsewhere while nothing subscribes comes back on the next subscribe |
| 349 | a choice that couldn't be saved survives subscribing again | PORTED | ui_sdk_core/test/upstream/color_scheme_test.dart :: a choice that couldn't be saved survives subscribing again |

## color-scheme-server

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 8 | follows the system on the server, with the preference unknown | PORTED | ui_sdk_core/test/upstream/color_scheme_server_test.dart :: follows the system on the server, with the preference unknown |
| 18 | renders a saved choice and a preseeded preference on the server | PORTED | ui_sdk_core/test/upstream/color_scheme_server_test.dart :: renders a saved choice and a preseeded preference on the server |
| 31 | reads the Sec-CH-Prefers-Color-Scheme hint, quoted or not | PORTED | ui_sdk_core/test/upstream/color_scheme_server_test.dart :: reads the Sec-CH-Prefers-Color-Scheme hint, quoted or not |
| 37 | reads a missing or unknown hint as unknown | PORTED | ui_sdk_core/test/upstream/color_scheme_server_test.dart :: reads a missing or unknown hint as unknown |
| 44 | renders the choice a cookie keeps, from the request's header | PORTED | ui_sdk_core/test/upstream/color_scheme_server_test.dart :: renders the choice a cookie keeps, from the request's header |

## preference

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 49 | needs a data attribute and a default among its values | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: needs a data attribute and a default among its values |
| 66 | keeps a value, saves it, and refuses values outside its list | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: keeps a value, saves it, and refuses values outside its list |
| 83 | reads a saved value back once something subscribes, and goes back to the default once it's removed | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: reads a saved value back once something subscribes, and goes back to the default once it's removed |
| 103 | a cookie starts the value right away, as the server's does | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: a cookie starts the value right away, as the server's does |
| 114 | the script puts global preferences on <html> and the rest on its own element | N/A | Runs the inline JS in a document as the page loads; Dart builds the same script text (`ValueStorage.script`, `preferencesScript`) but only a browser runs it |
| 136 | the script shows the default for nothing saved, a value it doesn't allow, or no storage | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: the script shows the default for nothing saved, a value it doesn't allow, or no storage (partial: the script text has no `<img` and carries each preference's storage, values and default; running it needs a browser) |
| 158 | the script reads a cookie, for a global preference the server can't put on <html> | N/A | Runs the inline JS in a document as the page loads; Dart builds the same script text (`ValueStorage.script`, `preferencesScript`) but only a browser runs it |
| 171 | the script and the storage read the same cookie when two share a name | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: the script and the storage read the same cookie when two share a name (partial: the storage and the preference read the first of two cookies with one name; running the script needs a browser) |
| 195 | follow keeps a primitive's key in step after a microtask | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: follow keeps a primitive's key in step after a microtask |
| 214 | a value set before anything subscribes shows, even when saving it failed | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: a value set before anything subscribes shows, even when saving it failed |
| 228 | setting the default before anything subscribes goes through when a different value is saved | PORTED | ui_sdk_core/test/upstream/preference_test.dart :: setting the default before anything subscribes goes through when a different value is saved |

## viewport

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 106 | writes the keyboard and the visual viewport, and reports each change once | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: tracks panned and resized keyboards, shares the focused baseline and cleans up |
| 147 | finds the keyboard when iOS zooms into a small field, or shrinks the layout viewport with it | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: distinguishes pinch zoom from page zoom and follows a field in a shadow root |
| 170 | keeps the keyboard while focus goes from one field to the next, and measures again once it closes | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: tracks panned and resized keyboards, shares the focused baseline and cleans up |
| 191 | keeps the keyboard for everything following it when another binding mounts between two fields | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: tracks panned and resized keyboards, shares the focused baseline and cleans up |
| 214 | reports the inset at Safari's page zoom without a focused field, and sees fields inside shadow roots | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: distinguishes pinch zoom from page zoom and follows a field in a shadow root |
| 237 | reads the safe areas from env() through a hidden element | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: reads the safe areas from env() through a hidden element |
| 267 | reads the safe areas again on a resize, not on a focus change | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: reads the safe areas again on a resize, not on a focus change |
| 278 | writes nothing on a focus change that changes nothing | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: writes nothing on a focus change that changes nothing |
| 295 | lifts a bar at the bottom by the whole keyboard, and an inline composer only by what's covered | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: keyboard avoidance lifts only covered elements and restores the authored translate |
| 340 | measures iOS's boxes, which start at the panned visual viewport, from the layout viewport | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: measures iOS's boxes, which start at the panned visual viewport, from the layout viewport |
| 375 | keeps a toolbar's own percentages, like -50% to center it, and lifts its y around them | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: keyboard avoidance lifts only covered elements and restores the authored translate |
| 404 | measures again when a container around it scrolls, whose scroll doesn't bubble | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: measures again when a container around it scrolls, whose scroll doesn't bubble |
| 428 | doesn't measure on scroll while the keyboard is closed | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: doesn't measure on scroll while the keyboard is closed |
| 449 | doesn't measure itself on a focus change while the keyboard is closed | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: doesn't measure itself on a focus change while the keyboard is closed |
| 473 | does nothing without a visual viewport | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: falls back to the window when the visual viewport is unavailable |
| 486 | writes the covered part and the visual viewport's height on each element | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: writes the covered part and the visual viewport's height on each element |
| 506 | writes the visual viewport's width and top on a pinch-zoomed page until the cleanup | COVERED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: writes the visual viewport's width and top on a pinch-zoomed page until the cleanup |
| 508 | measures again when the early read saw a covered strip with no keyboard | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: measures again when the early read saw a covered strip with no keyboard |
| 527 | measures the visual viewport once per event for everything following it | PORTED | ui_sdk_jaspr/test/viewport_gaps_browser_test.dart :: measures the visual viewport once per event for everything following it |
| 538 | stops listening once the last element stops following it | COVERED | ui_sdk_jaspr/test/viewport_browser_test.dart :: tracks panned and resized keyboards, shares the focused baseline and cleans up |

## author-ids

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 62 | an element's own id wins, and references to its part point at it | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 73 | a part's attributes keep the id its slot makes, which the author's replaces on the element | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 81 | references follow an author's id while its element is bound, and parts hear both changes | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 97 | references follow an author's id that changes or goes while its element is bound | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 112 | a field set points at its legend's and description's author ids as they change | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: a field set points at its legend's and description's author ids as they change |
| 133 | live references follow an author's id too | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 141 | an id a part takes as it renders names it in the parts rendered after it, with no element bound | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 149 | parts hear once the element of a part that took its id as it rendered binds | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 162 | an id a bound part renders with names it once its element carries it | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 176 | an id a slot reads names its part in place of the one the slot makes without it | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 182 | an id the server rendered stays until a microtask after the part binds | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 189 | a part that points at no id reads no other part's id, so each cell of a grid renders alone | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 216 | an id on an element whose slot makes none tells no part | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 235 | a form's id is its attribute, not a control named id | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 246 | writing attributes keeps an id the element's author wrote | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 258 | writing attributes keeps an id a script set after it wrote its own | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 271 | a part binding with the id it rendered reads no attribute back | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 285 | writing attributes reads each one once, and an id only where one is written | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 297 | writing attributes replaces an id ui-sdk made, like one a copied element carries | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 303 | a trigger menu points its editor at an option's author id | N/A | JS live attribute writer over author-written DOM: SdkTriggerMenu renders each option element with an id it makes and points the editor's aria-activedescendant at it; an option has no author id |
| 330 | writing attributes replaces a label reference to an id ui-sdk made, like one a copied element carries | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 337 | references follow an author's id after its bound element moves into a shadow root | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 353 | two parts sharing one element both follow its id, and unbinding one leaves the other watching | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |

## second-copy-ids

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 3 | a second copy of core names its anchors apart from the first's | N/A | two copies of the JS bundle on one page share the DOM; a Dart program links one copy of each library |
| 13 | a second copy of core gives its labels ids apart from the first's | N/A | two copies of the JS bundle on one page share the DOM; a Dart program links one copy of each library |

## release-attrs

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 15 | letting go of an element removes what was written on it | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 22 | letting go of an element keeps what its author wrote with the same value | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 38 | letting go of an element puts back what its author wrote that was written over | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 46 | an attribute its author writes again with the written value stays when the element is let go of | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 55 | letting go of an element another channel wrote the same attribute on keeps that channel's | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 63 | letting go of a copied element doesn't give back the ids the original's parts made | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 87 | letting go of a copied element keeps its author's ${name} without the original's made ids | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 94 | letting go of a copied element that referenced only the original's made ids removes the reference | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 103 | letting go of an element puts back its author's value that starts like a made id | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 115 | letting go of an element keeps a value its author wrote over the written one | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 123 | letting go of an element keeps a value its author wrote over the written one before another write | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 132 | letting go of an element doesn't put back what its author removed before another write | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 141 | letting go of an element doesn't put back what it stopped writing and wrote again | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |

## restore-guards

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 68 | is refused by a ${guard} ${name}, multiple: ${multiple} | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: a public write with the reason restore is refused by a $guard $name, multiple: $multiple (loops select/combobox/listbox x false/true x disabled/readOnly/formDisabled; Dart list setValue takes no reason, the guard refuses it) |
| 82 | is refused by a ${guard} ${name} | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: a public write with the reason restore is refused by a $guard $name (checkbox/switch x 3 guards, setChecked(reason: CheckReason.restore)) |
| 91 | is refused by a ${guard} radio group | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: a public write with the reason restore is refused by a $guard radio group (setValue(reason: RadioReason.restore)) |
| 101 | is refused for a disabled radio | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: a public write with the reason restore is refused for a disabled radio |
| 110 | is refused by a ${guard} checkbox group | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: a public write with the reason restore is refused by a $guard checkbox group (disabled/formDisabled) |
| 125 | lands on a ${guard} ${name}, multiple: ${multiple} | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: the browser's restore lands on a $guard $name, multiple: $multiple (restoreFormState) |
| 138 | of a value that isn't a list of keys selects nothing in a ${name} | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: the browser's restore of a value that isn't a list of keys selects nothing in a $name (savedFormKeys) |
| 149 | lands on a ${guard} ${name} | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: the browser's restore lands on a $guard $name (checkbox/switch) |
| 158 | lands on a ${guard} radio group | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: the browser's restore lands on a $guard radio group |
| 170 | lands on a ${guard} checkbox group | PORTED | ui_sdk_core/test/upstream/restore_guards_test.dart :: the browser's restore lands on a $guard checkbox group |

## restore-late-items

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 65 | restored before its items arrive takes the items' values | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple restored before its items arrive takes the items' values (x select/combobox/listbox x false/true; Dart values are the keys `1`/`2`) |
| 71 | submits the saved keys while their items haven't arrived | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple submits the saved keys while their items haven't arrived (formInput values) |
| 76 | keeps a canceled restore canceled once the items arrive | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple keeps a canceled restore canceled once the items arrive |
| 87 | keeps a value a callback set during the restore once the items arrive | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple keeps a value a callback set during the restore once the items arrive (`one`'s item present first: Dart refuses a write of a key with no item) |
| 101 | keeps a newer write of the same value once the items arrive | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple keeps a newer write of the same value once the items arrive |
| 108 | keeps a newer write of another value once the items arrive | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple keeps a newer write of another value once the items arrive (`one`'s item present first: Dart refuses a write of a key with no item) |
| 115 | keeps a form reset once the items arrive | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple keeps a form reset once the items arrive |
| 122 | stops waiting for the items once destroyed | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: $multiple stops waiting for the items once destroyed (a disposed Dart primitive refuses new options; asserts the held key) |
| 131 | keeps the items already restored as the rest arrive | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: true keeps the items already restored as the rest arrive |
| 137 | waits only for the first saved key | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a $name, multiple: false waits only for the first saved key |
| 146 | a combobox shows its restored item's label as the item arrives, with no query change | PORTED | ui_sdk_core/test/upstream/restore_late_items_test.dart :: a combobox shows its restored item's label as the item arrives, with no query change |

## first-write

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 11 | a first write keeps an author's name and replaces a made label | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 25 | a first write fills a text field's value, not only its attribute | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 32 | what a first write wrote, styles included, goes when a later write drops it | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |
| 42 | letting go after a first write puts back the author's value it wrote over | N/A | JS live attribute channel (applyAttrs/releaseAttrs/markAuthored) that writes onto, and later restores, attributes of an element a framework or author also owns; Jaspr's VDOM owns every attribute it renders, so there is no second writer, author id or released element to reconcile |

## change-callbacks

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 28 | a change made inside on<Key>Change stands over the change that called it | COVERED | ui_sdk_core/test/date_picker_test.dart :: a value callback may echo, replace or put back the requested date |
| 41 | a change back to the value the state holds, from inside on<Key>Change, stands too | COVERED | ui_sdk_core/test/date_picker_test.dart :: a value callback may echo, replace or put back the requested date |
| 55 | asking for the same value from inside on<Key>Change, like a view rendering it back, is the same change | COVERED | ui_sdk_core/test/toggle_group_test.dart :: a controlled group accepts owner order and discards a vetoed synchronous echo |
| 69 | a change inside on<Key>Change to another key leaves the outer change in place | PORTED | ui_sdk_core/test/upstream/change_callbacks_test.dart :: a change inside on<Key>Change to another key leaves the outer change in place (PrimitiveContext.changeField) |
| 96 | changes made from on<Key>Change and on<Key>Commit report the interaction's source alike | COVERED | ui_sdk_core/test/number_input_test.dart :: a change callback may replace a clamped edit and the commit reports its final value (source partial) |

## action-source

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 88 | a press hands its action how the button was pressed | COVERED | ui_sdk_core/test/action_test.dart :: pending actions suppress repeats and recover from failure; ui_sdk_core/test/menu_test.dart :: an item and its menu action share the initiating source |
| 98 | Enter and Space on a button rendered as a span hand its action the keyboard | COVERED | ui_sdk_jaspr/test/button_browser_test.dart :: custom roots synthesize Enter and Space once, and disabled links retain their href |
| 111 | Enter and Space on a toggle rendered as a span report the keyboard | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: Enter and Space on a toggle rendered as a span report the keyboard |
| 126 | a change the action makes after an await reports the agent that pressed, and undo reverts only it | COVERED | ui_sdk_core/test/shortcuts_test.dart :: shortcut handlers retain their source across async actions; ui_sdk_core/test/observation_test.dart :: source undo preserves a later human edit and seek skips reverted entries |
| 158 | a Close part's action hears how it was pressed, and the dialog closes with that source once it settles | COVERED | ui_sdk_core/test/dialog_test.dart :: controlled close keeps the input source through acknowledgement and nested dismissal |
| 175 | a toast's action and close buttons hear how they were pressed, and the toast closes with that source | PORTED | ui_sdk_core/test/upstream/action_source_test.dart :: a toast's action and close buttons hear how they were pressed, and the toast closes with that source |

## disabled-everywhere

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 64 | marks every part a person uses disabled | COVERED | Per-family disabled tests, e.g. ui_sdk_core/test/carousel_primitive_test.dart :: a disabled carousel ignores navigation (no sweep over every primitive) |
| 80 | changes nothing when its parts are pressed | COVERED | ui_sdk_core/test/carousel_primitive_test.dart :: a disabled carousel ignores navigation (partial, no sweep) |
| 90 | shows an agent it disabled, with no actions | COVERED | ui_sdk_core/test/agent_test.dart :: snapshots and scoped actions respect disabled state, redaction and veto |

## hidden-guard

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 20 | a kept, closed Collapsible panel writes the rule that keeps hidden parts hidden | PORTED | ui_sdk_jaspr/test/infra_na_gaps_browser_test.dart :: hidden-guard a kept, closed Collapsible panel writes the rule that keeps hidden parts hidden |
| 31 | an inactive, kept Tabs panel writes the rule | PORTED | ui_sdk_jaspr/test/infra_na_gaps_browser_test.dart :: hidden-guard an inactive, kept Tabs panel writes the rule |
| 42 | a part that never renders hidden writes no rule | PORTED | ui_sdk_jaspr/test/infra_na_gaps_browser_test.dart :: hidden-guard a part that never renders hidden writes no rule |

## controller-swap

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 12 | a controller swapped for another detaches, and the new one attaches | COVERED | ui_sdk_core/test/accordion_primitive_test.dart :: a controlled request waits for the owner and controller replacement detaches |
| 32 | an instance its framework lets go of releases its controller, and takes it back when kept again | N/A | JS keep/release lifecycle for instances a framework may discard (React strict mode); Dart controllers are plain objects a renderer subscribes to and unsubscribes from on unmount |
| 48 | a re-render of one instance leaves a shared controller with the instance it's attached to | COVERED | ui_sdk_flutter/test/tabs_test.dart :: replacing and unmounting the controller releases the old subscription |
| 61 | a controller hands out the same method on every read, calling the instance attached now | N/A | JS controller is a Proxy forwarding to whichever instance is attached; a Dart controller is itself the state object, so there is nothing to forward |
| 72 | a controller lists the attached api's members, without its internal one | N/A | JS Proxy ownKeys listing; Dart controllers are concrete classes |
| 97 | a primitive that takes a controller connects it to whatever its api returns | COVERED | ui_sdk_core/test/accordion_primitive_test.dart :: primitive commands follow controller replacement, causes and disposal |
| 105 | an instance its framework may throw away connects its controller only once kept | N/A | JS keep/release lifecycle (React strict mode discarding instances); no Dart counterpart |
| 115 | a controller's methods can be called before it attaches and once it detaches, and return nothing | N/A | JS controller Proxy can exist detached; a Dart controller is the state object and is always usable |
| 127 | a method called before its controller attaches warns once in development, and reads never do | N/A | JS detached-Proxy warning; a Dart controller is never detached |
| 146 | a controller that isn't attached is never taken for a promise, a ref or a React element | N/A | JS duck typing (then/current/$$typeof) on a Proxy; no Dart counterpart |
| 160 | a controller's subscribers hear its instance attach, change and leave, and the next one too | PORTED | ui_sdk_core/test/upstream/carousel_test.dart (`CarouselController.subscribe`; a detached Dart controller still answers `canPrevious`, where upstream's returns undefined) |

## controller-writes

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 43 | setOpen, close and toggle say whether it opened or closed | COVERED | ui_sdk_core/test/dialog_test.dart :: alert refuses outside press and open changes are cancellable (bool returns partial) |
| 53 | a canceled change returns false | COVERED | ui_sdk_core/test/collapsible_test.dart :: controlled request waits for owner, veto and controller replacement are respected |
| 63 | a controlled change it asked for returns true | COVERED | ui_sdk_core/test/collapsible_test.dart :: controlled request waits for owner, veto and controller replacement are respected |
| 71 | select | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 81 | combobox | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 91 | autocomplete | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 99 | listbox | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 108 | input | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 116 | otp input | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 124 | token input | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 132 | command | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 143 | drawer snap point | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |
| 152 | date picker clears its value | PORTED | ui_sdk_core/test/upstream/controller_writes_test.dart |

## order

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 93 | a long list registered out of order comes back in document order without comparing | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: elements orders large collections of bound leaves after their containers move |
| 108 | a list in separate trees, like a shadow root and the page, is compared | COVERED | ui_sdk_jaspr/test/observation_browser_test.dart :: snapshots follow live page order across native controls, nested components and shadow hosts |
| 119 | an item that holds the others comes first, without comparing | N/A | counts compareDocumentPosition calls inside JS createOrder; Dart elements() ordering has no such optimization to measure (order itself covered by primitive_browser_test.dart) |
| 128 | a list spread across a large page is compared instead of walking the page | N/A | counts DOM walks vs comparisons inside JS createOrder; an implementation-cost assertion with no Dart counterpart |
| 162 | take their places by binary search, without sorting or walking the list again | N/A | asserts JS createOrder's binary-search insertion by counting comparisons; implementation detail with no Dart counterpart |
| 172 | items that leave drop out without comparing | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: elements returns live connected parts in DOM order within one primitive |
| 183 | an item added again under its key replaces the old one in its place | N/A | createOrder keyed-list internals: Dart's elements() orders the live bound elements by document position on each read, so there's no keyed entry to replace |
| 192 | many items joining at once sort the whole list instead | N/A | asserts JS createOrder switches to a full sort by counting comparisons; implementation detail with no Dart counterpart |
| 215 | come back in document order after the items move, from one walk instead of comparing | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: elements orders large collections of bound leaves after their containers move |

## indicator-template-list

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 11 | an indicator binds to a list still in a template, and follows a new dir once it's in the page | COVERED | ui_sdk_jaspr/test/primitive_browser_test.dart :: toggle icons keep a stable authored slot and follow direction (template adoption partial) |

## mount-announcements

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 14 | a mounted primitive still hears announcements after another one unmounts | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: mount-announcements a mounted primitive still hears announcements after another one unmounts (one view mounts at a time, so the second hearer is a listenToAnnouncements of its own) |
| 24 | once every mount is gone, announcements go to the page's live regions again | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: mount-announcements once every mount is gone, announcements go to the page's live regions again |

## input-hints

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 5 | gives each kind its keyboard, autofill and corrections | PORTED | ui_sdk_core/test/upstream/input_hints_test.dart :: gives each kind its keyboard, autofill and corrections |
| 23 | takes the Return key's label, without changing the kind's own | PORTED | ui_sdk_core/test/upstream/input_hints_test.dart :: takes the Return key's label, without changing the kind's own |

## input-tracking

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 110 | the census holds the primitives that report input sources | N/A | meta-test over the JS module census used to check which modules add document listeners; Dart has no module census |
| 116 | %s %s tracks input once its %s part is bound | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: input-tracking collapsible/input/toggle group tracks input once its root part is bound |

## style-ahead

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 20 | before the first paint, the work runs at once | N/A | JS ahead() scheduler for style work via requestIdleCallback after first paint; Dart renderers do no deferred style work |
| 26 | after it, work queued before the page is idle runs in one idle callback | N/A | JS ahead() requestIdleCallback batching; Dart renderers do no deferred style work |
| 37 | work queued while the queue runs waits for the next idle callback | N/A | JS ahead() requestIdleCallback batching; Dart renderers do no deferred style work |

## focus-from-surroundings

| Line | Case | Class | Citation / reason |
| --- | --- | --- | --- |
| 4 | a press on a button that leaves the page as it's pressed doesn't focus the field | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: focus-from-surroundings a press on a button that leaves the page as it's pressed doesn't focus the field |
| 17 | a press on the group's own text still focuses the field | PORTED | ui_sdk_jaspr/test/infra_gaps_browser_test.dart :: focus-from-surroundings a press on the group's own text still focuses the field |
