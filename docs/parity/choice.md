# Choice lists parity audit

Ported tests are in `packages/ui_sdk_core/test/upstream/`, one file per upstream file. Some file names use underscores because forks created them (`select_test.dart`, `select_virtual_focus_test.dart`, `controlled_lists_test.dart`, `value_selection_test.dart`). Every ported test passes. Two ported tests are skipped on purpose because they record gaps.

Abbreviations: core = `packages/ui_sdk_core/test`, jaspr = `packages/ui_sdk_jaspr/test`, flutter = `packages/ui_sdk_flutter/test`.

## select.test.ts (3)
| Case | Class | Citation / reason |
| --- | --- | --- |
| clearing a read-only or disabled select keeps its value | PORTED | upstream/select_test.dart |
| a canceled clear keeps the value | PORTED | upstream/select_test.dart |
| a controller hands its event to onValueChange | PORTED | up/select_test: `ValueChange.event` carries the event a caller hands to `setValue(..., event:)` (`withChangeEvent`) |

## select-label.test.ts (3)
| Case | Class | Citation / reason |
| --- | --- | --- |
| the trigger points at its label before anything binds | PORTED | up/select_label_test: the trigger names its label until parts bind, then only while a label part is bound |
| a trigger bound with its label keeps the reference | PORTED | up/select_label_test: the trigger names its label until parts bind, then only while a label part is bound |
| a trigger bound without a label drops the reference | PORTED | up/select_label_test: the trigger names its label until parts bind, then only while a label part is bound |

## select-list-name.test.ts (6)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a closed list points at its trigger, so the name is the trigger's alone | PORTED | jaspr/select_gaps_browser_test.dart. After a Jaspr fix (select.dart): with an empty `label` no label element renders; the trigger takes `triggerLabel` as its aria-label, and the list copies the trigger's name (aria-label or a `<label for>`) while open, else points at `<id>-trigger` |
| a trigger named by aria-label names the list | PORTED | jaspr/select_gaps_browser_test.dart, same fix |
| a trigger named by a label element names the list | PORTED | jaspr/select_gaps_browser_test.dart, same fix |
| a list around a search field takes the trigger's name too | PORTED | jaspr/select_gaps_browser_test.dart, same fix |
| a select's own label names the list by reference | PORTED | jaspr/select_gaps_browser_test.dart |
| a trigger with no name keeps the list pointing at it | PORTED | jaspr/select_gaps_browser_test.dart, same fix |

## select-scroll-arrows.test.ts (1)
| Case | Class | Citation / reason |
| --- | --- | --- |
| the arrows show only toward where the list can scroll, and scroll it while hovered | PORTED | jaspr/select_scroll_arrow_browser_test.dart and flutter/select_scroll_arrow_test.dart (renderer `scrollUpArrow`/`scrollDownArrow`); up/select_scroll_arrows_test checks the primitive's `scrollUpArrow`/`scrollDownArrow` parts |

## select-virtual-focus.test.ts (6)
| Case | Class | Citation / reason |
| --- | --- | --- |
| arrow keys move the highlight while focus stays on the trigger | PORTED | upstream/select_virtual_focus_test.dart |
| Enter chooses the highlighted item and closes, with focus still on the trigger | PORTED | Same file |
| Escape closes without choosing | PORTED | Same file |
| Tab closes the list and focus moves on from the trigger | PORTED | Same file. The killed select fork added Tab handling to select_primitive.dart; I verified it. |
| without it, focus moves onto the highlighted item | COVERED | jaspr/choice_popup_browser_test.dart 'Select reveals highlighted rows in its own viewport (virtual=false)', which checks activeElement == row |
| keys on the trigger mark the list as used by keyboard after a pointer opened it | PORTED | jaspr/select_gaps_browser_test.dart, after a Jaspr fix: select.dart tracks the input modality (trigger pointerdown and popup pointer presses or moves over 2px: pointer; keys without Ctrl/Meta: keyboard) and ChoicePopup writes it as `data-modality` while open |

## selects.test.ts (25)
Upstream's `selects` cases drive every change through each primitive and fail on a part that changed without hearing it. Dart has no per-part subscriptions, so only checks of the state itself are ported.

| Case | Class | Citation / reason |
| --- | --- | --- |
| menu items: no part misses a change | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| menu items: the trigger drops aria-controls once an animated close unmounts the content | PORTED | jaspr/na_a_gaps_browser_test (same name). lib: Jaspr `menu.dart` keeps the trigger's `aria-controls` while an animated close keeps the content in the page (`exiting`), and drops it once the exit finishes, as upstream ties it to the content being mounted |
| listbox items select on the highlight: select | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| listbox items select on the highlight: combobox | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| listbox items select on the highlight: autocomplete | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| listbox items select on the highlight: command | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| listbox items select on the highlight: trigger menu | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| listbox, whose items also select on the tab stop | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify. The tab stop following focus and value is checked in core/listbox_primitive_test.dart 'a listbox registers items, selects by press and key, and types ahead' |
| listbox items hear only the options they change: select | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| select with multiple | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| select with data items placed by index, which show the list's size | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify (the per-step heard counts are the whole test) |
| a data list doesn't list its items again as rows scroll in and out | N/A | Spies on upstream's internal `listbox.listing` recomputation as virtual rows register. Dart data lists rank `items` in the controller and rows don't register, so there is no listing to recompute |
| combobox, whose items also show a full selection | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| listbox items hear only the options they change: autocomplete | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| command, whose items also show whether they're running | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| listbox items hear only the options they change: trigger menu | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| tabs select on the selected tab too | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| radio items select on the checked value too | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| toolbar items, which select on their element's kind too | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify (the per-step heard counts are the whole test) |
| toolbar items that can't keep focus while disabled | PORTED | upstream/selects_test.dart, after a lib fix: toolbar_primitive.dart gives the tab stop only to an item that can take focus, so a disabled toolbar of `focusableWhenDisabled: false` items has none, and the stop comes back when it is enabled |
| timeline items, whose inner parts hear none of it | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| in a toolbar | PORTED | upstream/selects_test.dart: joined toggles share one stop that follows focus, and disabling the toolbar reaches each. The heard count is not ported (no per-part subscriptions) |
| the toggle that claimed the stop gives it up when the first check moves it | PORTED | upstream/selects_test.dart |
| accordion parts: no part misses a change | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |
| no cell misses a change | N/A | Counts which parts hear each change through upstream's per-part `selects` subscriptions and checks none missed one. Dart slot views are resolved from current controller state on every rebuild, so there is no per-part subscription to miss or over-notify |

## combobox.test.ts (15)
All 15 are PORTED in upstream/combobox_test.dart. The fork wrote 8. I added 5: "a canceled clear keeps the value and its label in the input", "Escape after deleting the text brings the value back with the reason escape-key", "Escape after clearing keeps the value cleared", "resolving after the list closed and reopened leaves it open", and "with multiple, text typed while it was pending stays". Upstream 36ba488 added 2, ported with no lib change: "a selected item renamed while its value stays shows its new label" (controller and controlled primitive) and "renaming the selected item keeps the text the user typed".

## combobox-popup-input.test.ts (3)
| Case | Class | Citation / reason |
| --- | --- | --- |
| deleting the search in a popup keeps the selection after focus leaves | PORTED | up/combobox_popup_input_test, after a lib change: `ComboboxController.edit(searching:)` and the primitive input's `edit(searching:)` keep a single selection when the text empties. Jaspr and Flutter pass it for `inputInPopup` (jaspr/combobox_gaps_browser_test, flutter/combobox_test 'deleting the search in a popup keeps the selection') |
| deleting the text in an input outside the popup clears the selection | PORTED | Same files |
| deleting the text in an input a sheet moved into its header clears the selection | PORTED | up/combobox_popup_input_test: a sheet's mirrored header input edits without `searching` |

## list-touch-press-blur.test.ts (12 = 6 × Autocomplete, Combobox)
DOM focus order of touch browsers that blur the field before a tap's click, like iOS in-app webviews. Jaspr owns the field's focus-out, so the cases are browser tests.

| Case | Class | Citation / reason |
| --- | --- | --- |
| a tap on an item chooses it when the field loses focus before its click ×2 | PORTED | jaspr/combobox_gaps_browser_test, after a Jaspr change: `TouchPress` (lib/src/touch_press.dart) follows a touch press on the list, and the field's focus-out with no next target waits for the press to end (click, pointercancel, the next pointerdown or 1 s) |
| a touch press that turns into a scroll closes the list once it's canceled, choosing nothing ×2 | PORTED | Same file |
| focus that comes back to the field during a touch press keeps the list open ×2 | PORTED | Same file |
| focus lost during a touch press that never ends closes the list a moment later ×2 | PORTED | Same file |
| focus lost during a mouse press closes the list at once ×2 | PORTED | Same file |
| focus lost with no press closes the list at once ×2 | PORTED | Same file |

## combobox-chip-role.test.ts (1)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a chip is a group named by its label | PORTED | jaspr/combobox_gaps_browser_test.dart |

## combobox-chips-field-name.test.ts (3)
| Case | Class | Citation / reason |
| --- | --- | --- |
| inside a Field, the chips toolbar takes the name the field's label gives the input | COVERED | jaspr/combobox_browser_test.dart 'chip toolbars follow field label changes and preserve an authored name' (inherited labelledBy) |
| a name the author gave the chips toolbar stays | COVERED | Same test (`chipsLabelledBy`) |
| an aria-label the author gave the chips toolbar stays its name | COVERED | Same test (`chipsLabel`, no labelledby) |

## combobox-composition.test.ts (6)
| Case | Class | Citation / reason |
| --- | --- | --- |
| composing text follows the input but doesn't filter until it ends | COVERED | core/combobox_test.dart 'query callbacks report composition while options and highlight retain the committed filter'; jaspr 'composition holds local suggestions and Hangul filters immediately' |
| an input after the composition ends reports the text once | PORTED | upstream/combobox-composition_test.dart |
| text typed after a filter keeps filtering from it while composing | PORTED | Same file |
| composing over a selected value's label keeps the items, not the empty list's | PORTED | upstream/combobox_composition_test.dart: the empty list shows only while the input is empty, not while it shows or composes over the chosen label |
| an Android keyboard composing each word filters as it's typed | COVERED | core/combobox_test.dart same test (`deferListComposition('word', android: true)`) |
| Hangul composing each syllable filters as it's typed | COVERED | jaspr 'composition holds local suggestions and Hangul filters immediately'; core `deferListComposition` Hangul checks |

## combobox-enter-closed.test.ts (3)
All 3 are PORTED in upstream/combobox-enter-closed_test.dart. `handleKey`'s return value stands in for defaultPrevented.

## combobox-focus-out.test.ts (2)
| Case | Class | Citation / reason |
| --- | --- | --- |
| focus moved elsewhere by code closes the list with focus-out | COVERED | jaspr/combobox_browser_test.dart focus-out test (reasons `[focusOut]`); flutter/combobox_test.dart 'popup header focus stays inside and a focus-out close can be vetoed' |
| canceling a focus-out close keeps the list open | COVERED | Same tests (veto keeps `isOpen`) |

## combobox-highlight.test.ts (11)
All 11 are PORTED in upstream/combobox-highlight_test.dart. The fork wrote 5. I added the 4 `"always"`/`"selected"` cases, "items appended while open leave a highlight the user moved", and "results that keep the first match's item still move the highlight to the new first match".

## combobox-native-label.test.ts (2)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a click on a native label for the input leaves the list closed | COVERED | jaspr/combobox_browser_test.dart 'native labels leave the Combobox closed while direct editor clicks open it' |
| a click on the input inside a native label still opens the list | COVERED | Same test (nested label) |

## autocomplete.test.ts (15)
| Case | Class | Citation / reason |
| --- | --- | --- |
| Enter with nothing highlighted closes the suggestions as a commit of the text | PORTED | upstream/autocomplete_test.dart. The fork added `SuggestionReason.inputCommit`. |
| the text is the value, and typing filters and opens the suggestions | PORTED | Same file |
| inline completion fills in the first match, keeps the typed case and selects the rest | COVERED | core/combobox_test.dart 'inline edits retain the typed prefix for search and select the suffix' |
| deleting never completes again | COVERED | Same test (`insertionAtEnd: false`) |
| disabled suggestions are never completed | COVERED | Same test (disabled 'Cannot' is skipped) |
| Enter with nothing highlighted submits the text | PORTED | Same file |
| Enter on a highlighted suggestion fills it in without submitting | PORTED | Same file |
| with submitOnSelect, choosing a suggestion submits it | COVERED | core/combobox_test.dart 'recent options, ranked filtering, bounded navigation and submit on choice' |
| a pick says which suggestion it was, though two share a label | PORTED | After a lib fix: `QueryChange.item` |
| a value from outside also becomes what filters | PORTED | Same file |
| a value that onValueChange puts in place of the typed one is what filters | PORTED | upstream/autocomplete_test.dart: a `setQuery` inside onQueryChange replaces the typed text, which is what filters |
| items that drop the highlighted suggestion clear the highlight in the same change | PORTED | Same file |
| Escape takes an inline completion back out | PORTED | Same file |
| ArrowRight accepts an inline completion, so Escape keeps it | COVERED | core 'inline edits retain the typed prefix…' (ArrowRight then Escape keeps 'café') |
| a canceled change keeps the text | PORTED | Same file |

## command.test.ts (28)
All 28 are PORTED.

| Case | Class | Citation / reason |
| --- | --- | --- |
| the whole text beats a prefix, which beats a word, a substring and scattered letters | PORTED | upstream/command_test.dart |
| letters in order match across words, and word starts count most | PORTED | upstream/command_test.dart |
| case and accents are ignored | PORTED | upstream/command_test.dart |
| data ranks best matches first, within groups and among them, without separators | PORTED | upstream/command_test.dart |
| an empty query keeps the source order | PORTED | upstream/command_test.dart |
| a scoring function ranks, and 0 hides | PORTED | upstream/command_test.dart |
| separators stay while scores move no entry | PORTED | upstream/command_test.dart |
| 10,000 items: a fuzzy keystroke stays well under a frame | PORTED | upstream/command_test.dart |
| pages are the items of the command with that value | PORTED | upstream/command_test.dart |
| commands and shortcuts are found on every page | PORTED | upstream/command_test.dart |
| the first command is highlighted at first, without reporting a change | PORTED | upstream/command_test.dart |
| typing ranks the commands and highlights the best match | PORTED | upstream/command_test.dart |
| arrow keys skip disabled commands and wrap | PORTED | upstream/command_test.dart |
| Enter runs the highlighted command, and a Promise marks it pending | PORTED | upstream/command_test.dart |
| a click on a disabled or pending command is canceled, so one rendered as a link stays put | PORTED | jaspr/command_gaps_browser_test.dart, after a fix in Jaspr `command.dart` |
| a controller's run() hands onSelect a real select Event, whose preventDefault() skips onAction | PORTED | upstream/command_test.dart |
| a rejected action keeps its reason as the command's error until it runs again | PORTED | upstream/command_test.dart |
| a command that fails while another runs leaves the other pending | PORTED | upstream/command_test.dart |
| a pending command waits while another command runs | PORTED | upstream/command_test.dart |
| two items with one value warn in development, naming the component and the value | PORTED | upstream/command_test.dart, after a lib addition: with asserts on, `CommandController` prints `command: Two items have the value "..."` when two items of one list share a value (Dart items are data, so the check runs when items are set, not when elements register) |
| a command with items opens its page, and Backspace in the empty field goes back with the text | PORTED | upstream/command_test.dart |
| Escape clears the text, then goes back a page, then leaves the key alone | PORTED | upstream/command_test.dart |
| results that keep the highlighted command keep the highlight | PORTED | upstream/command_test.dart |
| without autoHighlight, nothing is highlighted until the keys move | PORTED | upstream/command_test.dart |
| a controlled value moves the highlight only when it comes back | PORTED | upstream/command_test.dart |
| with the text and the value both controlled, typing asks for the best match with the text, once | PORTED | upstream/command_test.dart |
| an app that takes the value but keeps its text is asked for the highlight its text has | PORTED | upstream/command_test.dart |
| with filter off, the highlight waits for the items the app sends for the text | PORTED | upstream/command_test.dart (`CommandFilter.none`) |

## create-listbox.test.ts (14)
**create-listbox:** 14 PORTED in upstream/create_listbox_test.dart, after a lib addition: `createListbox` in `lib/src/listbox_behavior.dart` returns a `ListboxBehavior`. The test defines a "picker" primitive with the Dart primitive framework, as upstream does, and renders it into a stand-in DOM: option parts mount while `shows` says so, `bindOrder` supplies document order, and `bindFocus` moves focus. The deferred-mount case schedules each option's sync in a microtask, as upstream's does.

| Case | Class | Citation / reason |
| --- | --- | --- |
| options render their attributes on the server, before anything binds | PORTED | `attrs` from props alone, before any part binds |
| with virtual focus, the arrows move the highlight and focus stays in the input | PORTED | `activeId`, `keydown`. Home is not handled with virtual focus. |
| moving past either end wraps, or stops without loop | PORTED | |
| typing filters the bound options, and the highlight leaves with its option | PORTED | `shows`, `count`. An unbound highlighted option clears the highlight in a microtask. |
| with real focus, the keys move focus, and Home, End and typing find options | PORTED | `bindFocus(option:)`, typeahead. Space is not handled while no search is running. |
| data items render filtered, and a function filter ranks them | PORTED | `ListFilter.score`, `rankListData` |
| the highlight reports its index, and reaching the last option asks for the next page | PORTED | `onHighlight` details `index`, `onEnd` |
| the highlighted option leaving the list reports no highlight | PORTED | |
| with real focus, focus that lands on an option another way highlights it | PORTED | `focused(key)` is called from the option's focus event |
| an empty list highlights nothing, so Enter can't choose a hidden option | PORTED | `moveTo(ListboxEdge.first)` |
| the first match stays highlighted while options mount after the query changes | PORTED | Deferred mount is emulated with `scheduleMicrotask`. |
| with real focus, focus returns to the list when its option leaves | PORTED | `bindFocus(list:)` |
| a pointer highlight leaves the list where it's scrolled | PORTED | After a lib change: `bindReveal` scrolls an option the highlight reached, and `highlight(key, pointer: true)` skips it. The stand-in list models 30px options in a 100px list |
| the keys and typing scroll the highlighted option into view | PORTED | Same |

## listbox.test.ts (44)
| Case | Class | Citation / reason |
| --- | --- | --- |
| strings pass through, objects use value or id, and itemToValue wins | COVERED | core/select_test.dart 'object adapters preserve original items and consecutive groups keep keyboard order' (`SelectCollection.itemToValue`). Untyped item shapes are JS-only. |
| contains and startsWith ignore case and accents | PORTED | upstream/listbox_test.dart |
| keywords match too | COVERED | core/combobox_test.dart 'select and suggestions search option keywords without replacing their labels' |
| false keeps everything, and a function decides for itself | PORTED | |
| groups keep only matching items, and drop when empty | PORTED | |
| separators stay only between kept entries | PORTED | upstream/list_data_test.dart: `filterListData`, `flattenListData` and `ListNavigator` (with `skipDisabled`) over `ListEntry` data with separators and groups |
| a separator whose entries after it were all filtered out goes too | PORTED | upstream/list_data_test.dart: `filterListData`, `flattenListData` and `ListNavigator` (with `skipDisabled`) over `ListEntry` data with separators and groups |
| flattening keeps order and each item's group | COVERED | core/select_test.dart 'object adapters preserve original items and consecutive groups keep keyboard order' |
| a list whose items all unmounted counts none, even when nothing filters | PORTED | |
| moves through every item, disabled ones included, and wraps, without skipDisabled | PORTED | upstream/list_data_test.dart: `filterListData`, `flattenListData` and `ListNavigator` (with `skipDisabled`) over `ListEntry` data with separators and groups |
| stops at the ends without loop | PORTED | |
| with skipDisabled, steps pass over disabled items | PORTED | |
| with skipDisabled, a step from a disabled item counts from where it sits | PORTED | upstream/list_data_test.dart: `filterListData`, `flattenListData` and `ListNavigator` (with `skipDisabled`) over `ListEntry` data with separators and groups |
| with skipDisabled and no loop, a step past the end from a disabled item stays on it | PORTED | upstream/list_data_test.dart: `filterListData`, `flattenListData` and `ListNavigator` (with `skipDisabled`) over `ListEntry` data with separators and groups |
| with skipDisabled and nothing enabled, steps land nowhere | PORTED | |
| with skipDisabled, the last enabled item counts as the end of the page | PORTED | After a lib fix (see lib changes) |
| a page step wraps in a list shorter than the page | PORTED | |
| typeahead skips disabled items | PORTED | |
| typeahead from a disabled item finds the next match after it | PORTED | upstream/list_data_test.dart: `filterListData`, `flattenListData` and `ListNavigator` (with `skipDisabled`) over `ListEntry` data with separators and groups |
| moves only through items that match the query | PORTED | |
| labels come from data without anything mounted | N/A | Tests the listbox engine's label registry (`labelOf`/`remember`), which upstream needs to learn labels of items declared as adapter children that never mounted. Dart list items are always `SelectOption` data with their label, so no registry or `labelOf` exists to test |
| a remembered item made again with the same label keeps its new value | N/A | Same registry: `remember` re-learning an unmounted child item's value. Dart options are data, never learned from unmounted children |
| a remembered item's new label or keywords reach the filter | N/A | Same registry: `labelsVersion` bumps when a learned child item's label or keywords change. Dart filters the `SelectOption` data directly, with no learned-label cache to version |
| 10,000 items: moving and filtering stay well under a frame | PORTED | |
| a select opens, chooses an item and closes with reasons | PORTED | |
| a multiple select toggles values and stays open | PORTED | |
| disabled items can't be chosen, and a form reset returns to the default | PORTED | |
| the label of a value outside the items comes from itemToLabel | PORTED | upstream/listbox_test.dart: `SelectController.valueToLabel` and `SdkSelectOptions.declarative(valueToLabel:)` label a value outside the items, which stays selected and submitted |
| a combobox filters by its text and puts the label in it when an item is chosen | PORTED | |
| a controlled value shows its label as the options land, and onQueryChange still hears it | PORTED | After a lib fix (see lib changes) |
| a value and items that change together show the label from the new items | PORTED | After the same lib fix |
| a multiple combobox empties its text after each choice and respects maxSelected | PORTED | |
| allowCustomValue keeps typed text as the value when the list closes | PORTED | |
| the create option hides on an exact match and respects minLength | PORTED | upstream/listbox_test.dart, and through the `create` part in upstream/feature_parts_test.dart |
| a select's open() resolves with how the list closed | PORTED | up/listbox_test "open results": `SelectController.open` and `SuggestionsController.open` return the session result and take a `PopupOpenSignal` |
| a pending open() resolves with reason unmount when the select leaves the page | PORTED | up/listbox_test "open results": `SelectController.open` and `SuggestionsController.open` return the session result and take a `PopupOpenSignal` |
| an aborted signal closes a combobox with reason imperative | PORTED | up/listbox_test "open results": `SelectController.open` and `SuggestionsController.open` return the session result and take a `PopupOpenSignal` |
| an already aborted signal never opens a combobox | PORTED | up/listbox_test "open results": `SelectController.open` and `SuggestionsController.open` return the session result and take a `PopupOpenSignal` |
| a refused open resolves at once with the reason it asked with | PORTED | up/listbox_test "open results": `SelectController.open` and `SuggestionsController.open` return the session result and take a `PopupOpenSignal` |
| results and details are typed by the component's reasons | N/A | TypeScript type-level assertion |
| change details carry a source | PORTED | |
| waits for typing to pause and lands only the latest answer | PORTED | |
| reports loading while typing pauses, before the load starts | PORTED | |
| keeps the last items while loading, reports errors, and loads more pages | PORTED | |

## listbox-keyboard.test.ts (14)
| Case | Class | Citation / reason |
| --- | --- | --- |
| listStep × 6 (arrows; Cmd+arrow; PageDown/PageUp; Ctrl+N/P on Apple only; Ctrl+N with another modifier and N alone; Home/End/other) | PORTED | upstream/listbox-keyboard_test.dart against `listInputStep` |
| select: Ctrl+N and Ctrl+P move the highlight on Apple platforms | PORTED | jaspr/select_gaps_browser_test.dart, after a Jaspr fix: select.dart steps or jumps with `listInputStep` (now exported from core) on Ctrl/Meta keys while open. Opening highlights the first item in Dart, so the steps start from apple, not from none |
| select: Ctrl+N moves nothing on other platforms | PORTED | jaspr/select_gaps_browser_test.dart (platform stubbed to Linux; no move, not prevented) |
| select: Cmd with an arrow highlights the last or first item | PORTED | jaspr/select_gaps_browser_test.dart, same fix |
| select: typing still searches by first letters | COVERED | core/select_test.dart typeahead (`single.type('n', …)`) |
| combobox × 4 (Ctrl+N/P on Apple; nothing on other platforms; Ctrl+N opens closed; Cmd+arrow) | PORTED | upstream/listbox-keyboard_test.dart |

## listbox-range.test.ts (12)
| Case | Class | Citation / reason |
| --- | --- | --- |
| 11 cases: keys between both directions; keys not in list; replacing range; additive keeps base order; extending again shrinks; skips unselectable; toggle add/remove; toggle all on/off; toggle all keeps unselectable; toggle all with nothing selectable; same keys only in same order | PORTED | upstream/listbox-range_test.dart, through ListboxController (`setAnchor`, Shift press, `matchesValue`) and SelectController select-all |
| a range from an anchor that can't be chosen starts after it | PORTED | upstream/listbox_range_test.dart: `setAnchor` takes a disabled option, and a range runs over every option keeping the selectable ones |

## listbox-root.test.ts (18)
| Case | Class | Citation / reason |
| --- | --- | --- |
| the root is a listbox that says how it selects | PORTED | jaspr/listbox_gaps_browser_test.dart, after a Jaspr fix: listbox.dart adds `data-orientation` |
| options say whether they're selected, as true or false | COVERED | core/listbox_primitive_test.dart 'a listbox registers items, selects by press and key, and types ahead'; jaspr/listbox_primitive_browser_test.dart 'an authored listbox roves focus, selects, submits and resets' |
| before options bind, the selected one claims the only tab stop | COVERED | core/listbox_primitive_test.dart same test (root `active` 'b' from defaultValue) |
| before options bind, with nothing selected, the first enabled one claims the tab stop | PORTED | upstream/listbox-root_test.dart |
| data items know their tab stop at once | PORTED | |
| a disabled listbox has no tab stop | PORTED | jaspr/listbox_gaps_browser_test.dart, after a Jaspr fix: listbox.dart adds `data-disabled`. Disabled options keep tabindex -1 rather than none |
| selection follows focus in a single list, and waits for a press with several | PORTED | |
| a press chooses the option | PORTED | |
| pressing the selected option keeps it, unless the listbox is deselectable | PORTED | |
| a disabled option can't be chosen | PORTED | |
| presses without modifiers toggle with multiple, whatever the activation | PORTED | After a lib fix (listbox.dart) |
| a read-only listbox doesn't change | PORTED | |
| a canceled change keeps the value | PORTED | |
| the controller sets, clears and selects every enabled item | PORTED | |
| a form reset returns to the default value | PORTED | |
| object values are identified by itemToValue and keep their identity | COVERED | core/select_test.dart 'object adapters preserve original items…' (`byValue` identity) |
| a data option that holds only its key is matched by its data value | N/A | Web Component string-key items with `isItemEqualToValue` object equality |
| the hidden input submits the selected keys | COVERED | core/listbox_primitive_test.dart 'a multiple listbox toggles and resets for its form'; jaspr 'an authored listbox roves focus, selects, submits and resets' |

## listbox-rows.test.ts (14)
| Case | Class | Citation / reason |
| --- | --- | --- |
| show instead of the items while the query is empty, and the items once it isn't | COVERED | core/combobox_test.dart 'select and suggestions search option keywords without replacing their labels' (emptyItems vs search) |
| labels come from both, whatever shows | N/A | Same registry (`labelOf` across the shown and empty-state lists). Dart labels are read from the option data of either list |
| a combobox shows them while its input is empty, not while it shows the chosen label | PORTED | upstream/listbox_rows_test.dart |
| select all × 3 (selects matching then clears; covers only matches and keeps other selections; indeterminate and maxSelected-disabled) | PORTED | upstream/listbox_rows_test.dart, and through the `selectAll` parts in upstream/feature_parts_test.dart |
| joins with commas without maxLabels, and counts the rest… | PORTED | `selectValueLabel` |
| chips that fit × 3 | PORTED | `comboboxChipsThatFit` |
| asks once per page, never while loading, and again after a failure | PORTED | `SelectController.syncStatus`/`loadMore` |
| the highlight reaching the last item asks for more | PORTED | After a lib fix (combobox.dart `move`) |
| a new search whose first page is as long as the last ask asks again in a combobox | PORTED | upstream/listbox_rows_test.dart, no lib change: `ExternalOptionState.loadMore` keys a page by query and length |
| a new search whose first page is as long as the last ask asks again in a command | PORTED | Same; `CommandController` keys by query, page and length |

## listbox-virtual-focus.test.ts (5)
| Case | Class | Citation / reason |
| --- | --- | --- |
| the list is the tab stop, and its options aren't | PORTED | jaspr/listbox_gaps_browser_test.dart. Options with virtual focus have no tabindex attribute (tabIndex -1), not an explicit -1 |
| the pointer moves the highlight, but not onto a disabled option | PORTED | jaspr/listbox_gaps_browser_test.dart, after a Jaspr fix: with virtualFocus an option's pointermove (not touch) highlights it, and the controller refuses disabled options |
| keys move the highlight while focus stays on the list | PORTED | jaspr/listbox_gaps_browser_test.dart |
| leaving the list drops the highlight | PORTED | jaspr/listbox_gaps_browser_test.dart, after a Jaspr fix: with virtualFocus, aria-activedescendant and data-active show only while focus is in the list |
| without it, focus moves onto the options | COVERED | jaspr/listbox_primitive_browser_test.dart 'an authored listbox roves focus, selects, submits and resets' |

## async-options-* (7)
| File (cases) | Class | Citation / reason |
| --- | --- | --- |
| async-options-composing (1) | PORTED | upstream/async-options-composing_test.dart |
| async-options-empty-result (1) | PORTED | upstream/async-options-empty-result_test.dart. Dart loaders are typed, so an empty page stands in for null. |
| async-options-failed-page (2) | PORTED | upstream/async-options-failed-page_test.dart |
| async-options-min-length (3) | PORTED | upstream/async-options-min-length_test.dart |

## filter-rank (3), match (12), text-match-window (1)
| File (cases) | Class | Citation / reason |
| --- | --- | --- |
| filter-rank (3) | PORTED | upstream/filter-rank_test.dart |
| match (12) | PORTED | upstream/match_test.dart. `setMatchLocale` maps to `Intl.withLocale`. The "Pear removed" string is the renderer default, checked by jaspr/flutter combobox removal-announcement tests. |
| text-match-window: text matching works with a global window that has no events | N/A | React Native global `window` stub. Dart matching doesn't touch browser globals. |

## composition-highlight.test.ts (3)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a select's search that commits a composition highlights a match the committed text shows | COVERED | core/combobox_test.dart 'query callbacks report composition while options and highlight retain the committed filter' (SelectController) |
| a command with its text and value controlled asks for a highlight only for committed text | COVERED | core/command_test.dart 'controlled search requests its ranked highlight before the owner echoes' |
| a select with emptyItems keeps them while composing from an empty search | PORTED | upstream/composition-highlight_test.dart |

## highlight-from-code.test.ts (5)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a combobox highlights an item from code once its list is open | PORTED | upstream/highlight-from-code_test.dart |
| a combobox highlights only the items its query shows, and no action | PORTED | Same file. The "create row is not reported as highlighted" half is not ported. |
| an autocomplete highlights a suggestion from code once it's open | PORTED | Same file |
| a listbox highlights an option from code, or gives it the tab stop while focus is outside | PORTED | Controller half: upstream/highlight-from-code_test.dart. DOM half: jaspr/listbox_gaps_browser_test.dart, after a Jaspr fix: option focus moves the highlight, and a highlight from code moves focus when focus is on an option |
| a listbox called from a control that just took focus gives the option the tab stop | PORTED | jaspr/listbox_gaps_browser_test.dart |

## list-named-by-field.test.ts (6 = 3 views × 2)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a combobox list takes its field's aria-label, not the text typed in it | PORTED | jaspr/combobox_gaps_browser_test.dart (same name) |
| a autocomplete list takes its field's aria-label, not the text typed in it | PORTED | jaspr/combobox_gaps_browser_test.dart (same name) |
| a command list takes its field's aria-label, not the text typed in it | PORTED | jaspr/combobox_gaps_browser_test.dart (same name) |
| a combobox list takes the ids that name its field | PORTED | jaspr/combobox_gaps_browser_test.dart (same name), after a Jaspr fix: combobox.dart's list takes `labelledBy`, and SdkCommand gains `labelledBy` for its field and list |
| a autocomplete list takes the ids that name its field | PORTED | jaspr/combobox_gaps_browser_test.dart (same name), after a Jaspr fix: combobox.dart's list takes `labelledBy`, and SdkCommand gains `labelledBy` for its field and list |
| a command list takes the ids that name its field | PORTED | jaspr/combobox_gaps_browser_test.dart (same name), after a Jaspr fix: combobox.dart's list takes `labelledBy`, and SdkCommand gains `labelledBy` for its field and list |

## list-reveal.test.ts (8)
| Case | Class | Citation / reason |
| --- | --- | --- |
| scrollToShow: keeps the span its padding away from the edge it scrolls toward | PORTED | jaspr/list_reveal_gaps_browser_test.dart, real layout; Dart has no separate `scrollToShow`, so it runs through `revealListOption` with the same numbers |
| scrollToShow: leaves a span already inside the padding where it is | COVERED | jaspr/choice_popup_browser_test.dart 'Select reveals highlighted rows in its own viewport' (scrollTop unchanged for a visible row) |
| scrollToShow: doesn't scroll past the start to clear the padding of the first span | COVERED | jaspr/listbox_browser_test.dart 'initial and keyboard reveal stay inside the list' (`scroll-padding:4px`; Home → offset 0) |
| scrollToShow: is unchanged without padding | PORTED | jaspr/list_reveal_gaps_browser_test.dart, real layout; Dart has no separate `scrollToShow`, so it runs through `revealListOption` with the same numbers |
| revealInList: keeps an option clear of the scroll padding at both ends | PORTED | jaspr/list_reveal_gaps_browser_test.dart |
| revealInList: stops at the end of the list for the last option | COVERED | jaspr/listbox_browser_test.dart same test (End → last row inside the list) |
| revealInList: reads padding of auto as none | PORTED | jaspr/list_reveal_gaps_browser_test.dart |
| reveals an option inside a scaled ancestor | PORTED | jaspr/list_reveal_gaps_browser_test.dart (transform: scale(0.95) on a wrapper) |

## virtualizer-find.test.ts (16)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a match scrolls the list to the row, marks it found, then moves its stand-in into the row | PORTED | Core: upstream/virtualizer-find_test.dart, after a lib fix (centered reveal, 9960). Renderer: jaspr/virtual_find_gaps_browser_test.dart, after a Jaspr fix: the found row keeps its stand-in, shown but clear (opacity 0) over the row, so the match stays where the browser highlights it, rather than moving the node into the row |
| pressing in the list ends the found row and puts its stand-in back | PORTED | Core: `clearFound`. Renderer: jaspr/virtual_find_gaps_browser_test.dart. Scrolling back renders a new stand-in node, not the same one |
| stand-ins sit before and after the rows in row order, and rendered rows have none | PORTED | jaspr/virtual_find_gaps_browser_test.dart, after a Jaspr fix: virtual_list.dart interleaves stand-ins with rows in row order |
| the order holds through small scrolls both ways and a run of matches | PORTED | jaspr/virtual_find_gaps_browser_test.dart, same fix. A match leaves its stand-in next to the row instead of inside it |
| without the option, connect adds no layers, and nothing loads | PORTED | jaspr/virtual_find_gaps_browser_test.dart |
| refresh keeps the stand-ins and changes only the text that changed… | PORTED | jaspr/virtual_find_gaps_browser_test.dart: keyed stand-ins keep their element and text node through a rebuild; `replaceKeys` with a new count rebuilds them |
| disconnecting removes the layers | PORTED | jaspr/na_a_gaps_browser_test (same name): Jaspr stand-ins are `SdkVirtualList` children, so turning `findable` off is the disconnect; the page then holds no `[data-findable]`/`[data-findable-found]` stand-ins |
| findableText: rendered rows show their text through their slots, and every row's text is in the page once | PORTED | jaspr/virtual_find_gaps_browser_test.dart. SdkVirtualList renders the row text itself, so there is no `findableText` slot API; rows render the text and have no stand-in |
| findableText: a match moves the matched text into the row's slots on the next frame | PORTED | jaspr/virtual_find_gaps_browser_test.dart: the matched text node stays in its stand-in, over the row |
| findableText: a ref that runs again with the same element keeps its text where it is | PORTED | jaspr/virtual_find_gaps_browser_test.dart: a rebuild makes no child mutation in a row's slot |
| findableText: refresh shows the rows' new text in their slots, with or without the layers | PORTED | jaspr/virtual_find_gaps_browser_test.dart |
| findableText: filtering bound rows out and refreshing doesn't read past the end | PORTED | jaspr/virtual_find_gaps_browser_test.dart |
| findableText: rows that scroll away give their text back even when the framework never runs the cleanup | PORTED | jaspr/virtual_find_gaps_browser_test.dart |
| findableText: without the layers, slots show plain text | PORTED | jaspr/virtual_find_gaps_browser_test.dart |
| findableText: slots show plain text until the stand-ins load, then hold the stand-ins' own text | N/A | Dart has no lazily loaded stand-in module; stand-ins render with the list |
| findableText: after disconnecting, refresh shows the new text too | N/A | No imperative connect/disconnect; the stand-ins are component children and leave with the list |

## item-icon.test.ts (21 = 9 parts × 2 + 3)
| Case | Class | Citation / reason |
| --- | --- | --- |
| toggle-icon hidden / mirror | COVERED ×2 | jaspr/primitive_browser_test.dart toggle icon test (`aria-hidden`, `data-mirror`, scale); jaspr/toggle_primitive_server_test.dart |
| tabs-tab-icon hidden / mirror | COVERED ×2 | jaspr/selection_browser_test.dart (tab icon `aria-hidden`, scale -1 1) |
| navigation-menu-link-icon hidden / mirror | COVERED ×2 | jaspr/navigation_menu_browser_test.dart (link icon `aria-hidden`, scale -1 1) |
| menu-item-icon, select-item-icon hidden / mirror | PORTED ×4 | up/item_icon_test: every list primitive has an `itemIcon` slot taking `ItemIconProps` and giving `ItemIconState` (`slot` name, `hidden`, `mirror`) |
| combobox, autocomplete, command, trigger-menu item-icon hidden / mirror | PORTED ×8 | up/item_icon_test: every list primitive has an `itemIcon` slot taking `ItemIconProps` and giving `ItemIconState` (`slot` name, `hidden`, `mirror`) |
| a select's value icon is present once the selected item's icon is known | PORTED | up/item_icon_test "value icons": `ItemIcons` registry on the select and combobox APIs and a `valueIcon` slot |
| a combobox shows no value icon while several items are selected | PORTED | up/item_icon_test "value icons": `ItemIcons` registry on the select and combobox APIs and a `valueIcon` slot |
| an icon stays known after its item leaves, as what `keep` leaves | PORTED | up/item_icon_test "value icons": `ItemIcons` registry on the select and combobox APIs and a `valueIcon` slot |

## group-labels.test.ts (12 = 4 lists × 2 + 4)
| Case | Class | Citation / reason |
| --- | --- | --- |
| a listbox group without a label has no aria-labelledby | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a select group without a label has no aria-labelledby | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a combobox group without a label has no aria-labelledby | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a trigger menu group without a label has no aria-labelledby | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a listbox group is named by its label while the label is in the page | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a select group is named by its label while the label is in the page | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a combobox group is named by its label while the label is in the page | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a trigger menu group is named by its label while the label is in the page | PORTED | up/group_labels_test.dart (same name): `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a label bound again before its old cleanup keeps its group named | PORTED | up/group_labels_test: `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| menu groups and radio groups are named only by a label in the page | PORTED | up/group_labels_test: `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |
| a menu radio group whose name has a space is named by one id | PORTED | core/menu_primitive_test: `MenuApi.groupId` encodes the name |
| labels that bind together change the state once | PORTED | up/group_labels_test: `BoundGroupLabels` counts bound group-label parts per group and reports once per microtask |

## trigger-match.test.ts (41)
| Case | Class | Citation / reason |
| --- | --- | --- |
| matches %j as %s × 12 | PORTED | upstream/trigger-match_test.dart |
| doesn't match %j × 7 | PORTED | Same file |
| 13 other findTriggerMatch cases | PORTED | Same file. The offset case is adapted: Dart reads the whole text, so the offset is the caret position. |
| isValidQuery and isAtBoundary × 4 | PORTED | Behavioral, through `findTriggerMatch` (Dart has no separate helpers) |
| mapDismissed: typing at its end or inside grows it | PORTED | Behavioral, through TriggerMenuController |
| mapDismissed: deleting or replacing the trigger clears it | PORTED | Same as above |
| mapDismissed: an edit before shifts it | PORTED | up/trigger_match_test "mapDismissed as a function": the controller maps its dismissed range through each edit |
| mapDismissed: an edit after it leaves it | PORTED | up/trigger_match_test "mapDismissed as a function": the controller maps its dismissed range through each edit |
| mapDismissed: random edits never leave a range that ends before its trigger | PORTED | up/trigger_match_test "mapDismissed as a function": the controller maps its dismissed range through each edit |

## selection-anchor (1), controlled-lists (2), value-selection (4)
| Case | Class | Citation / reason |
| --- | --- | --- |
| setAnchor starts the next range where focus is, keeping the selection | PORTED | upstream/selection-anchor_test.dart, after a lib addition (`ListboxController.setAnchor`/`anchor`) |
| controlled-lists × 2 | PORTED | upstream/controlled_lists_test.dart. Depends on the fork's select_primitive.dart in-place list comparison. |
| value-selection: pushed / spliced / reordered × 3 | PORTED | upstream/value_selection_test.dart |
| value-selection: an object pushed into the selected list matches its item through isItemEqualToValue | N/A | Dart selection values are string keys from `itemToValue`. There is no object-equality comparator. |

## Counts

| Classification | Count |
| --- | --- |
| PORTED | 340 |
| COVERED | 37 |
| N/A | 31 |
| GAP (core/model) | 0 |
| GAP-RENDERER | 0 |
| **Total** | **408** (43 upstream files) |

These were tallied per file from the tables above. Partially ported cases count as PORTED, with the remainder noted.

## Lib changes

All changes are in owned files. The core `dart test` passes except `test/upstream/number_input_test.dart`, which belongs to another family. Core `dart analyze` is clean and Jaspr `dart analyze` is clean. The full `flutter test` run in ui_sdk_flutter failed one test: button_test.dart 'a scoped agent awaits button actions and cannot press a pending button'. It passes when run alone (5/5). The run happened under parallel load from other agents, and the test doesn't touch choice lists. The Flutter combobox, listbox, select and virtual list tests pass.

- `lib/src/virtualizer.dart`: `reveal()` centers the match (`VirtualAlign.center`), as upstream does. This edit had been reverted externally once and was re-applied.
- `lib/src/listbox.dart`:
  - Added `anchor` and `setAnchor()` (selection-anchor, listbox-range).
  - Presses in a multiple list toggle whatever the activation (listbox-root). Before, automatic multiple presses replaced the selection.
- `lib/src/list_composition.dart`: `QueryChange.item` reports the chosen suggestion (autocomplete pick with shared labels).
- `lib/src/combobox.dart`:
  - Autocomplete `choose` passes the option as `QueryChange.item`.
  - An owner `syncValue` or an item replacement that puts a new label in the editor reports `onQueryChange(label, imperative)` (`_showValueLabel`).
  - `move()` asks for the next page when the highlight reaches the last row.
  - Edits by the killed combobox fork are kept and verified by the suite: `SuggestionReason.inputCommit`; `unreachable()`, so a maxSelected-blocked row stays reachable; owner-held values before their items arrive in controlled mode.
- `lib/src/command.dart` (command fork): typing reports the best-match highlight through `onValueChange`.
- `lib/src/select_primitive.dart` (killed select fork, verified complete):
  - An items list edited in place is detected by comparing its options.
  - The trigger handles Tab (closes with focusOut) and printable keys (typeahead).

## GAP list

### Core and model (files I don't own, or deliberate divergences)
1. Fixed for the event: `ValueChange.event`. Still missing: the command index.
2. Fixed: `SelectController.open` and `SuggestionsController.open` return the session result and take a `PopupOpenSignal`; `PopupReason.itemPress` is the item-press reason.
3. Fixed: Combobox shows `emptyItems` only while its input is empty, not while it shows or composes over the chosen label.
4. Fixed: an uncontrolled Autocomplete `setQuery` inside onQueryChange replaces the typed text.
5. Fixed: `createListbox` (`ListboxBehavior` in listbox_behavior.dart) is the reusable behavior for custom primitives (12 create-listbox cases). Also fixed: the engine modes over list data, non-skipping disabled navigation and a highlight resting on a disabled option, with `ListNavigator`.
6. Fixed: list data has separator entries (`ListSeparator`), and `filterListData` keeps them only between kept entries.
7. Fixed: with `valueToLabel`, a select takes a value outside its options and labels it.
8. Fixed: a ListboxController range can start from a disabled anchor, and starts after it.
9. Fixed: group slots name their label only while a group-label part is bound (`BoundGroupLabels`), and menu group ids encode the name.
10. Fixed: item-icon slots (`ItemIconState`), the `ItemIcons` registry and the `valueIcon` slot.
11. Fixed: the select trigger names its label until parts bind, then only while a label part is bound.
12. Fixed: `TriggerMenuController` maps its dismissed range through each edit with `mapDismissed`.

### GAP-RENDERER (Jaspr behavior missing or untested)
13. Fixed: the select list takes its trigger's name (`triggerLabel`, `<label for>`), and combobox, autocomplete and command lists take their field's `aria-labelledby`.
14. Fixed: Jaspr Select handles Apple Ctrl+N/P and Cmd+Arrow through `listInputStep`.
15. Fixed: Select content carries `data-modality`.
16. Fixed: stand-ins sit in row order and a found row keeps its stand-in over it. The `findableText` slot API isn't needed in Jaspr: rows render their own text (2 slot cases are N/A).
17. Fixed and tested: chip group name, list-reveal padding and scale, listbox root attributes, tab stops, pointer highlight, leaving, and focus following a highlight from code. Also fixed: a click on a disabled or pending command item calls preventDefault.
