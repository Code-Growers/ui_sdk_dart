# Upstream review through 3496a33

The catalogue is now pinned at `3496a33`: [UPSTREAM.md](../UPSTREAM.md) and the Dart primitive schemas are generated from it. This review records the upstream commits from the earlier pin at `3fe7192` up to it. The first sections cover the 60 commits through `941398e`, and the later sections cover the rest. [Upstream comparison](https://github.com/vercel-labs/ui/compare/3fe7192e00cc14700ac9a29b4e4776e7467df84d...3496a3354f0b138a6e10cd1225f379454d4bdfdc)

## Covered in Dart

| Upstream | Dart behavior |
| --- | --- |
| `a91eb90`, `83e116e` | Jaspr observation excludes private text from discovered accessible names, including references into protected DOM. |
| `78a66e3`, `0e2ca5b` | Agent toggle-group writes honor the individual toggle callback and refuse releasing a disabled pressed member. |
| `eb1a0ac`, `0118f40` | Jaspr Trigger Menu recognizes shadow-root focus and refuses writes to read-only fields. |
| `0c63e51` | Jaspr modal isolation preserves inert state that the page sets while the modal is open. |
| `d6535c8`, `7157307` | Token Input preserves the caret when a change is canceled or the same value is written back. |
| `abed07b`, `a14cbce` | Tree resolves exact keys and unique folded labels across known branch data, including collapsed descendants. Snapshots list mounted rows in display order. Expansion refuses a leaf. |
| `6d432b0` | Searchable Select highlights newly arrived matches and preserves manual highlight while its item remains available. |
| `02a1369`, `26ef55a` | Number Input's observed numeric field rejects nonnumeric values. Carousel's observed page setter requires an integer. |
| `1c51135`, `60c2384` | Agent steps support expectations, and a refused mutation reports a refused step. |
| `a3bc191` | Jaspr reads the DOM's native labels collection on supported native control elements. |
| `c6d8fea`, `437655d` | The built-in Jaspr Command renders the search input with its referenced list. Select renders its filtered data set. Independently authored slots are outside this coverage. |
| `b2711e7` | Jaspr Menu, Dialog, Drawer, Popover, Hover Card, Tooltip, Select, and Date Picker check their live opening controls. Combobox and Autocomplete open from their enabled text input. |
| `7aefd18` | Agent layout writes and panel collapse or expansion respect locked Resizable handles. This landed after dev.3. |
| `2291c8c` | Waterfall refuses agent selection of an unknown span ID and retains the current selection. |
| `01f5485`, `919ea82` | Agent Token Input validates every segment before replacing content. Image Cropper requires finite numeric edges before it applies crop bounds. |
| `21919d1` | Shortcut hints use Apple modifier order. This landed after dev.3. |
| `6c7715a` | Rating controller and agent writes validate the score against the star step. Close fractional values resolve to the rendered radio score. |
| `1b9191a` | Navigation Menu queries list visible panel triggers in DOM order. Actions accept an exact panel ID or a unique case- and accent-insensitive trigger label. Hidden or disabled panels and standalone links are excluded from activation. |
| `87353ee`, `795748d` | A pending current Tree item reveals its ancestors when its data arrives. Controlled expansion requests go through the owner. Dart represents branches with child data, including an empty child list for a lazy branch. |
| `1c5bbbf` | Tree, Waterfall and Resizable accept an expand or collapse that already has the requested state. Agent calls refuse malformed targets, expansion of leaves, collapse of a fixed panel and unknown panel IDs or indices. Repeated actions skip change callbacks. |
| `1991657` | Virtualizer batches measured extents and shifts offsets after the earliest changed row. The 100,000-row regression test verifies that measurements make zero additional estimate calls. |
| `35162ea` | Searchable Select, Combobox, Autocomplete and Command use the visible empty message as the live region for a search with no matches. With no empty part, the result count announces the empty search. |
| `021d538` | Chrome and Firefox verify that a Jaspr text editor and a checkbox proxy bound inside an inert template reset exactly once after a live form adopts them. A canceled or unrelated reset preserves their values, and unmounting removes the listeners. |
| `51bada0` | Jaspr date and time segments expose their type for styling. The example stylesheet keeps the selected text and placeholder in the focused segment’s foreground color. Chrome and Firefox verified the built example with a conflicting page selection color. |
| `add5b6a` | A Jaspr carousel measures and repositions its current page when a resize scroll precedes its ResizeObserver. Chrome and Firefox verify that the same slide remains aligned and no extra page change fires. |
| `708ac1d` | Chrome and Firefox open eight nested Jaspr popovers in parent-first order. Each panel enters the native top layer once, and Escape closes the deepest panel. |
| `0227ad1` | Jaspr positions a Select panel on opening whether it was already hidden in the page or mounted open. Chrome and Firefox verify matching alignment and no animation inspection when no completion listener is registered. |
| `2c51e5d` | Tree selection, expansion and checks, and Command page paths accept a single string as one entry. Malformed input is refused before callbacks. Chrome also covers single-string writes and atomic refusal for multi-select, Combobox, Listbox, Accordion, Checkbox Group and Toggle Group. Resizable accepts comma-separated layout text through its option parser and preserves disabled handle boundaries. Custom primitives can declare a list text parser with `SchemaField.parsedList`. Plain list setters receive a singleton for a scalar string and refuse other scalar values before invoking the API. |
| `cc2582e` | Jaspr observation reads labelled sections and fieldset legends from each binding’s rendered element. Native controls, text inputs, controller views and custom primitives support section-qualified actions. Chrome and Firefox verify duplicate labels, a renamed legend, and private text inside a legend. |
| `12af339` | A Jaspr custom wizard takes its name from its navigation part and retains it across step changes. A custom popup can use its hidden panel’s accessible name when its trigger is unnamed. Chrome and Firefox cover both cases and exclusion of private panel names. |

## Applicable gaps

| Upstream | Remaining verification or implementation |
| --- | --- |
| `433b764`, `8f985e9`, `c29512e` | Jaspr browser tests cover duplicate radio and checkbox group labels inside fieldsets, including private legend descendants. Radio, checkbox and toggle groups resolve names from live label references. Single-item trees and accordions take their root name, and protected references are excluded. Unnamed radio and checkbox groups inherit the nearest field set’s legends. Jaspr preserves authored labels and references, and Flutter updates the group semantics and observation name when a legend changes. Combobox and Autocomplete snapshots expose the empty field’s editor placeholder and omit it when a value is committed. Flutter also renders the placeholder in the inline and modal editors. SDK text inputs, textareas and marked native text fields also expose their empty-field hint. Browser tests change the placeholder and privacy attributes on mounted editors. Jaspr Dialog follows changes to its rendered title, falls back to one trigger or the named panel, and excludes private text. Jaspr Popover follows changes to its explicit panel label and can fall back to a unique trigger. Chrome and Firefox verify that multiple triggers leave the component unnamed when the panel label is removed. |
| `9945702`, `0f7dffc`, `df2999f` | Jaspr snapshots and queries follow live document order, including nested components, marked native controls and controls moved into nested shadow hosts. Flutter snapshots follow widget tree order across keyed moves, keeping parent controls before their children and preserving refs. Jaspr Listbox snapshots list visible options in DOM order before applying the item limit. Options with `display: contents` count as visible when a child is shown. Private children and panels animating out do not make a choice visible. A query within the list can still retrieve its complete option data. Tabs expose rendered choices and accept an exact value or a unique folded accessible label. Jaspr follows live DOM order and availability. Flutter reads mounted labels and excludes decorative tab icons. Radio-backed controls in both renderers report available choices in layout order. Radio groups and segmented controls resolve a unique label or serialized key to the original typed value. Ratings retain their numeric score parser. Listbox, Select and Combobox accept exact option values and unique folded labels in the same multi-selection. Combobox preserves committed choices across result pages and accepts unmatched text when custom values are enabled. Ambiguous, repeated, disabled, or unknown choices refuse the whole write. Accordion choices use trigger labels. Single-section and bulk actions respect trigger availability, and a multi-section write validates every entry before applying the selection. Every other component that lists items for agents follows rendered order. Composed toggle groups follow moved toggles in the DOM and keyed widget moves in Flutter. Select (including option groups), Combobox, Menu (without separators), Command (grouped and ranked results) and Flutter Navigation Menu list items in the order shown. Jaspr Navigation Menu and Tree already follow DOM order. These cases are covered by `agent_item_order_browser_test.dart` and `agent_item_order_test.dart`. The controller-built Toggle Group and Checkbox Group expose no item list. Dialogs, popovers and menus resolve the current list or table row from the opening trigger, including when two rows supply the same payload. A popup with triggers in several rows belongs to the opening trigger's row while open and has no row while closed. This includes dialogs, alert dialogs, drawers, popovers, tooltips, hover cards and menus. A step that targets another row cannot reach it, as covered by `shared_popup_row_browser_test.dart` and `shared_popup_row_test.dart`. Select, Combobox, Date Picker and other choice popups have one trigger inside their own root. Custom primitives keep their parts under the host, so their triggers cannot span rows. Dart has no `elementOf`. A trigger menu whose triggers carry its items is placed at its editor, not at its closed portalled popup. It appears in page order before its editor, with the editor's row (Chrome). Flutter exposes record labels through `SdkObservationRow`. Jaspr native controls, SDK editors, controller views and custom primitives accept a target combining the control label and row text. Flutter SDK controls and custom primitives use the nearest supplied record label. Matching respects word boundaries and folds accents and German sharp S. A row-targeted action rechecks the owner after approval. |

## Upstream-specific changes

| Upstream | Scope |
| --- | --- |
| `941398e`, `09b5f96` | Solid stores and spread-based hydration. |
| `b5468c6`, `868e338` | Angular integration and slot attribution. |
| `fbf3903`, `6965fac` | Svelte part state and Vue menu indicators. |
| `aa3aa41`, `a131f02`, `b74a47e` | Upstream Web Component parser properties, part ownership and removed-node attributes. |
| `c6f7103`, `9e68edf`, `4f5659e`, `c448165`, `e93ba31` | JavaScript package versions, publishing workflow and documentation analytics. |

## Changes after the reviewed range

The next comparison target is upstream main at `aba5a0ef85cc9eab6c55b237b4012e36c406a380` (December 2, 2026). The entries below cover individual changes in that range. [Upstream comparison](https://github.com/vercel-labs/ui/compare/941398eca5e21ec443cfa6083d3e0c106e4ebc1b...aba5a0ef85cc9eab6c55b237b4012e36c406a380)

| Upstream | Dart behavior |
| --- | --- |
| `4356e0d` | Controlled selections accept a current value and a separate form-reset default. Chrome and Firefox verify the submitted segment after a rejected and accepted reset. Flutter verifies the form’s current checkbox and segment before and after the owner applies its default. Other controller-backed Flutter fields use the same reset lifecycle. |
| `b649bcac` | Jaspr popover backdrop parts cover the viewport with only a background color. The default uses a CSS layer so applications can override the bounds. |
| `87c5cf19` | Custom primitive parts declared with a key property derive a string id from the supplied item. Both renderers preserve the original item for its builder and give descendants the derived id. A primitive can override the default with its mounted API. |
| `16bf264` | Jaspr and Flutter tabs, radios and segmented controls leave Alt-arrow navigation to the browser or operating system. Ordinary arrow keys continue to move focus and selection according to the control’s activation mode. |
| `dc96653` | Shortcut alternatives share one handler. ARIA lists every combination and the hint displays the first. In a text editor, the default accepts a command modifier, and explicit `allowInInput` enables or suppresses all alternatives. |
| `4a222ce` | Scroll Area keeps a viewport with no overflow out of the tab order. An overflowing viewport supplies a stop while it has no focusable content. Chrome and Firefox cover resizing, adding and disabling controls, inert content, and an authored tab index. |
| `b0c2c58` | `matchesSheet()` exposes the same media query that Jaspr and Flutter web popups use on open. The browser test changes the query result during an open Combobox and checks the next opening. |
| `b751b37` | Jaspr OTP accepts field attributes on its native editor, including busy and invalid state, labels, descriptions, details and error references. |
| `8982b2b` | The shared canvas viewport supports screen and canvas coordinates, clamped pointer-centered zoom, fitting a box and revealing it with padding on each side. The Jaspr surface supports wheel and keyboard zoom, drag and pinch, and panning over a control with Space or the middle button. Chrome and Firefox cover drag-click suppression and ordinary button activation. An optional scrollable surface converts native scrolls into pans. Chrome and Firefox verify offscreen targets in both text directions. The Flutter surface supports mouse, touch and trackpad navigation, preserves child activation and reveals offscreen keyboard focus. |
| `9927d10` | The shared move controller previews grouped drags with snap guides, preserves committed positions on cancellation, applies bounds and grid on drop, and supports Alt-arrow nudges. Chrome and Firefox exercise the Jaspr move item through a grouped drag, release, Escape, click and keyboard nudge, including its movement announcement. Flutter tests verify the same group preview, cancellation and keyboard commit, including a drag shorter than a typical tap tolerance. The core resize controller supports eight handles, constrained aspect ratios, snap guides and drawing from an empty surface in any direction. Chrome and Firefox verify Jaspr drawing from empty space, an edge handle nested in a movable box, cancellation, keyboard changes and the committed size announcement. Flutter tests cover drawing a square from a reverse drag, edge and body dragging, Escape and keyboard changes through the same controller. |
| `a63e8f3` | Hidden slides leave page groups, loop order and accessible position counts. Chrome and Firefox verify that showing a slide restores its original position and DOM node. Flutter supports explicit visibility changes through `setVisibleSlides` for fixed and measured pages. |
| `e23306f` | Menus accept an accessible panel name per depth. Jaspr uses the opening trigger as the default name and follows live changes to the panel’s `aria-label`. A sheet retains the parent item’s name after drilldown. Flutter tests cover changing and clearing a panel name while a detached trigger’s menu is open. |
| `e1009a7` | Jaspr disclosures measure the rendered children when closing and preserve the exit size through the animation. Chrome and Firefox verify adding a row before or after requesting the close in one update. Flutter’s size transition lays out the updated child and folds from its new height. |
| `24a5262` | Date Picker reads localized numeric, compact and named-month dates, native digits and named era years. The parser checks Japanese era transition days and recognizes Hawaiian short month names. Jaspr submits the ISO value from a Japanese editor, and Flutter validates and saves German input. Against the upstream parser and formatter, 4,613 comparisons matched for October 16, 2026 across 659 locale and calendar combinations. Date Picker inherits the nearest HTML language in Jaspr and the ambient Flutter locale. Untouched text reformats on a Flutter locale change and an unfinished edit stays in the field. The selected-date and range trigger names use full dates. Calendar day cells and weekday headers use localized spoken names. Direct comparisons with the upstream formatter matched for 52,400 full dates and 170,300 day numbers and weekday names. |
| `efc9b6b` | Private checkbox and toggle groups redact selected values and child labels. A replacement checks every member after authorization and refuses uniformly when any member is disabled. Browser tests change the ancestor privacy marker and native or ARIA disabled state during approval. |

## Upstream main through f59feea

This section covers the 102 commits from `aba5a0e` through `f59feea` (December 6, 2026). [Upstream comparison](https://github.com/vercel-labs/ui/compare/aba5a0ef85cc9eab6c55b237b4012e36c406a380...f59feeae7bce840df045dd9ea57f2fa475986001)

### Covered in Dart

| Upstream | Dart behavior |
| --- | --- |
| `ff41230` | `PopupSide` and `DrawerSide` accept `inlineStart` and `inlineEnd`, which resolve like `start` and `end` in either direction. A Jaspr drawer writes `data-side="inline-start"`. |
| `31b4371` | Jaspr exports `uiSdkLayerCss`, a stylesheet for the start of the page head that declares the `ui-sdk` layer and carries the hidden-part and mirrored-icon rules. Chrome verifies that application layers win and that a hidden part stays hidden when a class sets `display`. |
| `29dd15f` | `CalendarWeekdayFormat.twoLetter` gives two-letter weekday headings, falls back to short names where two letters would repeat, and cuts between whole characters. |
| `2433a83` | The carousel root state reports `canPrevious` and `canNext`. `CarouselController.subscribe` hears attachment, changes and detachment. |
| `2276079` | `SliderThumbAlignment.edge` keeps thumbs inside the track in core, Jaspr and Flutter, without measuring, and maps presses onto the thumb's travel. |
| `e5c01c9` | Select renders scroll up and down arrows in both renderers. The select primitive also exposes `scrollUpArrow` and `scrollDownArrow` parts with their direction, list id and open state. |
| `0a109e9` | Drag auto-scroll keeps scrolling the last scroller past its edge, reports each scroller's scrolled distance and accepts an inset per scroller. |
| `34f9f87` | A primitive runs its option sync once per update, so a sync that copies an option settles with a listener that writes state. |
| `c58c9d0` | `TokenInputController.holdSubmit` lets an open trigger menu hold the editor's Ctrl or Cmd+Enter submit in both renderers. |
| `ce1138f` | The Jaspr token editor places the caret at an editor position after a token and rebuilds its value after `compositionend`, so it has no anchor text to map. A Chromium input method is not driven from tests. |
| `c01fbea` | Both renderers announce every token an edit inserts, compared by token id. |
| `e33b011` | `TokenInputController.insert`, `replacePending` and a trigger menu's choice give a lone token a space after it unless whitespace follows, with the caret after the space. A raw `replace`, undo and `setValue` insert content as given. |
| `e3570ae` | A clicked Jaspr disclosure trigger takes focus with `focusVisible: false`. |
| `b8d3fbb` | A step naming a label shared by a tooltip and the component whose trigger it sits on (a Button, popover or menu trigger) goes to that component, and a closed tooltip there is left out of the Jaspr snapshot. Flutter supplies no trigger identity and is unchanged. |
| `e34eb88` | Keys a picked-up Jaspr reorder, tree or transfer row swallows stop propagating to page shortcuts. A modified key keeps its browser default. |
| `1c7a88f`, `71f0d11` | A tree move refuses a slot where `maxDepth` leaves no fitting depth, and a held row stays under its parent and after its sibling when the owner changes the rows. |
| `4e2314f` | Jaspr keeps focus on the control that called `move()` inside an item, or on the item when that control becomes disabled, for reorder, tree and transfer. |
| `2477665`, `a86570a` | A restored mixed parent checkbox leaves the group's value alone. Checking or unchecking all drops values outside the group and keeps disabled ones. |
| `f06c87f` | Jaspr's modal touch guard reads the touched element through `composedPath` across shadow hosts. |
| `6f2d219` | Agent snapshots list registered controls afresh on every call, so a page remounted in the same task appears. |
| `fff7a4b` | Behind a Jaspr modal, quiet live regions and calendar headings (`data-slot="calendar-heading"`) become inert. |
| `00917af` | Reorder reads an item's disabled state live, so an item enabled after it renders can be picked up. |
| `0eb1aad` | `DrawerController.measureContent(size, follow:)` lets a Jaspr drawer follow its content's own size transition instead of sliding after it. Flutter content has no CSS transition to follow. |
| `78c7463` | A Jaspr tree group removed during its exit starts closed when it returns. |
| `7e9d0d3` | Edge resize handles take Home and End to the size limits and Page Up and Page Down by the large step. |
| `9967c06` | A menu's agent name is its required label whether it opens from a trigger or a context area, open or closed. Dart does not take the name from the content's `aria-label`. |
| `91532d5` | The toast region stays above other persistent layers in both renderers. Jaspr exports `bindPersistentLayer` and Flutter exports `PersistentOverlay` for application layers. |
| `183f43b` | Menu, Command and Tree actions and `onSelect` report how the item was chosen, including an agent's press. |
| `b09bde7` | Jaspr reads final focus after the owner's rebuild, so a close through `open` uses a final focus target set in the same change. |
| `4e83354` | A step that sets a value the component already holds passes and says so. Any other action that changes nothing fails with the reason, with the current value when the component reports one. `PrimitiveDefinition.agentReads` lets an image cropper report its zoom. |
| `48223f6` | A canceled opening reports the payload it puts back and restores it even when that report is canceled. |
| `bbe59fb` | An exit waits only for the animations it starts. |
| `59d2e3f` | Escape during a slider drag restores the starting value, commits nothing and consumes the release click. |
| `7a980e3` | A modified Enter in a Command search goes to an eligible shortcut, else it runs the highlighted command. |
| `0bb3e62` | Jaspr finds a dialog's parent through the component tree, so a nested popup stacks above its parent wherever a container renders either one. |
| `8b5134c` | The Jaspr OTP editor is transparent from its first render, so the browser's selection color never shows. |
| `297061b` | Checkbox and switch render as native buttons and write no tabindex. |
| `11cb314` | With no panel open, the Jaspr navigation menu indicator sits on the current link and follows `aria-current` changes. |
| `8b9d90a` | `FocusRecovery.bind` takes the holder when focus is already inside a part that binds again in the same update. |
| `fbb120f` | A Jaspr field error that was showing stays quiet when the field mounts again. A changed error is still announced. |
| `fc8889a` | Deleting the search in a Combobox popup editor keeps a single selection, through `ComboboxController.edit(searching:)`. |
| `415dd0d` | The Jaspr navigation menu measures its viewport after the content and its parts build. |
| `cd5be03` | `NumberInputController.endPress` commits a controlled step button press that steps and ends in one event. |
| `aff9e54` | `positionPopup` flips a popup that grows past its room while open, and a popover re-places itself when its capped content changes. |
| `e0a85be` | Escape closes a Jaspr trigger menu even when its editor prevents the key, then prevents the default. |
| `2b8c107` | When a Jaspr Combobox or Autocomplete field blurs to nothing during a touch press on its list, the close waits for the press, so a tap chooses its item. Flutter has no such blur order. |
| `e8f7407` | Trigger menu controllers take `onHighlight(value, index)`, and item states report `index` and `count` among the matches. |
| `b4ac8b9` | A `method="dialog"` submit that a handler prevents leaves its dialog, popover or menu open. A submit a handler only stops still closes it. |
| `3ba4614` | Keyboard-tracking popup parts write `--visual-viewport-width` and `--visual-viewport-top`. |
| `8988c2b` | A drawer opened inside another marks `data-nested` and `data-nested-open`. Jaspr drawer content writes `--drawer-progress`, `--drawer-dim`, `--drawer-expand` and `--drawer-stack`, which follows a nested drawer's progress. |
| `7a875ae`, `54a359d` | An empty date picker opens on `defaultMonth`, else today's month within its bounds. A held date outside the bounds or unavailable is invalid. |
| `a5c05af` | A trigger menu with owner-supplied rows closes, or shows its empty row, once the owner reports idle with nothing matching. |
| `3eb5865` | `TransferController` moves a group of items between lists by keyboard and pointer. Jaspr marks every group item and writes `data-drag-count` and `--drag-count` on the drag copy. |
| `b78dc29` | A backdrop press that closes a menu or modal popover inside a dialog leaves the dialog open. |
| `c1f1e6f` | In Jaspr and Flutter, a keyboard move is put back when focus leaves the item. An item picked up with `grab()` keeps its move. |
| `ca6308f` | `CalendarController.previewFocused` previews a range to the focused day once the pointer leaves the days, in both renderers. |
| `238ee8c` | A Combobox value icon shows before the list opens. |
| `6dc4e60` | Autocomplete items always carry their label, so the first open filters by the field's text. |
| `1f46b51` | `ListboxBehavior.highlight(key, pointer: true)` leaves the list's scroll alone, while keys and typing reveal the option. |
| `ae79760` | Android back closes the top popover, menu (submenu first), Select, Combobox or Date Picker with the `back` reason in Jaspr through `PopupBack` and in Flutter through the route. A popup that isn't dismissible reports a `back` dismiss attempt. |
| `10687c4` | A centered loop carousel with narrow slides opens on its first page. |
| `cacf6a1` | Color picker key steps commit once, when the key comes up or focus leaves. |
| `40a6e13` | A paused animation inside an exiting part does not hold the exit, including a toast's. |
| `f7d6fed` | Load-more requests are keyed by query, so a new search asks for more again. |
| `44839f9` | A tooltip or hover card disabled while open closes when the pointer leaves. |
| `267ec0f` | Punctuation shortcuts held with Option or Shift match by physical key, including Flutter's key mapping. |
| `7238bd2` | Closing Jaspr popover, tooltip and hover-card content is hidden before it leaves the top layer. |
| `070b33b` | Enter and Space click the highlighted Jaspr menu item, so its click handlers run. |
| `36ba488` | A Combobox shows the selected item's new label when its items rename it. |
| `415ec0f` | The Jaspr `handleSelector` and Flutter `SdkReorderList` docs suggest Move up and Move down buttons beside a drag handle. |

### Upstream-specific changes

| Upstream | Scope |
| --- | --- |
| `a96bc5e` | TypeScript types shared by the options of single and multiple lists. Dart controllers take a `multiple` flag. |
| `64223f1` | Optional parts loaded on demand to shrink adapter bundles. |
| `0c21379` | A widened hit area around thin handles. Dart handles have none and never swallow the click. |
| `e134daa`, `879f30e` | React and Solid rendering of controlled live values and text field handlers. |
| `0ed57e9` | A jsdom without `getAnimations`. |
| `7c8571c` | A placed `ComboboxList` in adapters. Dart renders exactly one list. |
| `d445999`, `2fe525f` | A change and its revert. |
| `8285d34`, `e7ce9eb`, `b965f27`, `9aeb961` | Package versions, documentation and docs tests. |
| `d32b9a6`, `f112fbe`, `6e882cb`, `f59feea`, `c31e8e9`, `7f18680`, `8db9d46`, `ae454f2`, `7424bdd`, `cf1cbe3`, `d9110d7`, `f3c4647`, `87a6562`, `916dfba`, `90e3e98`, `301c02a` | Svelte, Vue and Angular adapters. |

## Upstream main through 5afb362

This section covers the 7 commits from `f59feea` through `5afb362` (December 6, 2026). [Upstream comparison](https://github.com/vercel-labs/ui/compare/f59feeae7bce840df045dd9ea57f2fa475986001...5afb3628d100420b117820a93b904d4a0212ab7f)

### Covered in Dart

| Upstream | Dart behavior |
| --- | --- |
| `fc21eb1` | A Jaspr popup's `--transform-origin` sits on its anchor's edge across the side offset, on every side and alignment; a popup placed inside its anchor grows from its own edge. Chrome verifies all four sides with each alignment and the inside case. Flutter popups have no transform origin. |
| `99999a5` | Closing a dialog or drawer opened from a page button returns focus to that button by Escape and by its close button, though a field in it took focus as it mounted. Jaspr records the opener before the dialog shows, and a Flutter modal route returns focus to what had it. Chrome and Flutter tests cover both. |
| `1b96213` | Page content moved into an open Jaspr modal is freed from the inert the modal gave it, keeps an inert the page wrote, and goes inert again when moved back out. The layer's body observer isolates the page again after each move. The two upstream modal-page-inert cases are ported to Chrome, and Chrome also verifies a moved button takes a click inside an open `SdkDialog`. |
| `49a1ba0` | While an open modal covers the page, an agent step's name means what a person can reach: "Delete" names the dialog's Delete, not the rows behind it. A name only the covered page fits fails with the covered message naming what is open. A press whose name fits a Button and an open popup that lists it uses the Button. Messages list at most 30 components a name fits and count the rest. Core tests and Chrome tests, with and without a live region on the page, cover it. |
| `9e16606` | Escape from a Jaspr menu goes to a dialog that opened after the menu, like an alert dialog an item's action opened, and the menu keeps waiting for the action. Focus moving into that dialog no longer closes the menu while its item's action runs. Chrome verifies the open-change order. Flutter routes keys to the focused dialog, so the menu never hears that Escape. |
| `55837ba` | A mouse press on a roving item, like a menu item, option, radio, tab or tree item with `tabindex="-1"`, doesn't drag a Jaspr sheet, and the item still takes the click. Flutter drawer bodies leave a mouse press on a tap-up item, like a list's option, to the item. Chrome and Flutter tests cover both. |
| `5afb362` | A tap that catches a drawer while its spring settles lets it go on to where it was heading, and a drag past the slop still moves or dismisses it. `DrawerController.resumeDrag` ends such a catch from the handle, the Jaspr body and the Flutter body. Dart opens a drawer and moves it between snap points with the renderer's transition, so only a release's settle can be caught, and a fading drawer under reduced motion already rests at its full size. Two gesture machine cases are ported, with Chrome and Flutter tests. |

## Upstream review through c0159a7

The review covers 76 commits on upstream `main`, from `5afb3628d100420b117820a93b904d4a0212ab7f` through `c0159a7b85296523d00d1b33225af871ec8062c1` (December 8, 2026). The upstream core beta.24 tag is at `8285d3442736d1a6d26a31c2f34d5672a5e254be`, before this range. The generated catalogue and Dart schemas are pinned at the reviewed revision. [Upstream comparison](https://github.com/vercel-labs/ui/compare/5afb3628d100420b117820a93b904d4a0212ab7f...c0159a7b85296523d00d1b33225af871ec8062c1)

### Ported in this review

| Upstream | Dart behavior |
| --- | --- |
| `cc6b514b`, `c615d15f` | Jaspr attributes keyboard context menus to keyboard input. Select observes release in the trigger’s document, Menu uses the trigger’s window, and shortcut hosts and Trigger Menu use their anchors’ documents. Chrome verifies shortcut isolation across documents. |
| `85f85890` | Typed dialog hosts accept `DialogViewportProps(placed: true, keepMounted: true)`. Jaspr uses a native top-layer viewport around the authored content and hides it on close. Flutter scrolls within the route or overlay and moves the retained subtree offstage on close. Browser and Flutter tests verify state survives closing and reopening. |
| `ec55c6af`, `e46ab9d1` | Core exposes the Menu arrow slot. Existing positioned arrow builders render arrows on popovers and leave them out of sheets. The Jaspr Menu sheet also skips calling the arrow builder. |
| `82f88262` | A timed toast exposes a progress slot and pause state. Jaspr and Flutter accept a decorative progress builder. Progress follows the same countdown as dismissal, including pauses, updates and exit. |
| `e9dd5471`, `39a8b845` | Reorder and Transfer expose a synchronous `step` hook. Reorder, Transfer and Tree reordering keep the dropped order visible for up to a second during a controlled save. A second gesture starts from the preview, and an acknowledgment of the first drop leaves the newer preview in place. |
| `7c659986`, `3afbcab7` | Agent list setters reject extra arguments. Labels resolve to original values, including numeric values, and an exact key still wins if it is also another item’s label. The step reports the ambiguity. |
| `92e72b4a`, `3e5593a0`, `71786c7d` | Jaspr clears announcements after seven seconds, cancels captured drags on window blur and refreshes injected styles when the CSP nonce appears late. |
| `551f0d46` | Roving focus keeps a pending move after its mounted tab stop returns, so a late item can still take focus if focus stayed put. |
| `4f7198c4` | A Jaspr scroll area kept around a live region stays out of the tab order while the modal owns its descendant’s inert state. |
| `7c69b086`, `318b39bb` | Jaspr popovers preserve page scroll when an editor takes focus during opening. Popovers, dialogs, menus and choice popups recover focus when their focused content disappears or becomes unavailable. Chrome verifies recovery for Popover, Dialog, Menu and Select. |
| `527002e9`, `0bd6b25e` | Jaspr batches virtual row measurements in an animation frame. First measurements above a newly visited window of estimated rows preserve its pixel offset. Re-measuring a known row above the viewport still adjusts the scroll position. |
| `95cc074b`, `1a84633b`, `f1f23587` | Jaspr pins its hidden file and token form inputs at the start of their containing block, reports an open keyboard when the viewport has panned, and drops button-only type values from non-button tags that cannot use them. Physical iOS keyboard timing remains part of the device audit. |
| `855ceed5`, `63621ef6` | Confirmations accept a `PopupOpenSignal` in the queue and both renderer helpers. History restores a value with the caller's change source. |
| `186f7483`, `a804a0a6`, `f3ca99f1` | Agent listings skip unnamed controls with no state or actions. Both trigger-menu APIs offer an agent choice while open, and insertion focuses an editor when it needs a caret. Jaspr leaves rich text paste in editable fields when the clipboard also carries a screenshot. |

### Existing Dart paths and upstream-specific work

| Upstream | Scope |
| --- | --- |
| `37417f09`, `7f0ffe63`, `26349672` | Jaspr suppresses Autocomplete's focus-open handler during a trigger press, follows visible descendants of a `display: contents` primitive and routes Escape to the nonmodal dialog containing the focus. |
| `56be3619`, `664a8211`, `f3ba865e`, `79f96378` | Upstream optimizes JavaScript imports, selector reads, or rebinding. Dart uses renderer-specific sheet loading and widget lifecycles. |
| `5b6fc411`, `c91dccd0`, `56d5e78a`, `b4dcb3b1`, `bcbf3788`, `1142a203`, `372e6a07`, `603a56f0`, `240df491`, `f14f42c7` | React, Solid and Vue ownership, type exports, placement and hydration. |
| `e5c58051`, `d4659a2f`, `159c29e7`, `c1cb63c8`, `664ebd98`, `70f1d937`, `6872287d`, `c0159a7b` | Upstream docs, test harness and CI. |
| `77a4cfeb`, `784a5265`, `c0b36d01` | Upstream JavaScript agent tool descriptions, bundled `web.css` theme and examples of authoring rating slot roles. |
| `1b874abe`, `9cf1ceba` | Upstream token-label and native form-control server styles. Dart emits its own form controls and styles. |

### Additional verified behavior

| Upstream | Dart behavior |
| --- | --- |
| `93e2f064` | Jaspr uses the logical anchor for a triggerless popover. A popover portalled outside a parent dialog joins the allowed modal content for its lifetime. |
| `d75b312e`, `0129097e`, `57c49f91`, `6eb12cca` | A combobox's inline editor or popup trigger is its field control. The open list follows live naming changes, and a control's authored name takes precedence over its field label. The typed Field control accepts a label and additional description IDs. |
| `551c8f6a`, `2d80edd8`, `48900d3f` | A wrapped toggle shares its actual toolbar stop, and segmented controls can join a toolbar while retaining their selection. The typed segmented control accepts a toolbar. In Jaspr, Enter and Space activate authored parts with a button role. |
| `1ae34751`, `31ae32e2`, `7f5637b7`, `062acee5` | Jaspr restores only the hidden state a panel binding took away, batches measurements of newly shown content and applies closing and ending attributes together. |
| `ebf289e4`, `f035f76b`, `efdd0ce5` | A script can move a scroll-snap sheet without dismissing it. Reduced-motion scroll-snap sheets fade at their snap point, wait for their first animation frame and take a short settle between open snap points. Pointer-drawer outlet motion starts on the first frame. |
| `a56d760f`, `71415321` | In Jaspr, wheel scrolling catches a settling Carousel and snaps again after the wheel rests. A Scroll Picker writes its target position when smooth scrolling stops short. |
| `16bca200` | A submenu that vetoes Escape continues to receive it. A controlled submenu that accepts Escape and stays open passes the next press to the parent. |
| `03a8e669` | An outer tooltip or hover card regains hover when the pointer leaves a nested trigger for the outer trigger. |

## Upstream review through 1237923

The review covers 47 commits on upstream `main`, from `c0159a7b85296523d00d1b33225af871ec8062c1` through `123792385d262fed6243714fc47d47025ed40097` (December 10, 2026). The upstream `@ui-sdk/core@0.1.0-beta.25` release sits at `7213cd402c7b42982bacd6d87ee654f97788a92f` within this range, followed by 9 default-branch commits through `12379238`. The generated catalogue and Dart schemas are pinned at the reviewed revision. [Upstream comparison](https://github.com/vercel-labs/ui/compare/c0159a7b85296523d00d1b33225af871ec8062c1...123792385d262fed6243714fc47d47025ed40097)

### Ported in this review

| Upstream | Dart behavior |
| --- | --- |
| `7bbbbf35` | `RatingController` and `SdkRatingOptions` accept `previewOnHover` (default `true`). When `false`, pointer hover leaves the preview unchanged in core, Jaspr and Flutter. |
| `c4d8976a` | `ToggleOptions`, `ToggleApi`, `ToggleController`, `SdkToggle` (Jaspr and Flutter) and `toggle` schema support a `mixed` pressed state (`aria-pressed="mixed"`, `data-mixed`, Flutter `Semantics(mixed: true)`). Pressing a mixed toggle requests `true`. |
| `d35771fa` | `TriggerDefinition` accepts `maxVisible` to cap filtered items shown for a trigger. |
| `6295f0ca` | Double-clicking a Resizable handle with no adjacent collapsible panel resets the handle to its starting layout position with `ResizeReason.handleReset`. `Enter` continues to toggle only collapsible panels. |
| `c5672f8e` | `SdkSelect` in Jaspr and Flutter accepts `initialFocus`, `initialFocusSelector`/`initialFocusTarget` (`initialFocusNode` in Flutter), `finalFocusSelector`/`finalFocusTarget` (`finalFocus` in Flutter) and `returnFocus`. In Jaspr, focusing an option via `initialFocus` also highlights it. |
| `11ee2cb0`, `cdfe1d69` | Jaspr `SdkCarousel` sets `--carousel-page-height` on the root to the tallest slide on the current page (once laid out) and clears it when disabled or cleaned up. Mouse drags on a looping carousel rotate the track through `CarouselLoopMotion` during the drag. |
| `956a58b2`, `d59b98ea` | `SdkHistory.undoSource` and `undoSourceAsync` restore keys newest-first (matching `seek`). Agent look-behind peeks (`_behind`) exclude the peeked ref's open/restore from history while preserving changes made to other refs. |
| `f7363784`, `fbf118ba` | Single-select toggle-group `toggle` agent actions check confirmation on the outgoing pressed toggle as well as the incoming one. Range date pickers report `takes [start, end]` in agent query notes and `setValue` argument validation. |
| `b516330c`, `33332d40` | Jaspr `SdkLabel` skips `aria-hidden="true"` selects and textareas, falls back to `[data-slot="toggle-group"]` / `[data-slot="toggle"]` only when no other control is present, and activates non-native `role="button"` toggles without `aria-expanded`. |
| `872a0bbd` | `PopupHoverBridge` default `restTimeout` is now 100 ms. |
| `ea96a17d` | Jaspr `SdkToastRegion` keeps the stack hovered while a closing toast under the pointer finishes its exit, and only pauses/expands on keyboard or shortcut focus rather than pointer clicks. |
| `72c07f85` | Jaspr `ButtonElementBinding` preserves an explicit `role="link"` on non-button parts without an `href`. |
| `c34f0aff` | Jaspr `bindFindable` removes `hidden="until-found"` when a panel becomes shown again before the framework re-renders. |
| `12379238` | Jaspr `SdkMenu` returns focus to its trigger when dismissed by an outside press on blank space, while leaving focus on a pressed focusable control. |
| `fd7c17eb` | Jaspr hover-popup peer checks read shadow-root focus via `activeElementInTree`. |

### Existing Dart paths and upstream-specific work

| Upstream | Scope |
| --- | --- |
| `640cd8e7`, `c6d02cc4` | Jaspr `ChoicePopup` (`closingChildren`) and `SdkTriggerMenu` (`exiting`) already retain the filtered children while their popups animate out. |
| `a4e55d97`, `e84e44f9` | `fieldPrimitive` already deduplicates `aria-describedby` IDs in a set; `SdkField` receives validation directly from its control or subtree. |
| `09196a73`, `972c2e09`, `0a10d3ba` | Jaspr `SdkInputGroup` reads `InputController` directly; controlled inputs already separate `value` and reset defaults; `TriggerMenuController` listens to all `TokenInputController` commits including written-back canceled edits. |
| `8c2b4eb5`, `b9eb6c01`, `387c19c0`, `3b12e0fd` | Jaspr `SdkDomPart` renders caller attributes directly without overwriting, `SdkLabel` already yields `aria-labelledby` to a non-blank `aria-label`, and `ChoicePopup` reveals highlighted options in a post-frame callback after render. |
| `1261f736`, `c3710879`, `a160e08d`, `65e20537`, `83aa865a` | Upstream DOM hydration/parser checks, jsdom `CSS.supports` guard, JS document-listener/indicator-batching perf work, and JS framework `PartAttributesProvider`. |
| `972e33b3`, `3ffdfc51`, `4fcc053c`, `d0797bf7` | Vue and Solid adapter fixes and performance optimizations. |
| `2229d000`, `e2315e90`, `508ec72d`, `0cb6e94e`, `9fdbf776`, `9c3a1f84`, `65619ace`, `9ca93d71`, `171b6d74`, `7213cd40` | Upstream docs, skills, docs tests and beta.25 package versioning. |

## Upstream review through de7f3e9

The December 17, 2026 snapshot covers [70 commits on main](https://github.com/vercel-labs/ui/compare/123792385d262fed6243714fc47d47025ed40097...de7f3e91abe2426ffb3738a09e53aa5c292dda30). The catalogue moved from `123792385d262fed6243714fc47d47025ed40097` to `de7f3e91abe2426ffb3738a09e53aa5c292dda30`. The latest upstream core release in that history remains `0.1.0-beta.25`.

### Public API

- [Stepper](../packages/ui_sdk_core/lib/src/stepper.dart) starts on the first step implicitly. A linear stepper can skip completed or disabled intermediate steps. Arrow keys move focus independently of selection, including onto unreachable steps. Both [Jaspr](../packages/ui_sdk_jaspr/lib/src/stepper.dart) and [Flutter](../packages/ui_sdk_flutter/lib/src/stepper.dart) expose `SdkStepper`. Provide a controller, a label, a panel builder for step content and an ID on Jaspr. Set `keepMounted` to retain inactive panels. The typed primitive also accepts declarative options.
- Toast regions accept `pauseOnHover` and `pauseOnWindowBlur`, both true by default. Hover still expands the stack when countdowns continue. Hidden pages and keyboard focus still pause timers. A supplied close action works even when Escape and swipe dismissal are disabled.
- `ColorPickerController.channelSpectrum` supplies the fully saturated hue track independently of the selected color. Jaspr publishes it as `--color-slider-spectrum` alongside the existing gradient.
- `withSource` attributes imperative controller calls to an application-supplied source. Select and Combobox highlight indices count visible data rows. Pinned actions report -1. This matters for callers using the index to scroll a virtual list.

### Interaction fixes

| Area | Dart changes |
| --- | --- |
| Forms and choices | Refresh a closed Select's mapped label, consume one trailing space for default text trigger insertion and report pre-binding edits to a controlled input. Jaspr Date Picker dispatches bubbling input and change events from its named form proxy after a calendar, preset or clear action. |
| Keyboard and focus | Preserve native button, link and input activation under page shortcuts. Move the radio tab stop with focus, return focus to a repositioned context menu and reveal selected tabs and keyboard highlights inside scrolling lists. Recognize zero-pressure desktop mouse presses. Track keyboard and pointer events in each document where a DOM part binds. |
| Scrolling and motion | Account for single-slide scroll margins, hidden carousels, reordered children and flings after touch release. Keep following a rounded scroll end. Lock the body when it supplies viewport overflow and allow a two-millisecond timeline discrepancy for exit animations. |
| Browser rendering | Draw image elements at their natural dimensions, remove negative margins from hidden controls and leave the toast region when F6 has no previous focus target. |

### Existing behavior and limits

Dart already resolves accordion labels and checks whether a requested section actually changed. Fuzzy matching iterates Unicode runes. Menu entries have explicit IDs and labels. List status components dispose their announcers, and Jaspr file drops do not use a page-wide drag flag. The [regression tests](../packages/ui_sdk_core/test/upstream/december_updates_test.dart) cover representative cases.

The upstream framework bindings, nightly infrastructure, documentation and optional `web.css` theme are separate from these Dart packages. The catalogue tracks the reviewed public surface. The earlier case-by-case audit does not cover every new upstream test. Remaining browser checks include nested iframe and shadow-root focus, transitions between nested overlays, mid-exit unmounts and reduced-motion sheet backdrops. Physical-device fling timing and screen-reader output also remain unverified.

## Upstream review through c6507be

The December 18, 2026 snapshot covers [10 commits on main](https://github.com/vercel-labs/ui/compare/de7f3e91abe2426ffb3738a09e53aa5c292dda30...c6507be6c850ecf69147101ec01d8b8aeff181c6) through `@ui-sdk/core@0.1.0-beta.26` (`c6507be6`). Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `7bc722e1` | Slider drags preserve travel beyond either end of the track until the grab offset is subtracted. The primitive, Jaspr and Flutter share this calculation. |
| `f5b3e1fa` | Controlled Autocomplete submits the chosen label while the owner still holds the previous text. Jaspr uses that label for native form validation and submission. |
| `8d970b52` | A single-selection combobox restores the full async list after a choice. AsyncOptions accepts a change reason so callers can distinguish searches from committed labels. |
| `1e924168` | Jaspr checks navigation in an already visible combobox list in the same layer as the input. A separate popover or dialog still has to close on Escape. |
| `4dd7b1de` | Deferred listbox focus callbacks already check whether the primitive is mounted. A regression test disposes the list before focus restoration runs. |

The optional upstream stylesheet's pending-button delay (`48829e1a`) has no Dart equivalent. The React date picker test (`babe0141`), Toast documentation test (`d1cab733`) and Stepper preview layout (`a5da6054`) affect upstream tests and examples only.

## Upstream review through cb749d2

The December 23, 2026 snapshot covers [37 commits on main](https://github.com/vercel-labs/ui/compare/c6507be6c850ecf69147101ec01d8b8aeff181c6...cb749d2cd2fa9eb2b3c2937785ff2f262ca774ff) after `@ui-sdk/core@0.1.0-beta.26`. Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `10b42050` | Commands that run in one tick build on the value last asked of a controlled owner. Getters keep returning the rendered value. |
| `fe2260ea`, `295d8c89` | Date parsing accepts more locale formats and eras. Calendar cells show the day number alone. |
| `7e3fddb4` | `SpansController.update` keeps a span within its minimum and maximum size. |
| `ca4c7197`, `c6dc7040` | Jaspr list and toolbar keys skip options and buttons the page hides. Flutter widgets have no page styles that hide a rendered option. |
| `85bb6e66`, `9a5296d0` | Flutter lists stay still when the pointer highlights an option. Jaspr menus keep their highlight, and both renderers keep an open submenu, on a pointer exit without movement. |
| `fcdda32d` | Jaspr search fields return to the text their owner kept. |
| `b3b35eb1`, `e5b74eee` | An agent step reaches a tooltip that shares its trigger when only the tooltip takes the action. An outline reads two pages of a pagination and counts the rest. |
| `dc89f761`, `7e8ffea6`, `bbb99a71` | Jaspr sheets stay still for a mouse press, reveal a focused scroll area from outside it, and give under a swipe that can't dismiss them. |
| `e59daeac`, `9992975b` | Both renderers leave focus with a dialog opened over a closing one. A Flutter popover leaves focus where its content took it. |
| `b6b77f10`, `fb9f5f84` | A focused Flutter toast keeps its Escape. A Jaspr field ignores validity changes inside a popover or dialog. |
| `62944246`, `616d49c4` | API comments cover steps kept before a failed one, and a toast duration of zero. |

Popup anchor changes (`ce0a1feb`), hover popovers under touch (`81e9b5f3`), the sheet's return to its largest snap point (`13a1a2ef`) and the date picker's stale draft (`95b6ee1f`) already behaved as upstream now does, and have regression tests. The tooltip popover reset (`021e9988`) was checked by reading the code.

These have no Dart counterpart: lazily loaded sheet code (`8ac2d71b`), toast height transitions (`da57316e`), presses over an enlarged resize handle (`cb749d2c`), resolving agent steps passed as a callback (`0d27765a`), exported promise message types (`833039ac`), the server toaster (`56ce1686`), React bindings (`ca388f5e`), the optional stylesheet (`e9fcc6d1`, `d37d0157`) and documentation or test changes (`13ce10e2`, `8485a132`, `ec63b3c4`).

A menu opened over a closing dialog keeps focus in both renderers, and grouped checkboxes and their parent chain in one tick. As upstream, Jaspr reports no on-screen keyboard on a device without a touch screen.

## Upstream review through d85944b

This December 23, 2026 snapshot covers [33 commits on main](https://github.com/vercel-labs/ui/compare/cb749d2cd2fa9eb2b3c2937785ff2f262ca774ff...d85944b9462a77849e8809ce5025a7ef3f87b7eb) after `cb749d2`. Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `d85944b9` | `Virtualizer.scrollToIndex` keeps its row where it aimed as rows measure or sort, until someone scrolls or `clearFound` is called. Both renderers call it on a key or press on the list. |
| `d178e5b8` | A pasted time is read as the locale writes it, with its day period. |
| `18c369a7` | A transfer drop lands where the pointer is in a list that renders only the items in view, in both renderers. |
| `209c894f` | Escape during a crop drag puts the crop back wherever focus is and leaves a dialog around the cropper open, in both renderers. |
| `a6b6eb13` | A touch on a Jaspr cropper scrolls the page where there is nothing to drag. |
| `8e4728f2` | A held touch in Jaspr swallows the click iOS sends a task after the release. Tests simulate the late click; it was not run on a device. |
| `c1d53d07` | An agent takes no step on a Jaspr component with `display: contents` while all its rendered controls are inert, whatever else shows beside them. |
| `6fc8236b` | An agent's `choose` on a trigger menu is refused when the page reports its rendered items and the suggestion isn't among them, also when it leaves while a person decides. The query filter already matched and has a new regression test. Known difference: the Jaspr and Flutter renderers don't report rendered items or their marks yet (see `docs/parity/infra.md`), so there `choose` still takes any suggestion that matches the query. |

These already behaved as upstream now does. Horizontal virtual lists work right to left (`3c4d7984`) and a drag inside a popup in a Jaspr drawer stays with the popup (`574b6792`), each with a new regression test. A disabled tree item's link label opens nothing (`60264ab0`) and a combobox popup that holds its input sits against its trigger (`b8e504bb`), checked by reading the code.

These have no Dart counterpart: steps, trigger ids and rows rendered before a hydration that yields (`38741e89`, `00724fff`, `fbb22196`), separators composed between filtered groups (`b7913608`, Dart list data places its own), a styling attribute on the date picker's Clear, which Jaspr disables natively (`26b2ad5c`), a Web Components field that disables its list controls (`4525e285`, Dart apps pass the field's `disabled` on), Solid bindings (`65d5c6a9`), performance tests (`a37b5436`) and the optional stylesheet (`7c4f328d`, `3a3f3b8b`, `5dd8ecc0`, `ff7013dd`, `2073232c`, `04603045`, `5efeee17`, `59e659bf`, `839a2a89`, `e5f39609`, `9cc3e32c`, `03804954`, `e75450da`).

## Upstream review through b17cfa8

This December 24, 2026 snapshot covers [5 commits on main](https://github.com/vercel-labs/ui/compare/d85944b9462a77849e8809ce5025a7ef3f87b7eb...b17cfa8cc69a5a6a7e6c81c215f46ce8b252fd20) after `d85944b`. Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `b17cfa8c` | Select, Combobox, Autocomplete and Command controllers ask for more again when a search comes back to text that already loaded a page. Both renderers use them. |
| `d9ac957b` | Escape on the trigger of an open Jaspr popover, tooltip or hover card closes it before the trigger's ancestors hear the key, so they see it as handled. A Jaspr date picker leaves such an Escape alone. Flutter triggers already kept the key from their ancestors, which now has a regression test. |

A popup in a shadow root already gets the hidden rule and the popover reset there in Jaspr (`cff1c193`), which now has a regression test.

Known difference: a Dart popup removed from the page while it animates out never calls `onOpenChangeComplete(false)`, in either renderer. Upstream calls it, and since `245ae74f` a microtask after the removal, so that Solid accepts state writes from it.

The Solid bindings (`29feb8b5`) have no Dart counterpart.

## Upstream review through 4f2cdaf

This December 26, 2026 snapshot covers [24 commits on main](https://github.com/vercel-labs/ui/compare/b17cfa8cc69a5a6a7e6c81c215f46ce8b252fd20...4f2cdaf3f49269d88ef98f05ed3e6a10c6364e0a) after `b17cfa8`. Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `de046b65` | A Jaspr dialog keeps its title out of the inert page while a modal inside it is open, where the SDK isolates the page itself. A native modal dialog leaves no such exception to the page. Unlike upstream, controls in that title go inert with the page, for a person and for an agent. |
| `2c826f6c` | `connectStickToBottom` keeps following through a scroll up that no reader made. `StickToBottom.scrolled` takes `fromReader`, which defaults to true, so other scrollers work as before. |
| `e959895a` | `TriggerMenuController.openTrigger` types a space before the trigger right after a word, and types nothing where the trigger can't match. |
| `f0933cdd` | A shortcut that toast regions share goes to the region focus is in, else to the one with the newest toast, in both renderers. `ToastEntry.order` counts across toasters. |
| `e76bc316` | Jaspr drags hear their release before a handler in the page can stop it. Flutter pointers have no such handlers. |
| `cb24e8d9` | The `empty` slots of Select, Combobox, Autocomplete, Command and Trigger Menu are empty only while the status is idle. The finished components already waited for that. |
| `22de135d` | A tap that focuses what it lands on leaves a Jaspr sheet still. Focus that goes elsewhere is still revealed. Flutter doesn't scroll to what a tap focuses. |
| `bc92af06` | `Virtualizer` keeps the scroller still when a measured row across the top changes size. |
| `07214792` | `NumberRange` steps through decimals on a grid that starts off zero, and keeps `maxOnGrid` within `max`. |

These already worked in Dart. Those marked with a star have a new regression test.

- `e499ba5b`*, `df68716a`*: a Jaspr popover eases back when it reopens during its exit, and stays in place when its trigger is removed.
- `3c2124b8`*: one menu controller holds every level, so typing searches a submenu the pointer opened.
- `e9c96811`*: a scroll from code while a Jaspr scroll-snap sheet opens goes back to the sheet's snap point.
- `b2a9e1b2`*: a Select or Combobox value shows its new label when only the empty items rename it. The rest of that commit is about store selects of parts, which Dart doesn't have.
- `69ac1497`: the toggle of `SdkPasswordInput` names the id of its input in server markup.
- `4cf8634c`: a Jaspr trigger has a fixed type, and an `externalTrigger` keeps the type the app gave it.

Known differences:

- `5f74f36a`: a Dart `CalendarController` always has a month. Server markup shows the month of the server's clock when only today picks it, and the client replaces it with its own as it hydrates.
- `9df194ea`: Jaspr rows have no separate text pieces for find in page, so a match scrolls to its row and not sideways within it.

No Dart counterpart: readonly array types (`70b02304`), documentation tables (`4f2c7ecd`), the React placing of content (`c4e05e74`), content that renders into a detached node (`0c615fd8`), the chevron in `web.css` (`322cdfd6`) and sheet code that loads later (`4f2cdaf3`).

## Upstream review through 02514dc

This December 27, 2026 snapshot covers [10 commits on main](https://github.com/vercel-labs/ui/compare/4f2cdaf3f49269d88ef98f05ed3e6a10c6364e0a...02514dc82fead05c05051201731a3f3bd7d1f53e) after `4f2cdaf`. Regenerating the catalogue and primitive schemas changed only the revision headers. The next commit, `2a565172`, changes what Enter does by default in Combobox and Autocomplete and is breaking upstream, so this review stops before it.

| Upstream | Dart behavior |
| --- | --- |
| `4e59fac4` | `Virtualizer` takes `lanes` for masonry grids, and `SdkVirtualList` in both renderers places the rows side by side. The lane of a row comes from `laneOf`, not from the item, so code that builds or matches a `VirtualItem` keeps working. Setting `lanes` lays every row out again. |
| `a82472a4` | A press on the trigger of an open Jaspr tooltip or hover card closes the popover beneath it. Jaspr menus and Flutter popovers already closed, each with a new regression test. |
| `02514dc8` | `bindHold` and the step buttons of a Jaspr Number Input hear their release before a handler in the page can stop it. Flutter pointers have no such handlers. |
| `9ba19166` | In development, a typed checkbox or switch in Jaspr warns when its root renders as an `<input>`. |

These already worked in Dart. Those marked with a star have a new regression test.

- `3edfd961`*: a Jaspr navigation menu viewport that changes size reports no ResizeObserver loop, because nothing observes the viewport itself.
- `838e15b9`: a Jaspr modal dialog makes the page inert in the task that shows it, so no Tab comes in between.
- `1463f5db`*: a typed drawer takes a side passed later at once, also for its handle's arrow keys.

No Dart counterpart: reading a trigger's type once per write (`b63b282d`), the toast list in the documentation (`756cf834`) and a sheet's settle animation that starts in the past (`049d2f7b`, no Jaspr animation gets a start time from script).

## Upstream review through cd76faa

This December 28, 2026 snapshot covers [5 commits on main](https://github.com/vercel-labs/ui/compare/02514dc82fead05c05051201731a3f3bd7d1f53e...cd76faa793df87139be5474ddc0b8337d61fb25a) after `02514dc`. Regenerating the catalogue and primitive schemas changed only the revision headers. The next commit, `6fa15f60`, adds shortcuts typed as sequences, like `g then i`. It changes how every shortcut is dispatched in both renderers, so this review stops before it.

| Upstream | Dart behavior |
| --- | --- |
| `2a565172` | Typing in Combobox and Autocomplete highlights a match by default, so Enter chooses it. An option whose label is the text wins over an earlier partial match. Combobox keeps it off with `allowCustomValue`. Text that is set from code or emptied highlights nothing. This is breaking, and `autoHighlight: false` keeps the old behavior. |
| `cd76faa7` | `parseNumber` and `isPartialNumber` take a group separator only where the locale writes one. A focused number input shows its value without separators, in the finished components and in authored parts of both renderers. |
| `b9e0f50c` | An authored Jaspr field without a control part no longer gives its name to an input inside a menu, popover or dialog. The other parts of the commit already worked: a Dart field finds its control by id, and an error inside a popup belongs to its field. A new regression test covers both. |

Known differences:

- An arrow key that opens the list over text set from code highlights the first or last option in Dart. Upstream highlights nothing until the next arrow key.
- An authored number field in another renderer reports its focus through `NumberInputApi.setFocused`.

No Dart counterpart: a hydration that yields inside a React menu item (`38f46bf0`) and the upstream CI matrix (`dffb67fa`).

## Upstream review through 80d26d9

This December 28, 2026 snapshot covers [7 commits on main](https://github.com/vercel-labs/ui/compare/cd76faa793df87139be5474ddc0b8337d61fb25a...80d26d9d109a6694fcc28cace045644d6eb91e00) after `cd76faa`. Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `6fa15f60` | A shortcut can be a sequence, like `g then i`, wherever both renderers take one. Each step comes within a second of the one before. A shortcut on the keys a sequence starts with waits until the sequence can't follow. Triggers, menus and commands on a page share the steps typed so far. A sequence has no `aria-keyshortcuts` form, so that attribute leaves it out. |
| `8513b731` | A `tabindex` in the `attributes` of a Jaspr `SdkButton` or `SdkToggle` that renders another element stays. A toggle in a toggle group or toolbar keeps the one its group gives it. |
| `ab61cabf` | An agent's step waits while a modal in Flutter opens, so it can't write to a text input that the modal is about to cover. If the modal doesn't show within five seconds, the step is refused. Jaspr already covered the page before the next step, with a new regression test. |
| `8e8df403` | A dragged item moves past another once its leading edge passes that item's middle, wherever it was grabbed, in both renderers. Items that still glide to their new place don't send it back until the pointer turns. |
| `80d26d9d` | An agent that selects a link tab in Jaspr also follows its link, once the change went through. Flutter tabs aren't links. |

These already worked in Dart, each with a new regression test.

- `2db8b193`: a native checkbox or radio in a Jaspr sheet takes the first tap on iOS.
- `5e55b508`: `Virtualizer` asks for no scroll when a measured row has its estimated size.

Known differences:

- The shortcut of a toast region takes single presses only.
- A Flutter `SdkShortcutHost` follows the sequences of its own registry, apart from those of triggers, menus and commands.
- An agent's look behind closed tabs opens them without following a link.
- In Flutter only a text input counts as covered by a modal, so only its steps wait for one.
- A tree that is reordered goes by the pointer, as before.

## Upstream review through 15e4f4b

This December 29, 2026 snapshot covers [8 commits on main](https://github.com/vercel-labs/ui/compare/80d26d9d109a6694fcc28cace045644d6eb91e00...15e4f4b19f7c0f1efaa51ce092f0d967758267c9) after `80d26d9`. Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `05a8b4d1` | Enter on a link in Jaspr reports the keyboard as its source, also when the browser gives its click a click count, as Firefox does. Tests describe the click to `InputSource.classify`. |
| `cc3daa9f` | When a step's panel leaves while something in it has focus, focus moves to the current step. This works in `SdkStepper` of both renderers and in authored Jaspr parts. Focus that went elsewhere stays there. |
| `3903cc9b` | An agent's `press` with no arguments is refused when only the text of the component's row fits the name, and the message gives the component's ref. A press that names the row and the button's text now works on a Button too. It was refused before. |
| `6e8358c7` | An agent's `next`, `previous` and `setValue` on a stepper ask about the step it enters and the one it leaves. `StepperItem.confirm` marks a step in both renderers, and `data-agent-confirm` marks an authored step in Jaspr. |
| `2003aa2c` | An agent can't select an authored Jaspr tab that is inert, and doesn't follow a link tab that is inert or hidden. The tabs of an inert `SdkTabs` were already refused, with a new regression test. Flutter has no inert content. |
| `15e4f4b1` | A Jaspr component with `display: contents` stays inert for an agent when only its value shows beside its inert controls. |

Known differences:

- Upstream's `agent.presses` finds the stepper around a button that is pressed through a dialog. In Dart the app lists a dialog's buttons as `AgentButton`s, so it sets `confirm` on the one that changes a marked step.
- A Flutter `TextField` without `onEditingComplete` gives up focus itself before `onSubmitted` runs, so a step change from there leaves focus alone.
- Authored Flutter stepper parts move focus themselves, as they do for `onFocus`.

No Dart counterpart: Web Components roots with `display: contents` (`92052a72`) and the scroll area in upstream's drawer examples (`a9b49ee2`).

## Upstream review through 3496a33

This January 1, 2027 snapshot covers [11 commits on main](https://github.com/vercel-labs/ui/compare/15e4f4b19f7c0f1efaa51ce092f0d967758267c9...3496a3354f0b138a6e10cd1225f379454d4bdfdc) after `15e4f4b`. Regenerating the catalogue and primitive schemas changed only the revision headers.

| Upstream | Dart behavior |
| --- | --- |
| `a5f3cfe9` | Left and Right in a Flutter menubar move on from the menu that is open. Before, they stopped at the menu next to the first one, because its trigger took focus back as it closed. The cause differs from upstream's, and the upstream test covers both. |
| `a3e7eba9` | A Jaspr dialog, alert dialog, drawer, popover, menu, select or date picker that a plain button opens from code gives focus back to that button in Safari, which doesn't focus a button it presses. A key press ends that, as upstream. |
| `440ea5c3` | An authored Jaspr textarea with `autoResize` sets `field-sizing` where the browser supports it. Before, it grew only in browsers without it. `SdkInput` already rendered it on the server, with a new regression test. |
| `5cb5bab6` | The indicator of Jaspr tabs, segmented controls and navigation menus follows its item when an item's padding changes in a list that keeps its size. Flutter lays its indicator out with the item. |

These already worked in Dart. The first four have a new regression test, and the last one was tested in Jaspr before.

- `ed0c0afd`: a controlled Jaspr number input keeps the caret after a step.
- `ca3d8146`: a loading token inserted at a range past the end of a shorter value settles.
- `bf0afaf4`: a controlled autocomplete filters by the text its owner kept after a pick.
- `e925d1ec`: a Jaspr toast is described by a description that an update brings.
- `3496a335`: Shift+F10 opens a context menu on every platform, in both renderers.

Known differences:

- In Flutter, a popup opened from code gives focus back to what had it before the press, or to its own trigger.
- An authored Jaspr textarea gets `field-sizing` in the browser. To have it in the server's HTML too, the app adds it to the part's `style` when `autoResize` is set.
- `Toaster.update` keeps the title and description it isn't given.

No Dart counterpart: names in a slot's `direct` (`dde2401d`, Jaspr renders every attribute with the build) and a custom element's parts that bind a microtask later (`4e7ec82e`).
