# Parity audit: structure, media and gestures

Upstream: `packages/core/test` at the pinned revision. Dart ports are in `packages/ui_sdk_core/test/upstream/<upstream-name>_test.dart`; gesture/<name> ports are in `gesture_<name>_test.dart`. Paths are relative to `packages/`.

## Counts

Total: 651 cases in 55 files. PORTED 527, COVERED 100, N/A 24, GAP 0, GAP-RENDERER 0.

| File | PORTED | COVERED | N/A | GAP | GAP-RENDERER |
|---|---|---|---|---|---|
| accordion | 27 | 0 | 0 | 0 | 0 |
| collapsible | 11 | 0 | 0 | 0 | 0 |
| details | 6 | 3 | 4 | 0 | 0 |
| carousel | 25 | 6 | 2 | 0 | 0 |
| carousel-snap | 1 | 0 | 0 | 0 | 0 |
| tree | 25 | 9 | 1 | 0 | 0 |
| tree-checked | 9 | 0 | 0 | 0 | 0 |
| tree-collection | 8 | 0 | 2 | 0 | 0 |
| tree-reorder | 18 | 2 | 1 | 0 | 0 |
| waterfall | 11 | 0 | 1 | 0 | 0 |
| timeline | 7 | 3 | 1 | 0 | 0 |
| resizable | 40 | 0 | 1 | 0 | 0 |
| resizable-props | 15 | 0 | 1 | 0 | 0 |
| resizable-selects | 0 | 1 | 2 | 0 | 0 |
| scroll-area | 27 | 0 | 0 | 0 | 0 |
| scroll-area-tab-stop | 0 | 1 | 0 | 0 | 0 |
| image-cropper | 20 | 0 | 0 | 0 | 0 |
| image-cropper-zoom-repeat | 1 | 0 | 0 | 0 | 0 |
| image | 7 | 0 | 0 | 0 | 0 |
| avatar | 0 | 3 | 0 | 0 | 0 |
| button | 13 | 0 | 1 | 0 | 0 |
| busy-click | 2 | 0 | 0 | 0 | 0 |
| meter | 9 | 0 | 0 | 0 | 0 |
| gauge | 11 | 0 | 0 | 0 | 0 |
| gauge-value-hidden | 1 | 0 | 0 | 0 | 0 |
| pagination | 31 | 0 | 1 | 0 | 0 |
| toast | 29 | 2 | 2 | 0 | 0 |
| toast-height | 0 | 0 | 1 | 0 | 0 |
| toast-swipe | 5 | 0 | 0 | 0 | 0 |
| drag-helpers | 9 | 2 | 0 | 0 | 0 |
| drag-session | 17 | 10 | 0 | 0 | 0 |
| reorder | 27 | 20 | 1 | 0 | 0 |
| auto-scroll | 3 | 2 | 0 | 0 | 0 |
| resize-keys | 5 | 0 | 0 | 0 | 0 |
| sortable-move-focus | 0 | 1 | 0 | 0 | 0 |
| hold | 14 | 12 | 0 | 0 | 0 |
| gesture/curves | 3 | 0 | 0 | 0 | 0 |
| gesture/golden | 3 | 0 | 0 | 0 | 0 |
| gesture/machine | 13 | 8 | 0 | 0 | 0 |
| gesture/projection | 6 | 0 | 0 | 0 | 0 |
| gesture/rubber-band | 4 | 0 | 0 | 0 | 0 |
| gesture/spring | 6 | 0 | 0 | 0 | 0 |
| gesture/velocity | 10 | 0 | 0 | 0 | 0 |
| orientation | 0 | 0 | 2 | 0 | 0 |
| grid-cell-moved | 2 | 0 | 0 | 0 | 0 |
| grid-focus-ctrl-ends | 3 | 0 | 0 | 0 | 0 |
| svg-button-keys | 1 | 0 | 0 | 0 | 0 |
| press-keeps-focus | 5 | 0 | 0 | 0 | 0 |
| pointer-kind | 4 | 0 | 0 | 0 | 0 |
| tap-target | 2 | 0 | 0 | 0 | 0 |
| repeat | 14 | 7 | 0 | 0 | 0 |
| viewport-pan | 4 | 8 | 0 | 0 | 0 |
| move-snap | 4 | 0 | 0 | 0 | 0 |
| resize-draw | 8 | 0 | 0 | 0 | 0 |
| virtualizer-measure-cost | 2 | 0 | 0 | 0 | 0 |
| **total** | **527** | **100** | **24** | **0** | **0** |

## Lib changes (ui_sdk_core, owned files)

| File | Change | Why (upstream case) |
|---|---|---|
| lib/src/toast.dart | `Toaster.promise` takes `successDescription` and `failureDescription`, and the settled update writes title, description and type. | toast "a rejected promise turns into an error" (title "Failed", description "offline"). |
| lib/src/tree.dart | Only vertical keys extend a Shift range. Automatic single selection follows focus on step-in, step-out and typeahead even with Shift. The initial `expanded` set stays in document order (`_ordered({..._expanded, ..._ancestors(current)})`). | tree keyboard selection cases; "expanded" order ['src','lib']. |
| lib/src/resizable.dart | A drag keeps running on new bounds when panels are replaced. A controlled layout stays until the owner accepts a fitting one. A pending commit lands when the owner echoes the final layout. end() fits bounds that changed mid-run. | resizable and resizable-props controlled and mid-drag cases. |
| lib/src/waterfall.dart | `timeLabel` uses `formatNumber` with unit style ("340 ms", "1.25 sec", "2 min"), plus new `expand(id)` and `collapse(id)`. Imports number_format.dart instead of intl. | waterfall label and expand/collapse cases. |
| lib/src/image_cropper.dart | `_bounded` applies upstream `limitCrop`: an off-ratio crop takes the shorter side at the ratio, and one within a pixel of the ratio keeps its size. `_rect` clamps x and y against the rounded size, so a rounded crop stays inside. | image-cropper "setCrop keeps the crop inside the image, at the ratio and above the minimum" and "setCrop of the crop it has changes nothing, and a rounded crop stays inside the image". |
| lib/src/image_cropper_primitive.dart | A `defaultCrop` changed before the first image loads rebuilds the controller. | image-cropper "a default crop given after the instance is made still starts the first image's crop". |
| lib/src/pagination_primitive.dart | A step holds its target until navigation only when it is a link (`getHref` set). Before this, a button step pressed twice in one task went back to the held page. | pagination "presses without an event page it". |
| lib/src/carousel_primitive.dart | The root part state (`CarouselRootState`) carries `canPrevious` and `canNext` from the controller. | carousel "the root's state says whether there's a previous and a next page". |
| lib/src/grid_focus.dart (new) | `GridFocus<E>` gives roving grid focus by row and column: arrows, Home/End, Ctrl+Home/End over partly disabled rows, PageUp/PageDown, bind() with the newest binding winning, and pending focus for unrendered cells. **Not exported**: ui_sdk_core.dart is not owned, so tests import `package:ui_sdk_core/src/grid_focus.dart`. | grid-focus-ctrl-ends, grid-cell-moved. |

Not ours: lib/src/virtualizer.dart has a `reveal()` center-alignment hunk. A fork of this audit had written the same change and I reverted it, but it is present again, presumably from the virtualizer-find group (test/upstream/virtualizer-find_test.dart). It is left as is.

Verification: `dart test` (ui_sdk_core): all 1987 pass, ~21 skipped. `dart analyze` (ui_sdk_core and ui_sdk_jaspr): no issues. `flutter test` (ui_sdk_flutter): all 500 pass.

## GAP list

### GAP (behavior missing or different in Dart)


### GAP-RENDERER (implemented in a renderer, but no browser test checks it)


### Fixes outside owned files

- Export `src/grid_focus.dart` from lib/ui_sdk_core.dart.
- Jaspr toast: ignore a second pointer during a swipe, and leave selectable text to mouse selection.
- overlays.dart: let the app tell the overlay host that it placed its own toast region.


## Per-file tables

### accordion.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 13 | single mode keeps one item open | PORTED | test/upstream/accordion_test.dart |
| 21 | multiple mode adds and removes items in order | PORTED | test/upstream/accordion_test.dart |
| 31 | arrays with the same items are the same value | PORTED | test/upstream/accordion_na_test.dart :: arrays with the same items are the same value (an equal list is no change, a reordered one is) |
| 39 | a store doesn't render again for an equal array | PORTED | test/upstream/accordion_na_test.dart :: a store doesn't render again for an equal array (the instance context is Dart's store) |
| 51 | values with spaces still make valid id references | PORTED | ui_sdk_jaspr/test/accordion_gaps_browser_test.dart |
| 62 | open items render expanded, others collapsed and hidden | PORTED | test/upstream/accordion_test.dart |
| 82 | closed panels kept mounted are hidden, or hidden until found | PORTED | test/upstream/accordion_test.dart |
| 97 | a disabled item disables its trigger, header and panel | PORTED | test/upstream/accordion_test.dart |
| 114 | changing an option renders the parts again | PORTED | test/upstream/accordion_test.dart |
| 127 | toggling reports the new value and a reason | PORTED | test/upstream/accordion_test.dart |
| 140 | multiple keeps every open item | PORTED | test/upstream/accordion_test.dart |
| 148 | without collapsible, the open item stays open and says so | PORTED | test/upstream/accordion_test.dart |
| 166 | a canceled change keeps the value | PORTED | test/upstream/accordion_test.dart |
| 176 | an item hears about its change first, and can cancel it | PORTED | test/upstream/accordion_test.dart |
| 192 | a controlled accordion waits for its new value | PORTED | test/upstream/accordion_test.dart |
| 202 | only the item find in page opened shows at once, not one a controlled value opens later | PORTED | test/upstream/accordion_test.dart |
| 218 | a canceled find in page doesn't stop the next opening from animating | PORTED | test/upstream/accordion_test.dart |
| 237 | a find in page a controlled parent ignores doesn't make its own opening later show at once | PORTED | test/upstream/accordion_test.dart |
| 250 | a controlled value passed as a new array each time doesn't render again | PORTED | test/upstream/accordion_test.dart |
| 259 | setting the value in single mode keeps the first item | PORTED | test/upstream/accordion_test.dart |
| 265 | a controller drives the accordion from anywhere | PORTED | test/upstream/accordion_test.dart |
| 280 | an item's index follows the order items register in | PORTED | test/upstream/accordion_test.dart |
| 292 | closing one item to open another tells both items | PORTED | test/upstream/accordion_test.dart |
| 307 | an item that refuses to close keeps the others closed too | PORTED | test/upstream/accordion_test.dart |
| 320 | openAll opens every enabled item, and closeAll closes them | PORTED | test/upstream/accordion_test.dart |
| 332 | closeAll leaves the one item that must stay open | PORTED | test/upstream/accordion_test.dart |
| 342 | details say whether they were canceled | PORTED | test/upstream/accordion_test.dart |

### collapsible.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 10 | renders closed by default, with the panel out of the page | PORTED | test/upstream/collapsible_test.dart |
| 21 | open renders the panel and the open attributes | PORTED | test/upstream/collapsible_test.dart |
| 36 | a kept or findable panel stays in the page, hidden | PORTED | test/upstream/collapsible_test.dart |
| 45 | toggling calls back with the reason, and can be canceled | PORTED | test/upstream/collapsible_test.dart |
| 62 | a controlled collapsible waits for its new value | PORTED | test/upstream/collapsible_test.dart |
| 72 | disabled marks every part and keeps the trigger focusable | PORTED | test/upstream/collapsible_test.dart |
| 82 | a controller drives it from anywhere | PORTED | test/upstream/collapsible_test.dart |
| 92 | only the opening find in page caused shows at once | PORTED | test/upstream/collapsible_test.dart |
| 106 | a canceled find in page doesn't stop the next opening from animating | PORTED | test/upstream/collapsible_test.dart |
| 121 | a find in page a controlled parent ignores doesn't make its own opening later show at once | PORTED | test/upstream/collapsible_test.dart |
| 133 | nothing calls back on mount | PORTED | test/upstream/collapsible_test.dart |

### details.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 23 | keys are the keyboard, and pointers say which kind they are | PORTED | ui_sdk_jaspr/test/input_source_gaps_browser_test.dart (trusted events described to the pure `InputSource.classify`, which `_sourceOf` now delegates to; a page can dispatch only untrusted events) |
| 42 | a click with no pointer or key behind it is virtual | PORTED | ui_sdk_jaspr/test/input_source_gaps_browser_test.dart (`InputSource.classify`) |
| 46 | a pointer with no size and no pressure is made up, so virtual | PORTED | ui_sdk_jaspr/test/input_source_gaps_browser_test.dart (`InputSource.classify`) |
| 59 | an event a script dispatched is programmatic | PORTED | ui_sdk_jaspr/test/input_source_gaps_browser_test.dart (`classify` of an untrusted event, plus a dispatched click through `InputSource.ofEvent` taking the ambient source) |
| 65 | controllers, removed items and resets are programmatic, whatever the event | COVERED | ui_sdk_core/test/collapsible_test.dart "change details preserve controller events, cancellation, and source"; ui_sdk_core/test/dialog_upstream_test.dart "a pending open resolves with reason unmount when the dialog leaves" (unmount is programmatic); `ValueChange` sets programmatic for imperative reasons |
| 77 | a change without an event takes the source of the change that caused it | COVERED | ui_sdk_core/test/dialog_test.dart "controlled close keeps the input source through acknowledgement and nested dismissal"; ui_sdk_core/test/menu_test.dart "an item and its menu action share the initiating source" |
| 90 | closing a menu with a key closes its open submenu with the same source | PORTED | test/upstream/details_na_test.dart :: closing a menu with a key closes its open submenu with the same source (onSubmenuClose runs in the closing change's source) |
| 110 | a change's source comes from its reason and its event | COVERED | ui_sdk_core/test/collapsible_test.dart "change details preserve controller events, cancellation, and source"; ui_sdk_core/test/toggle_group_test.dart "standalone toggle reports the event and source before the owner can veto" |
| 117 | isDismissal groups the reasons that dismiss a layer | PORTED | test/upstream/details_na_test.dart :: isDismissal groups the reasons that dismiss a layer |
| 141 | checking the reason narrows the event | N/A | TypeScript type-level narrowing (expectTypeOf); Dart's typed change classes are checked by the compiler. |
| 157 | extra fields survive the union, like a dialog's returnValue | N/A | TypeScript type-level check. |
| 169 | a string reason keeps the loose shape | N/A | TypeScript type-level check. |
| 173 | controller results are typed by the component's reasons and the result type | N/A | TypeScript type-level check. |

### carousel.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 56 | reads the track from any rotation, and refuses a layout that isn't one | N/A | Tests upstream's `measureTrack`/`placeSlides`, which recover the track from a CSS-order rotation. Dart keeps logical slide geometry and derives order from `CarouselController.trackIndex`/`logicalIndex`, so it never re-reads a rotated layout. Rotation behavior is covered by ui_sdk_core/test/carousel_test.dart "visible slide indexes survive regrouping, rotation and count changes" and "loop motion carries pixels across both seams with grouped, centered slides". |
| 72 | pages keep their slides' own order wherever the track starts | COVERED | ui_sdk_core/test/carousel_test.dart "visible slide indexes survive regrouping, rotation and count changes"; ui_sdk_jaspr/test/carousel_browser_test.dart "looping a native track keeps the original slide nodes during a backwards swipe from the beginning" |
| 79 | at rest, the current page moves mid-track with the same slides in view | N/A | Upstream's `loopRotation` choice of rotation and pixel delta at rest is internal to its CSS-order loop. Dart's `CarouselLoopMotion` anchors the current page by turns instead, with no equivalent rest rotation to compare. |
| 93 | a step past the end rotates only when the next page doesn't lie ahead | COVERED | ui_sdk_jaspr/test/carousel_browser_test.dart and ui_sdk_flutter/test/carousel_test.dart "seven Next presses animate forward around five slides (measured=$measured)" |
| 120 | loops seamlessly only with a page's step of room to either side | COVERED | ui_sdk_core/test/carousel_test.dart "measured tracks rotate only when enough scroll space remains on either side" |
| 134 | a track too short to rotate gives no rotation | COVERED | ui_sdk_core/test/carousel_test.dart "measured tracks rotate only when enough scroll space remains on either side" (a short track stops rotating) |
| 150 | one slide to a viewport makes one page per slide | PORTED | test/upstream/carousel_test.dart |
| 159 | pages that can't reach the start merge, like the last slides of a full row | PORTED | test/upstream/carousel_test.dart |
| 168 | groups page together and line up at their first slide | PORTED | test/upstream/carousel_test.dart |
| 177 | auto fits as many slides as the snapport shows | PORTED | test/upstream/carousel_test.dart |
| 196 | centered pages sit in the middle, with a margin that lines up the browser's snap | PORTED | test/upstream/carousel_test.dart |
| 206 | end alignment lines a page up with the viewport's end | PORTED | test/upstream/carousel_test.dart |
| 214 | scroll padding moves where pages line up | PORTED | test/upstream/carousel_test.dart |
| 222 | the nearest page wins, and none without pages | PORTED | test/upstream/carousel_test.dart |
| 232 | a slide counts once at least half of it shows | PORTED | test/upstream/carousel_test.dart |
| 240 | a slide larger than the viewport counts once it fills half of it | PORTED | test/upstream/carousel_test.dart |
| 249 | stops at the ends, or wraps with loop | PORTED | test/upstream/carousel_test.dart |
| 274 | ticks once per interval while running | PORTED | test/upstream/carousel_test.dart |
| 285 | a pause keeps the time left on the page | PORTED | test/upstream/carousel_test.dart |
| 301 | pauses stack: it resumes once every cause has gone | PORTED | test/upstream/carousel_test.dart |
| 316 | a page change gives the new page a full interval | PORTED | test/upstream/carousel_test.dart |
| 330 | renders the carousel pattern's roles before anything is measured | PORTED | ui_sdk_jaspr/test/carousel_gaps_server_test.dart (server render) |
| 346 | the viewport and slides snap natively, so they page before hydration | PORTED | ui_sdk_jaspr/test/carousel_gaps_server_test.dart (server render). Jaspr now also writes `scroll-snap-stop:always` on snapping slides and pages unless `skipSnaps`; slides grouped into pages snap through their page wrapper |
| 363 | Previous starts disabled and Next enabled, both still focusable | COVERED | ui_sdk_jaspr/test/carousel_browser_test.dart "carousel content accepts grid styling and exposes its live region to its controls" (Previous aria-disabled on the first page); ui_sdk_jaspr/test/carousel_primitive_browser_test.dart "an authored carousel scrolls to pages and follows scrolling" |
| 373 | indicators with a page select it, and the selected one holds the tab stop | PORTED | ui_sdk_jaspr/test/carousel_gaps_server_test.dart (server render) |
| 390 | rotation turns the live region off | COVERED | ui_sdk_jaspr/test/carousel_browser_test.dart "carousel content accepts grid styling and exposes its live region to its controls" (aria-live off and data-playing while playing) |
| 390 | the root's state says whether there's a previous and a next page | PORTED | test/upstream/carousel_test.dart (`CarouselRootState.canPrevious` / `canNext`) |
| 398 | pages before measuring, and reports why | PORTED | test/upstream/carousel_test.dart |
| 418 | before measuring, there's always a next page, no previous one on the first, and no progress | PORTED | test/upstream/carousel_test.dart: a carousel whose pages wait for `measure` (`CarouselController.measuring`: sized slides, no layout yet) can always go Next and can't go Previous from the first page, even looping; progress is 0. A fixed-page carousel knows its pages and is unchanged |
| 427 | a canceled change stays on the page | PORTED | test/upstream/carousel_test.dart |
| 451 | a page between two pages goes nowhere | PORTED | ui_sdk_core/test/upstream/carousel_test.dart :: controller a page between two pages goes nowhere. `CarouselController.go` takes an `int`, so 2.5 and NaN can't reach it from code; the untyped way in is the observed `setPage`, which refuses both without a page change and then takes page 2 (Dart index 1) |
| 439 | paging by the user stops rotation, with the same reason | PORTED | test/upstream/carousel_test.dart |
| 454 | a controller's paging leaves rotation running | PORTED | test/upstream/carousel_test.dart |

### carousel-snap.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 6 | slides grouped into pages snap one by one again once a page holds one slide | PORTED | ui_sdk_jaspr/test/carousel_gaps_browser_test.dart (`perPage` is fixed per `CarouselController`, so the test swaps a perPage 2 controller for a perPage 1 one; measured variable-size slides carry their own snap) |

### tree.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 154 | data gives every item its level and place among its siblings | PORTED | test/upstream/tree_test.dart |
| 172 | composed items take their level from the parents adapters pass | COVERED | ui_sdk_jaspr/test/tree_primitive_browser_test.dart "an authored tree roves focus, expands and selects" (composed child gets aria-level 2 from its parent); ui_sdk_core/test/tree_primitive_test.dart "a tree places items, roves focus, expands, selects and checks" |
| 183 | the current item takes the stop, and its ancestors start expanded | PORTED | test/upstream/tree_test.dart |
| 201 | a selected item hidden in a collapsed branch leaves the stop on the first item | PORTED | test/upstream/tree_test.dart |
| 209 | groups render only while expanded, unless kept mounted or findable | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "closed groups can inherit or override mounting and page search" (hidden until-found) and "tree group retains its child through exit..." |
| 222 | one item's value is a string, and many are a list | PORTED | test/upstream/tree_test.dart |
| 243 | Shift extends over the items that show, and Ctrl+A selects them all | PORTED | test/upstream/tree_test.dart |
| 263 | with `activation: "automatic"`, focus selects | PORTED | test/upstream/tree_test.dart |
| 271 | with `activation: "automatic"`, Right into a branch, Left out of it and typing select too | PORTED | test/upstream/tree_test.dart |
| 289 | with `activation: "automatic"`, Right into a branch whose children are loading selects the first once it shows | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "a second forward arrow waits for lazy children and respects focus ($destination)" (destination stay); ui_sdk_flutter/test/tree_test.dart "a second forward arrow selects the first lazy child when it arrives"; ui_sdk_core/test/tree_loading_test.dart "queued child navigation waits for controlled expansion" |
| 325 | with `activation: "automatic"`, the child of a loading branch keeps the key press that stepped into it | PORTED | test/upstream/tree_test.dart: `TreeController.key(event:)` keeps the key for a step into a loading branch, and the selection change carries it (`ValueChange.event`); both renderers pass their key event |
| 366 | with `activation: "automatic"`, the child of a loading branch selects nothing once focus moved on | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "a second forward arrow waits for lazy children and respects focus ($destination)" (destination other row) |
| 403 | with `activation: "automatic"`, the child of a loading branch selects nothing once focus left the tree | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "a second forward arrow waits for lazy children and respects focus ($destination)" (destination outside) |
| 442 | with `activation: "automatic"`, the child of a loading branch is selected inside a shadow root too | PORTED | ui_sdk_jaspr/test/tree_gaps_browser_test.dart (the rendered tree is moved into an open shadow root) |
| 489 | with `activation: "automatic"`, collapsing a loading branch forgets the key press that stepped into it | PORTED | test/upstream/tree_test.dart |
| 527 | `mode: "none"` writes no aria-selected and selects nothing | PORTED | test/upstream/tree_test.dart |
| 536 | Right expands, then steps in; Left steps out, then collapses | PORTED | test/upstream/tree_test.dart |
| 552 | a key on a child never reaches its parent's handler | PORTED | test/upstream/tree_test.dart |
| 566 | onAction hears how its item was chosen | PORTED | test/upstream/tree_test.dart (`onActionWithDetails` details `source`) |
| 565 | Up and Down skip items in collapsed branches; Home and End reach the ends | PORTED | test/upstream/tree_test.dart |
| 579 | `*` expands every sibling branch, and Alt+Right everything in one | PORTED | test/upstream/tree_test.dart |
| 592 | typeahead matches labels, never a branch's children | PORTED | test/upstream/tree_test.dart |
| 604 | right to left swaps Left and Right | PORTED | test/upstream/tree_test.dart |
| 616 | a branch shows mixed while only some of it is checked | PORTED | test/upstream/tree_test.dart |
| 636 | Space checks the focused item, and checking a branch checks what's in it | PORTED | test/upstream/tree_test.dart |
| 654 | disabled items keep their check | PORTED | test/upstream/tree_test.dart |
| 675 | development builds warn when checkboxes and a selection are both on | PORTED | test/upstream/tree_na_test.dart :: development builds warn when checkboxes and a selection are both on (debug-build print in TreeController) |
| 688 | items learn their place among their siblings once they're in the page | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "virtual rows retain hierarchy and End focuses the last leaf" (aria-level, aria-posinset, aria-setsize); ported "data gives every item its level and place among its siblings" covers the `TreeWindow` rows |
| 698 | a branch with no children loads them, then expands | PORTED | test/upstream/tree_test.dart |
| 720 | a failed load marks the branch, and the next expand tries again | PORTED | test/upstream/tree_test.dart |
| 740 | expanding again while loading cancels | COVERED | ui_sdk_core/test/tree_loading_test.dart "path branches precede files, load cancellation discards stale children and failure retries" |
| 759 | a key that moves past the rendered rows reports the row, and focus lands once it renders | COVERED | ui_sdk_flutter/test/tree_test.dart "virtual tree moves its window to the keyboard target"; ui_sdk_jaspr/test/tree_browser_test.dart "virtual rows retain hierarchy and End focuses the last leaf" |
| 786 | expands, collapses, reveals and focuses from outside | PORTED | test/upstream/tree_test.dart |
| 804 | focuses the item once a controlled tree's expanded value comes back | COVERED | ui_sdk_core/test/tree_test.dart "reveal waits for a controlled expansion and lands only on the latest requested item"; ui_sdk_jaspr/test/tree_browser_test.dart "controlled reveal focuses a nested row from outside the tree (virtual=$virtual)" |
| 827 | every item part hears the changes that touch it | N/A | Guards upstream's per-part `selects` subscriptions (`expectNoMissedUpdates`); Dart has no per-part subscriptions: one instance notification reaches every part. |

### tree-checked.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 40 | a branch is checked when all its leaves are, and mixed when some are | PORTED | test/upstream/tree-checked_test.dart |
| 48 | a branch in the value stands for everything in it | PORTED | test/upstream/tree-checked_test.dart |
| 55 | independent checks never cascade | PORTED | test/upstream/tree-checked_test.dart |
| 61 | a branch whose children haven't loaded checks like a leaf | PORTED | test/upstream/tree-checked_test.dart |
| 67 | checking a branch checks everything in it, reported per strategy | PORTED | test/upstream/tree-checked_test.dart |
| 83 | pressing a mixed branch checks everything in it, and a checked one unchecks it | PORTED | test/upstream/tree-checked_test.dart |
| 94 | refused items keep their state and shield what's under them | PORTED | test/upstream/tree-checked_test.dart |
| 103 | a branch held mixed by a refused leaf still unchecks what it can | PORTED | test/upstream/tree-checked_test.dart |
| 111 | independent checks toggle one item | PORTED | test/upstream/tree-checked_test.dart |

### tree-collection.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 20 | knows parents, children, levels and positions | PORTED | test/upstream/tree-collection_test.dart |
| 45 | a node listed as a branch is one before its children are known | PORTED | test/upstream/tree-collection_test.dart |
| 52 | children listed before their parent still nest, and an unknown parent puts a node at the top | N/A | Upstream builds the tree from flat parent-keyed nodes, so order and orphans matter; Dart trees take nested `TreeItem` data, where a child cannot precede or lack its parent. |
| 63 | only expanded branches show their children, and the answer is kept for the same list | PORTED | test/upstream/tree-collection_test.dart |
| 79 | a branch pushed into the same expanded list shows its children | N/A | Tests cache invalidation when a caller mutates the same JS array in place; Dart expansion is a controller-owned set, with no caller array to mutate. |
| 87 | unknown keys answer without throwing | PORTED | test/upstream/tree-collection_test.dart |
| 103 | lists data as nodes, with an empty children list as a branch | PORTED | test/upstream/tree-collection_test.dart |
| 110 | lists the rows that show with their levels, for a flat rendering | PORTED | test/upstream/tree-collection_test.dart |
| 124 | builds folders first, with full paths as values | PORTED | test/upstream/tree-collection_test.dart |
| 150 | a path listed twice is one item | PORTED | test/upstream/tree-collection_test.dart |

### tree-reorder.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 158 | subtreeEnd and placeOf read the outline | PORTED | test/upstream/tree_reorder_test.dart |
| 165 | depthRange keeps the row below with its parent | N/A | Upstream's `depthRange` helper is internal to its keyboard moves; Dart keeps the bound inside `_place`. The bounds are exercised by the ported Left/Right and "an item never takes another's children" cases. |
| 184 | movedRows moves an item with its children, shifting their depths | PORTED | test/upstream/tree_reorder_test.dart |
| 202 | Up and Down move an item and its children between rows, and Space drops it in one change | PORTED | test/upstream/tree_reorder_test.dart |
| 237 | keys a picked-up row swallows don't reach the page | PORTED | test/upstream/tree_reorder_test.dart; ui_sdk_jaspr/test/sortable_focus_browser_test.dart "keys a picked-up row swallows don't reach the page" |
| 237 | Left and Right take an item out a level and in one, as far as the rows around it allow | PORTED | test/upstream/tree_reorder_test.dart |
| 275 | focus moving to another row puts the picked-up row back | COVERED | ui_sdk_jaspr/test/sortable_focus_browser_test.dart "focus moving to another row puts the picked-up row back"; ui_sdk_flutter/test/sortable_focus_test.dart "focus moving to another row puts the picked-up row back" |
| 254 | an item never takes another's children: above a deeper row it goes in as deep | PORTED | test/upstream/tree_reorder_test.dart |
| 267 | moving through a deeper branch comes back out at the depth it aimed for | PORTED | test/upstream/tree_reorder_test.dart |
| 288 | rows inside a collapsed item are skipped, and dropping in one goes after its children | PORTED | test/upstream/tree_reorder_test.dart |
| 312 | maxDepth caps how deep an item goes | PORTED | test/upstream/tree_reorder_test.dart |
| 321 | maxDepth counts the rows under an item too | PORTED | test/upstream/tree_reorder_test.dart |
| 367 | a block as deep as maxDepth allows skips a slot where it would adopt the row below | PORTED | test/upstream/tree_reorder_test.dart |
| 336 | move() commits at once and reports the new parent | PORTED | test/upstream/tree_reorder_test.dart |
| 350 | a drag moves by the rows' middles and goes in a level for every indent sideways | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "outline supports nesting a branch below a collapsed row (pointer=$usePointer)" (one indent sideways nests under the row above); ui_sdk_flutter/test/reorder_test.dart "a branch nests under the previous parent with its descendants (pointer=$pointer)" |
| 376 | Escape during a drag puts the rows back | PORTED | ui_sdk_jaspr/test/reorder_gaps_browser_test.dart (SdkReorderTree) |
| 396 | a row dropped where it was keeps the owner's rows | PORTED | test/upstream/tree_reorder_test.dart |
| 411 | a moved row lands where the user put it, among the owner's rows | PORTED | test/upstream/tree_reorder_test.dart |
| 501 | a held row stays under its parent when the owner moves that parent | PORTED | test/upstream/tree_reorder_test.dart |
| 537 | a held row keeps its place when the owner deletes the sibling before it | PORTED | test/upstream/tree_reorder_test.dart |
| 444 | a row the owner deletes ends the move | PORTED | test/upstream/tree_reorder_test.dart |

### waterfall.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 42 | the range runs from the earliest start to the latest end | PORTED | test/upstream/waterfall_test.dart |
| 47 | a span is placed as a share of the range, clamped to its edges | PORTED | test/upstream/waterfall_test.dart |
| 62 | ticks a step apart read differently, however late the range | PORTED | test/upstream/waterfall_test.dart |
| 80 | ticks fall on round times and never pass the limit | PORTED | test/upstream/waterfall_test.dart |
| 92 | times read in milliseconds, seconds or minutes | PORTED | test/upstream/waterfall_test.dart |
| 102 | rows render their level, place, expansion and placement on the server | PORTED | test/upstream/waterfall_test.dart |
| 127 | the bar names the span's start and duration, in a label of your own too | PORTED | test/upstream/waterfall_test.dart |
| 147 | a range of your own moves every bar | PORTED | test/upstream/waterfall_test.dart |
| 157 | the axis follows a range changed in place | PORTED | test/upstream/waterfall_test.dart |
| 172 | the visible rows follow the expanded spans | PORTED | test/upstream/waterfall_test.dart |
| 188 | the controller expands, collapses and selects | PORTED | test/upstream/waterfall_test.dart |
| 218 | selecting, expanding and moving the stop reach the rows they change | N/A | Guards upstream's per-part `selects` subscriptions (`expectNoMissedUpdates`); Dart has no per-part subscriptions: one instance notification reaches every part. |

### timeline.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 12 | the root is a vertical list by default | PORTED | test/upstream/timeline_test.dart |
| 20 | an unknown orientation is vertical | N/A | Dart orientation is the typed `horizontal` bool, so an unknown orientation string cannot be passed. |
| 28 | a feed is busy only while busy is set | PORTED | test/upstream/timeline_test.dart |
| 41 | a list ignores busy | PORTED | ui_sdk_jaspr/test/timeline_gaps_browser_test.dart |
| 46 | items are list items in a list and articles in a feed | PORTED | ui_sdk_jaspr/test/timeline_gaps_browser_test.dart |
| 56 | the first item holds the tab stop before items bind | PORTED | test/upstream/timeline_test.dart |
| 62 | the current item says it's the current step | PORTED | test/upstream/timeline_test.dart |
| 78 | markers and connectors are hidden from assistive technology | PORTED | ui_sdk_jaspr/test/timeline_gaps_browser_test.dart |
| 87 | the current item takes the tab stop once items bind | COVERED | ui_sdk_core/test/timeline_test.dart "current step is preferred and reorder preserves focus by value" |
| 103 | an item is named by its title and described by its time and description | COVERED | ui_sdk_jaspr/test/timeline_browser_test.dart "feed traversal from nested controls, reorder and live orientation" (aria-describedby from time and description); aria-labelledby and data-first/data-last are not asserted |
| 119 | a feed's articles say where they sit | COVERED | ui_sdk_jaspr/test/timeline_browser_test.dart "feed traversal from nested controls, reorder and live orientation" (aria-posinset in a feed, removed in a list); ui_sdk_jaspr/test/timeline_primitive_browser_test.dart "authored timeline items rove focus in document order" (posinset and setsize) |

### resizable.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 45 | numbers are percentages, and pixel and rem sizes resolve against the space | PORTED | test/upstream/resizable_test.dart |
| 52 | pixel sizes stay unknown until the group is measured | PORTED | test/upstream/resizable_test.dart |
| 57 | constraints keep collapsed at most the minimum and the maximum at least the minimum | PORTED | test/upstream/resizable_test.dart |
| 73 | an open panel collapses past half the way to collapsed, and stops at its minimum before | PORTED | test/upstream/resizable_test.dart |
| 78 | a collapsed panel opens to its minimum past half the way there | PORTED | test/upstream/resizable_test.dart |
| 83 | keys collapse one step past the minimum and open one step out | PORTED | test/upstream/resizable_test.dart |
| 88 | a panel that can't collapse stops at its minimum | PORTED | test/upstream/resizable_test.dart |
| 94 | the panels on either side give and take the same amount | PORTED | test/upstream/resizable_test.dart |
| 99 | returns the same array when nothing can move | PORTED | test/upstream/resizable_test.dart |
| 106 | a panel at its minimum passes the rest on to the next one | PORTED | test/upstream/resizable_test.dart |
| 111 | a disabled handle stops the cascade either way, so the panels past it keep their sizes | PORTED | test/upstream/resizable_test.dart |
| 129 | a handle's bounds stop at a disabled handle | PORTED | test/upstream/resizable_test.dart |
| 138 | the growing panel stops at its maximum | PORTED | test/upstream/resizable_test.dart |
| 144 | a shrinking panel collapses past half the way, and the other takes all it frees | PORTED | test/upstream/resizable_test.dart |
| 150 | dragging a collapsed panel open snaps it to its minimum | PORTED | test/upstream/resizable_test.dart |
| 156 | a collapse that frees more than the other panel can take stops at the minimum | PORTED | test/upstream/resizable_test.dart |
| 161 | a collapsed panel stays shut when its neighbours can't free its minimum | PORTED | test/upstream/resizable_test.dart |
| 166 | Home and End go as far as the panels allow | PORTED | test/upstream/resizable_test.dart |
| 177 | every handle's bounds at once match each handle's own | N/A | Upstream checks its all-handles-at-once `handleBounds` optimization against the per-handle helper; Dart has only the per-handle `ResizableController.bounds(h)`, whose cases are ported in the preceding handle-bounds tests. |
| 256 | every handle's bounds at once work each handle out alone when a panel can collapse or is out of its bounds | PORTED | test/upstream/resizable_test.dart |
| 269 | a layout that doesn't add up to 100 is scaled | PORTED | test/upstream/resizable_test.dart |
| 273 | sizes settle into their bounds, and the difference goes to panels that can take it | PORTED | test/upstream/resizable_test.dart |
| 278 | collapsed panels stay collapsed | PORTED | test/upstream/resizable_test.dart |
| 287 | a collapsed panel stays collapsed when the panel before it can't take the rest | PORTED | test/upstream/resizable_test.dart |
| 296 | the rest opens a collapsed panel when it fits there | PORTED | test/upstream/resizable_test.dart |
| 305 | panels without a default share what's left evenly | PORTED | test/upstream/resizable_test.dart |
| 314 | panels that stay keep their sizes relative to each other when one comes | PORTED | test/upstream/resizable_test.dart |
| 329 | resizing a panel goes through the handle after it, or before it for the last | PORTED | test/upstream/resizable_test.dart |
| 335 | Enter collapses the panel before a handle, or the one after when only it can | PORTED | test/upstream/resizable_test.dart |
| 341 | arrows follow the axis, and swap right to left | PORTED | test/upstream/resizable_test.dart |
| 368 | each set of panels keeps its own layout | PORTED | test/upstream/resizable_test.dart |
| 377 | broken or blocked storage loads nothing | PORTED | test/upstream/resizable_test.dart |
| 405 | starts at its panels' defaults without reporting a change | PORTED | test/upstream/resizable_test.dart |
| 412 | a drag reports every move and completes once | PORTED | test/upstream/resizable_test.dart |
| 433 | a controlled group whose owner passes back the last move after the drag ends saves that move | PORTED | test/upstream/resizable_test.dart |
| 466 | a controlled group whose owner ignores the drag completes and saves nothing | PORTED | test/upstream/resizable_test.dart |
| 492 | arrows move a handle, and leave Alt, Control and Meta to the browser | PORTED | ui_sdk_jaspr/test/resizable_gaps_browser_test.dart |
| 517 | a canceled change keeps the layout | PORTED | test/upstream/resizable_test.dart |
| 526 | the controller collapses and expands back to the size before | PORTED | test/upstream/resizable_test.dart |
| 540 | a controlled layout applies once it fits the panels | PORTED | test/upstream/resizable_test.dart |
| 548 | pixel bounds hold as the group shrinks, with the resize reason | PORTED | test/upstream/resizable_test.dart |

### resizable-props.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 12 | a panel whose minimum grows past its size while mounted grows to it | PORTED | test/upstream/resizable-props_test.dart |
| 35 | a controlled layout is asked to grow a panel whose minimum grows past it | PORTED | test/upstream/resizable-props_test.dart |
| 56 | a controlled owner that ignores a bounds resize can still be asked for a later one | PORTED | test/upstream/resizable-props_test.dart |
| 80 | bounds that change on two panels in one render ask a controlled owner once, after the render | PORTED | test/upstream/resizable-props_test.dart |
| 103 | a group that shrinks as a panel's pixel minimum changes fits the new minimum to the new size | PORTED | test/upstream/resizable-props_test.dart |
| 137 | a collapsed panel whose collapsedSize changes while mounted takes the new size | PORTED | test/upstream/resizable-props_test.dart |
| 176 | a bounds change during a drag the owner cancels keeps the uncontrolled layout | PORTED | test/upstream/resizable-props_test.dart |
| 190 | a bounds change during a drag fits the next move and the drag's end, asking the owner each time | PORTED | test/upstream/resizable-props_test.dart |
| 220 | space that changes a pixel minimum during a drag fits at the drag's end | PORTED | test/upstream/resizable-props_test.dart |
| 248 | a group that grows as a panel's pixel minimum changes fits the new minimum to the new size | PORTED | test/upstream/resizable_props_test.dart; ui_sdk_jaspr/test/resizable_pixel_bounds_browser_test.dart; ui_sdk_flutter/test/resizable_primitive_test.dart. New `ResizableApi.bindSpace`: renderers hand the group's current size to the panel sync, so a changed pixel bound resolves against the new size |
| 281 | a render that keeps a panel's size props measures nothing | PORTED | test/upstream/resizable-props_test.dart |
| 313 | disabling a group as its drag ends on new bounds commits and saves once | PORTED | test/upstream/resizable-props_test.dart |
| 334 | a handle disabled mid-drag stops following the pointer, like a disabled group | PORTED | ui_sdk_core/test/upstream/resizable_props_test.dart; ui_sdk_jaspr/test/resizable_gaps_browser_test.dart. New `ResizableController.setHandleDisabled`; disabling the moving handle ends the run and commits once, and `drag()` re-checks `locked` |
| 377 | a group disabled mid-drag gives the page back its cursor, text selection and iframes | PORTED | packages/ui_sdk_jaspr/test/resizable_drag_styles_gaps_browser_test.dart :: same name. SdkResizable now writes upstream's page-wide drag style (cursor, `user-select:none`, iframe `pointer-events:none`) during a mouse or pen drag and removes it at drag end, controller swap (a disabled group) or dispose. |
| 432 | a touch drag resizes without writing the page's cursor and selection styles | PORTED | packages/ui_sdk_jaspr/test/resizable_drag_styles_gaps_browser_test.dart :: same name. A touch drag skips the page-wide style. |
| 482 | a press outside every group measures no handle | N/A | Upstream listens for presses on the document; the Jaspr handle listens on its own element, so an outside press never reaches it. |

### resizable-selects.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 81 | no part misses a change | N/A | Guards upstream's per-part `selects` subscriptions (`expectNoMissedUpdates`); Dart has no per-part subscriptions: one instance notification reaches every part. |
| 186 | a hover reads which handles are disabled again | COVERED | Handle bounds account for a disabled handle beyond: ported resizable "a disabled handle stops the cascade either way, so the panels past it keep their sizes" and ui_sdk_core/test/resizable_test.dart "a drag redistributes from the nearest panel until a locked separator". Upstream's re-read on hover belongs to its document hover tracker, which Dart has no counterpart for. |
| 214 | a move works out which handles are locked once, not once per handle | N/A | Counts getter reads per move, an upstream performance property of its props objects; no Dart counterpart. |

### scroll-area.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 26 | a thumb is as long as the visible share of the content | PORTED | test/upstream/scroll-area_test.dart |
| 30 | a thumb moves along the rest of the track as the content scrolls | PORTED | test/upstream/scroll-area_test.dart |
| 35 | a thumb never shrinks below the minimum, and still reaches the end | PORTED | test/upstream/scroll-area_test.dart |
| 43 | a rubber band past either end keeps the thumb in the track | PORTED | test/upstream/scroll-area_test.dart |
| 48 | a thumb without a track or content has no size | PORTED | test/upstream/scroll-area_test.dart |
| 56 | dragging the thumb scrolls as far along the content as along the track | PORTED | test/upstream/scroll-area_test.dart |
| 62 | a thumb as long as its track doesn't move or divide by zero | PORTED | test/upstream/scroll-area_test.dart |
| 71 | a point on the track centers the thumb there | PORTED | test/upstream/scroll-area_test.dart |
| 77 | a press before or after the thumb pages that way, and on it doesn't | PORTED | test/upstream/scroll-area_test.dart |
| 87 | content within a pixel of an edge is at that edge | PORTED | test/upstream/scroll-area_test.dart |
| 93 | edges report the distance to each end and the progress | PORTED | test/upstream/scroll-area_test.dart |
| 103 | content that fits is at both ends and doesn't overflow | PORTED | test/upstream/scroll-area_test.dart |
| 116 | a Firefox wheel in lines or pages scrolls as far as one in pixels | PORTED | ui_sdk_core/test/upstream/scroll_area_test.dart (new core `wheelPixels`, used by the Jaspr scrollbar wheel); ui_sdk_jaspr/test/scroll_area_gaps_browser_test.dart |
| 131 | always shows even without overflow | PORTED | test/upstream/scroll-area_test.dart |
| 135 | auto shows whenever there's overflow | PORTED | test/upstream/scroll-area_test.dart |
| 140 | scroll shows while scrolling or dragging, not on hover | PORTED | test/upstream/scroll-area_test.dart |
| 147 | hover shows on hover too, but never without overflow | PORTED | test/upstream/scroll-area_test.dart |
| 156 | moving away from the end lets go, whatever moved it | PORTED | test/upstream/scroll-area_test.dart |
| 160 | content growing or the end being reached keeps following | PORTED | test/upstream/scroll-area_test.dart |
| 167 | reaching the end while moving toward it follows again, and nothing else does | PORTED | test/upstream/scroll-area_test.dart |
| 173 | keys that scroll toward the start let go, but not while typing | PORTED | ui_sdk_core/test/upstream/scroll_area_test.dart (new core `scrollsTowardStart`, used by the Jaspr viewport keydown); ui_sdk_jaspr/test/scroll_area_gaps_browser_test.dart |
| 183 | the server assumes custom scrollbars, so native ones never flash | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_server_test.dart |
| 189 | scrollbars are hidden from assistive technology and hidden without overflow | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_server_test.dart; ui_sdk_jaspr/test/scroll_area_gaps_browser_test.dart (corner). Jaspr now hides a scrollbar without overflow with `display:none`, as upstream |
| 196 | type always shows the scrollbar even without overflow | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_server_test.dart |
| 201 | a horizontal scrollbar runs along the bottom, short of the corner | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_server_test.dart. Jaspr now ends the scrollbars at `var(--scroll-area-corner-width,0px)` / `var(--scroll-area-corner-height,0px)` |
| 217 | sticking to the end, it follows from the start, and its button starts hidden | PORTED | test/upstream/scroll-area_test.dart |
| 227 | a controller reads the area it's attached to | PORTED | test/upstream/scroll-area_test.dart |

### scroll-area-tab-stop.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 14 | a viewport that doesn't scroll leaves the tab order, so a browser can't make it a stop | COVERED | ui_sdk_jaspr/test/scroll_area_browser_test.dart "viewport tab order follows overflow and live focusable content" (a viewport without overflow has tabindex -1) |

### image-cropper.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 25 | setCrop keeps the crop inside the image, at the ratio and above the minimum | PORTED | test/upstream/image-cropper_test.dart |
| 57 | setCrop throws for %j and keeps the crop | PORTED | ui_sdk_core/test/upstream/image_cropper_test.dart :: image cropper setCrop throws for %j and keeps the crop. `ImageCropperController.setCrop` takes a typed `CropValue`, so the six shapes can't reach it from code; the untyped way in is the observed setCrop (`writeAgentCrop`), which refuses each (returns false rather than throwing a TypeError), keeps the same crop and reports no change |
| 57 | setCrop of the crop it has changes nothing, and a rounded crop stays inside the image | PORTED | test/upstream/image-cropper_test.dart |
| 77 | shows no crop until the image loads, then crops four fifths of the largest box at the ratio | PORTED | test/upstream/image-cropper_test.dart |
| 107 | a default crop given after the instance is made still starts the first image's crop | PORTED | test/upstream/image-cropper_test.dart |
| 115 | a frame starts with the largest crop, and a box never below its minimum | PORTED | test/upstream/image-cropper_test.dart |
| 130 | arrows move the crop inside the image, ten times as far with Shift, and commit each press | PORTED | test/upstream/image-cropper_test.dart |
| 146 | arrows on a handle move its edges, and a ratio holds | PORTED | test/upstream/image-cropper_test.dart |
| 174 | zoom shrinks the crop about its middle, from 1 to maxZoom | PORTED | test/upstream/image-cropper_test.dart |
| 193 | a quarter turn turns the crop with the image and swaps the flips | PORTED | test/upstream/image-cropper_test.dart |
| 220 | at a fixed ratio, a turn keeps the crop's zoom and shape | PORTED | test/upstream/image-cropper_test.dart |
| 237 | a flip mirrors the crop across the image | PORTED | test/upstream/image-cropper_test.dart |
| 248 | a controlled crop changes only when the owner passes it back | PORTED | test/upstream/image-cropper_test.dart |
| 261 | a controlled crop changed in place moves the cropper | PORTED | test/upstream/image-cropper_test.dart |
| 270 | a new ratio fits the crop about its middle | PORTED | test/upstream/image_cropper_test.dart: `ImageCropperController.setAspect` fits the crop about its middle (`CropReason.aspectRatioChange`), and the primitive calls it rather than rebuilding |
| 290 | a new image loads again and starts its own crop | PORTED | test/upstream/image-cropper_test.dart |
| 309 | nothing changes while disabled, and the buttons are disabled | PORTED | test/upstream/image-cropper_test.dart |
| 320 | a drag or a pan stops where it is once the cropper is disabled | PORTED | test/upstream/image-cropper_test.dart |
| 382 | Escape during a drag or a pan puts the crop back, and reports the last pointer event | PORTED | test/upstream/image-cropper_test.dart |
| 438 | a box shows the whole image, and a frame shows the crop as large as it fits | PORTED | test/upstream/image-cropper_test.dart |

### image-cropper-zoom-repeat.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 5 | the zoom input read back at the precision it keeps changes no crop | PORTED | test/upstream/image-cropper-zoom-repeat_test.dart |

### image.test.ts

New in this pass: `cropImage` did not exist. Core `lib/src/image_crop.dart` adds `ImageCrop`, `CropImageOptions`, `CropShape`, `cropOutputSize`, `drawImageCrop`, `cropFileName` and `cropImageWith` (upstream's steps with the platform's load, encode and file passed in); Jaspr `lib/src/crop_image.dart` adds `cropImage(source, crop, [options])`, which returns a `web.File` through `createImageBitmap` and `OffscreenCanvas`.

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 99 | cuts the region at its own size, as PNG named after the source | PORTED | test/upstream/image_test.dart (fake canvas, as upstream); ui_sdk_jaspr/test/image_verify_browser_test.dart (real OffscreenCanvas) |
| 111 | scales to an output width, keeping the crop's ratio | PORTED | test/upstream/image_test.dart (fake canvas, as upstream); ui_sdk_jaspr/test/image_verify_browser_test.dart (real OffscreenCanvas) |
| 128 | turns the image before taking the region, with x and y in the turned image | PORTED | test/upstream/image_test.dart (fake canvas, as upstream); ui_sdk_jaspr/test/image_verify_browser_test.dart (real OffscreenCanvas) |
| 134 | mirrors the turned image | PORTED | test/upstream/image_test.dart (fake canvas, as upstream); ui_sdk_jaspr/test/image_verify_browser_test.dart (real OffscreenCanvas) |
| 139 | a circle clips to the ellipse inside the output | PORTED | test/upstream/image_test.dart (fake canvas, as upstream); ui_sdk_jaspr/test/image_verify_browser_test.dart (real OffscreenCanvas) |
| 148 | names the file by the type the browser wrote | PORTED | test/upstream/image_test.dart (fake canvas, as upstream) |
| 158 | a crop with no area throws | PORTED | test/upstream/image_test.dart (fake canvas, as upstream); ui_sdk_jaspr/test/image_verify_browser_test.dart (real OffscreenCanvas) |

### avatar.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 7 | reads an image's status without waiting for an event | COVERED | ui_sdk_core/test/avatar_test.dart "cached image survives replacement and stale results cannot overwrite it" (`sourceChanged(loaded:)` settles a cached or broken image without an event); the DOM read of `complete`/`naturalWidth` is in ui_sdk_jaspr/lib/src/avatar.dart:81 and exercised by ui_sdk_jaspr/test/avatar_browser_test.dart "loaded, replaced, failed and removed image update slots and callbacks" |
| 20 | renders the fallback and a hidden image until the image loads | COVERED | ui_sdk_jaspr/test/avatar_test.dart "initial markup loads an invisible image and honors fallback delay" (fallback present, image aria-hidden, data-loading-status idle) |
| 30 | a fallback with a delay isn't rendered at first, server markup included | COVERED | ui_sdk_jaspr/test/avatar_test.dart "initial markup loads an invisible image and honors fallback delay" (server markup omits a delayed fallback); ui_sdk_core/test/avatar_test.dart "fallback delay is measured from mount" |

### button.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 19 | debug logs the pending and error changes a press makes | PORTED | test/upstream/button_na_test.dart :: debug logs the pending and error changes a press makes (new SdkButtonOptions id/debug) |
| 36 | without debug, a press logs nothing | PORTED | test/upstream/button_na_test.dart :: without debug, a press logs nothing |
| 44 | the next press clears the last error, and a success keeps it clear | PORTED | test/upstream/button_test.dart |
| 66 | a handler that throws sets the error without going pending | PORTED | test/upstream/button_test.dart |
| 81 | a failed action warns with the error in development, thrown or rejected | PORTED | test/upstream/button_na_test.dart :: a failed action warns with the error in development, thrown or rejected (debug-build print in ButtonAction.press) |
| 102 | a failed action keeps its error in strict mode instead of throwing | PORTED | packages/ui_sdk_core/test/upstream/button_test.dart :: same name, with `SdkDevtools.strict` on. The failure message is a development print, never a strict-mode throw, like upstream's `note`. |
| 130 | a successful action warns nothing | PORTED | test/upstream/button_na_test.dart :: a successful action warns nothing |
| 150 | says nothing before a second, then Loading once | PORTED | test/upstream/button_test.dart |
| 163 | an action that settles within a second says nothing | PORTED | test/upstream/button_test.dart |
| 172 | a button that leaves the page while pending says nothing | PORTED | test/upstream/button_test.dart |
| 180 | a button that settles or leaves while the announcer loads says nothing | N/A | Covers upstream's lazily loaded announcer module; Dart exposes the due announcement synchronously on the root part. |
| 191 | pendingAnnouncement replaces the text, and an empty one says nothing | PORTED | test/upstream/button_test.dart |
| 199 | a pending button is aria-disabled until it settles, without the native attribute | PORTED | test/upstream/button_test.dart |
| 212 | a button disabled anyway stays aria-disabled after it settles | PORTED | test/upstream/button_test.dart |

### busy-click.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 38 | a click on a busy page keeps the menu it opened | PORTED | ui_sdk_jaspr/test/busy_click_gaps_browser_test.dart (the release is made with the press and dispatched 300ms later, so its timeStamp is the press time) |
| 51 | a click on a busy page doesn't choose the option that opened under it | PORTED | ui_sdk_jaspr/test/busy_click_gaps_browser_test.dart |

### meter.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 7 | a meter reads its range and value | PORTED | test/upstream/meter_test.dart |
| 22 | a meter has no status attributes, at any value | PORTED | test/upstream/meter_test.dart |
| 40 | parts receive the value and where it sits | PORTED | test/upstream/meter_test.dart |
| 50 | a value outside the bounds reads as the nearest bound | PORTED | test/upstream/meter_test.dart |
| 61 | a value that isn't a number reads as the minimum | PORTED | test/upstream/meter_test.dart |
| 67 | a unit format reads the value itself | PORTED | test/upstream/meter_test.dart |
| 79 | a value label receives a value and a percent that are never null | PORTED | test/upstream/meter_test.dart |
| 96 | a new value updates every part | PORTED | test/upstream/meter_test.dart |
| 108 | the meter stays named while any of its labels is on the page | PORTED | ui_sdk_jaspr/test/gauges_gaps_browser_test.dart (Jaspr labels are declarative: the meter is named by whichever labels render) |

### gauge.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 12 | places a value between the bounds, clamped | PORTED | test/upstream/gauge_test.dart |
| 19 | treats a maximum below the minimum as the minimum | PORTED | test/upstream/gauge_test.dart |
| 26 | formats the share of the range as a percent by default | PORTED | test/upstream/gauge_test.dart |
| 31 | formats the value itself in any other style | PORTED | test/upstream/gauge_test.dart |
| 40 | formats in the locale it's given | PORTED | test/upstream/gauge_test.dart |
| 46 | formats with a function | PORTED | test/upstream/gauge_test.dart |
| 57 | a progress bar reads its range and value | PORTED | test/upstream/gauge_test.dart |
| 72 | an indeterminate progress bar has no value | PORTED | test/upstream/gauge_test.dart |
| 81 | a progress bar at its maximum is complete | PORTED | test/upstream/gauge_test.dart |
| 87 | a value label replaces the formatted value for screen readers | PORTED | test/upstream/gauge_test.dart |
| 102 | the bar stays named while any of its labels is on the page | PORTED | ui_sdk_jaspr/test/gauges_gaps_browser_test.dart (SdkProgress) |

### gauge-value-hidden.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 6 | the visible value of a progress bar and a meter is hidden from screen readers | PORTED | test/upstream/gauge-value-hidden_test.dart |

### pagination.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 30 | no pages is an empty range | PORTED | test/upstream/pagination_test.dart |
| 35 | one page is just that page | PORTED | test/upstream/pagination_test.dart |
| 39 | counts that fit show every page | PORTED | test/upstream/pagination_test.dart |
| 44 | the first page past the fit gets one gap | PORTED | test/upstream/pagination_test.dart |
| 57 | the middle of a long range has a gap on each side | PORTED | test/upstream/pagination_test.dart |
| 78 | the length never changes across the pages of a count | PORTED | test/upstream/pagination_test.dart |
| 97 | a gap of one page shows that page instead | PORTED | test/upstream/pagination_test.dart |
| 102 | every page appears once, in order, and the current one is always there | PORTED | test/upstream/pagination_test.dart |
| 117 | ellipses only stand for hidden pages | PORTED | test/upstream/pagination_test.dart |
| 136 | siblings widen the window around the current page | PORTED | test/upstream/pagination_test.dart |
| 170 | even and odd sibling counts both keep the window centered on the current page | PORTED | test/upstream/pagination_test.dart |
| 183 | boundaries keep more pages at each end | PORTED | test/upstream/pagination_test.dart |
| 204 | no boundaries still shows the end page when the gap would hide only it | PORTED | test/upstream/pagination_test.dart |
| 210 | pages out of range are clamped | PORTED | test/upstream/pagination_test.dart |
| 216 | fractions and negative settings are made whole and non-negative | PORTED | test/upstream/pagination_test.dart |
| 224 | a huge count stays short | PORTED | test/upstream/pagination_test.dart |
| 237 | the ends of a long range | PORTED | test/upstream/pagination_test.dart |
| 244 | clampPage keeps pages within the count, and at least 1 | PORTED | test/upstream/pagination_test.dart |
| 251 | pageCountOf rounds up, and is never less than 1 | PORTED | test/upstream/pagination_test.dart |
| 264 | starts on page 1, or the default page | PORTED | test/upstream/pagination_test.dart |
| 271 | pageCount comes from total and pageSize | PORTED | test/upstream/pagination_test.dart |
| 278 | next, previous, first and last stop at the ends | PORTED | test/upstream/pagination_test.dart |
| 296 | setPage clamps, and does nothing for the current page | PORTED | test/upstream/pagination_test.dart |
| 305 | a canceled change keeps the page | PORTED | test/upstream/pagination_test.dart |
| 315 | a controlled page waits for the owner | PORTED | test/upstream/pagination_test.dart |
| 328 | a controlled page past a shrinking count shows the last page | PORTED | test/upstream/pagination_test.dart |
| 335 | the range is the same array until it changes | N/A | Dart recomputes the range as a fresh List on each read, and renderers compare by value, so there is no array identity to keep. |
| 343 | parts are buttons, or links with getHref | PORTED | test/upstream/pagination_test.dart |
| 364 | a step at its end is aria-disabled, and a link loses its href | PORTED | test/upstream/pagination_test.dart |
| 388 | presses without an event page it | PORTED | test/upstream/pagination_test.dart |
| 399 | a disabled pagination ignores presses on every page and step, but not its controller | PORTED | test/upstream/pagination_test.dart |
| 426 | a controller step in the same task as a step link's press goes from the new page | PORTED | test/upstream/pagination_test.dart |

### toast.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 30 | a message or options make a toast, newest first, with an id | PORTED | test/upstream/toast_test.dart |
| 46 | a message with options merges them | PORTED | test/upstream/toast_test.dart |
| 56 | framework elements are content, not options | N/A | Detects React elements passed as content; Dart toast titles are typed strings. |
| 63 | shorthands set the type, errors are assertive and loading stays | PORTED | test/upstream/toast_test.dart |
| 78 | the toaster's duration is the default, and Infinity stays | PORTED | test/upstream/toast_test.dart |
| 88 | a toast with an id that's showing is updated, not added again | PORTED | test/upstream/toast_test.dart |
| 100 | update changes a showing toast and never brings back a closed one | PORTED | test/upstream/toast_test.dart |
| 110 | dismiss closes one toast by id, or all of them, and reports why | PORTED | test/upstream/toast_test.dart |
| 125 | onDismiss can keep a toast | PORTED | test/upstream/toast_test.dart |
| 135 | a promise toast loads, then shows the result with a fresh duration | PORTED | test/upstream/toast_test.dart |
| 158 | a rejected promise turns into an error | PORTED | test/upstream/toast_test.dart |
| 175 | a function that throws before it returns a promise turns into an error | PORTED | test/upstream/toast_test.dart |
| 192 | a promise toast dismissed while loading stays closed | PORTED | test/upstream/toast_test.dart |
| 205 | the first toast asks the overlay host for a region, unless the app placed one | PORTED | test/upstream/toast_test.dart: `Toaster.needsRegion` asks the overlay host for a region only when a toast shows with none attached (`Toaster.attachRegion`, which `ToastRegionController.attach` calls) |
| 231 | a shown toast expires after its duration | PORTED | test/upstream/toast_test.dart |
| 241 | Infinity never expires | PORTED | test/upstream/toast_test.dart |
| 249 | pausing keeps the time left, and resuming continues from it | PORTED | test/upstream/toast_test.dart |
| 264 | pause reasons hold separately: one clearing never resumes while another holds | PORTED | test/upstream/toast_test.dart |
| 278 | a toast pushed out of view waits with its time, and one never shown never starts | PORTED | test/upstream/toast_test.dart |
| 292 | an update restarts the countdown, and a held toast waits | PORTED | test/upstream/toast_test.dart |
| 308 | a canceled timeout counts the full duration again, and a pause only pauses it | PORTED | test/upstream/toast_test.dart |
| 330 | a duration changed from Infinity to a number starts counting | PORTED | test/upstream/toast_test.dart |
| 342 | directions follow the side, and the alignment in the writing direction | PORTED | test/upstream/toast_test.dart |
| 349 | a press becomes a swipe past a few pixels, on an axis with a direction | PORTED | test/upstream/toast_test.dart (`swipeAxis`, `toastSwipeDirections`); ui_sdk_jaspr/test/toast_swipe_browser_test.dart |
| 356 | movement toward a direction is free, and against it resists | PORTED | test/upstream/toast_test.dart (`swipeOffset`); ui_sdk_jaspr/test/toast_swipe_browser_test.dart |
| 363 | far enough or fast enough dismisses, toward allowed directions only | PORTED | test/upstream/toast_test.dart |
| 397 | offsets add up the heights in front, and closing toasts keep their place | COVERED | ui_sdk_jaspr/test/toast_browser_test.dart "stack measurement and inert exit follow CSS animation completion" (--toast-offset sums the heights in front); ui_sdk_core/test/toast_test.dart "leaving entries retain their index and pending announcements wait one second" |
| 418 | focus goes to the next toast, else the one before, else back | PORTED | test/upstream/toast_test.dart (`focusAfterClose`); ui_sdk_jaspr/test/toast_browser_test.dart: the Jaspr region moves focus to the next toast, else the one before, else back |
| 426 | without an alert dialog of yours, the overlay host renders one and it answers | PORTED | test/upstream/toast_test.dart |
| 445 | questions the host renders wait for the one before | COVERED | ui_sdk_core/test/confirm_test.dart "concurrent questions receive their own answer and unmount drains the queue"; ui_sdk_jaspr/test/dialog_browser_test.dart "confirm host focuses Cancel and advances the question queue"; ui_sdk_flutter/test/dialog_test.dart "confirm host queues two questions and honors cancel" |
| 466 | a press that succeeds leaves no entry, and a failed one goes with its toast | PORTED | test/upstream/toast_test.dart |
| 503 | an action going pending and failing logs, like a change | PORTED | test/upstream/toast_na_test.dart :: an action going pending and failing logs, like a change (new SdkToastRegionOptions id/debug) |
| 528 | a second copy of core finds the shared toast's internals | N/A | JS module duplication (two copies of core sharing internals through a global symbol); no Dart counterpart. |

### toast-height.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 5 | a height that couldn't be measured leaves its variable unset | N/A | Jaspr writes --toast-height from offsetHeight, which is always a finite whole number, so an unmeasurable height can't occur. |

### toast-swipe.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 50 | a second finger can't start another swipe of a toast while one swipes it | PORTED | ui_sdk_jaspr/test/toast_swipe_browser_test.dart |
| 65 | a swipe cut short by its region going away lets go of the toast | PORTED | ui_sdk_jaspr/test/toast_swipe_gaps_browser_test.dart. The Jaspr region now releases a running swipe (data-swiping and the swipe variables) when it is disposed |
| 92 | a mouse drag %s | PORTED | ui_sdk_jaspr/test/toast_swipe_browser_test.dart: a mouse press on selectable text is left to select (`pressedSelectableText`) |
| 110 | a quick short swipe held still before release snaps back, and one released at once dismisses | PORTED | test/upstream/toast-swipe_test.dart |
| 124 | a flick after a short rest dismisses, counting the move that starts the swipe | PORTED | test/upstream/toast-swipe_test.dart |

### drag-helpers.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 47 | ends a started gesture as canceled and keeps the key from anything else | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "Escape waits for the threshold, cancels and preserves the next independent click" (once past the threshold, Escape ends as cancelled and the event is consumed) |
| 62 | leaves Escape alone until the pointer passes the threshold | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "Escape waits for the threshold, cancels and preserves the next independent click" (Escape before the threshold returns true and is not consumed) |
| 70 | listens from the press when there is no threshold | PORTED | ui_sdk_jaspr/test/drag_pointer_gaps_browser_test.dart |
| 88 | clears now when the value already changed, like an uncontrolled store | PORTED | test/upstream/drag-helpers_test.dart |
| 95 | keeps the draft until a controlled value arrives | PORTED | test/upstream/drag-helpers_test.dart |
| 104 | clears a task later when the parent keeps the old value, and only once | PORTED | test/upstream/drag-helpers_test.dart |
| 117 | focuses the element again once a render moves it, or replaces it | PORTED | ui_sdk_jaspr/test/keep_focus_browser_test.dart (`keepFocus`) |
| 138 | moves focus off a button disabled while it has focus | PORTED | ui_sdk_jaspr/test/keep_focus_browser_test.dart (`keepFocus`) |
| 149 | moves focus off an element made inert while it has focus | PORTED | ui_sdk_jaspr/test/keep_focus_browser_test.dart (`keepFocus`) |
| 163 | takes focus from an ancestor that a click focused instead | PORTED | ui_sdk_jaspr/test/keep_focus_browser_test.dart (`keepFocus`) |
| 175 | leaves focus that went somewhere else | PORTED | ui_sdk_jaspr/test/keep_focus_browser_test.dart (`keepFocus`) |

### drag-session.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 46 | ignores a second finger while one drags, and takes the next press once it lifts | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" |
| 57 | ignores a press with another button | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (a button-2 press is refused) |
| 64 | ends a drag as canceled when its component goes away | PORTED | ui_sdk_jaspr/test/drag_session_gaps_browser_test.dart (`PointerDragSession.cancel`, what a component dispose calls) |
| 74 | ends a drag as canceled through cancel | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (session.cancel() ends the drag as cancelled, once) |
| 81 | a drag that refuses to start leaves the way clear for the next press | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (an onStart that returns false leaves the next press free) |
| 92 | a new press of the same kind ends a drag that missed its release | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (a new primary press ends the stale drag as cancelled) |
| 102 | a press that lifts before startOnMove picks is a tap, and nothing starts | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "a deferred drag can tap, yield to scrolling, or take ownership on movement" (a press that lifts before moving taps) |
| 121 | a press startOnMove lets go of, like a scroll, leaves the way clear for the next | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "a deferred drag can tap, yield to scrolling, or take ownership on movement" (pointercancel from a scroll leaves the session free) |
| 136 | a held stepper stops stepping once its number input leaves the page | PORTED | ui_sdk_jaspr/test/number_input_gaps_browser_test.dart |
| 169 | a slider that leaves the page mid-drag commits nothing | PORTED | ui_sdk_jaspr/test/slider_gaps_browser_test.dart |
| 182 | a new press on a slider ends a drag that missed its release, and takes over | PORTED | ui_sdk_jaspr/test/slider_gaps_browser_test.dart |
| 203 | a held stepper commits nothing when its number input leaves the page | PORTED | ui_sdk_jaspr/test/number_input_gaps_browser_test.dart |
| 223 | an area that leaves the page mid-drag commits nothing | PORTED | ui_sdk_jaspr/test/drag_session_gaps_browser_test.dart (SdkArea) |
| 252 | a slider made read-only mid-drag stops following the pointer, and commits where it was | COVERED | ui_sdk_jaspr/test/slider_browser_test.dart "becoming $lock settles a drag before release" (read-only: commits 60 once, later moves and the release change nothing) |
| 271 | an area disabled mid-drag stops following the pointer, and commits where it was | PORTED | ui_sdk_jaspr/test/drag_session_gaps_browser_test.dart (SdkArea) |
| 310 | a second finger on a slider mid-drag leaves the value to the first | PORTED | ui_sdk_jaspr/test/slider_gaps_browser_test.dart |
| 336 | a held stepper that leaves the page stops for good, and its release commits nothing | PORTED | ui_sdk_jaspr/test/number_input_gaps_browser_test.dart |
| 364 | a touch press while a mouse drags a slider leaves the drag to the mouse | PORTED | ui_sdk_jaspr/test/slider_gaps_browser_test.dart |
| 409 | a scrollbar thumb that leaves the page mid-drag leaves the content where the drag took it | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_browser_test.dart |
| 418 | Escape mid-drag still puts a scrollbar's content back where the drag began | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_browser_test.dart. Jaspr thumb drags now restore the drag-start offset on Escape |
| 432 | a new press on a scrollbar's thumb after a missed release leaves the content where the drag took it | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_browser_test.dart. A new primary press of the same pointer kind now ends a Jaspr scrollbar drag that missed its release and takes over |
| 443 | a scrollbar drag the browser cancels leaves the content where the drag took it | PORTED | ui_sdk_jaspr/test/scroll_area_gaps_browser_test.dart |
| 452 | a slider drag the browser cancels still commits where it got to | PORTED | ui_sdk_jaspr/test/slider_gaps_browser_test.dart |
| 466 | a new press on a slider that the old drag's commit disabled, like through a fieldset, changes nothing | PORTED | ui_sdk_jaspr/test/slider_gaps_browser_test.dart |
| 482 | a new press on a stepper that the old hold's commit disabled steps nothing | PORTED | ui_sdk_jaspr/test/number_input_gaps_browser_test.dart. Jaspr `RepeatButtonPointer` now ends and commits a press that missed its release when a new primary press of the same kind arrives |
| 510 | a swipe startOnMove picks swallows the click its release sends, like any drag | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "a deferred drag can tap, yield to scrolling, or take ownership on movement" (a click after a startOnMove drag is swallowed) |
| 534 | a drag with a threshold captures the pointer once it starts, so a press that lifts first clicks what was pressed | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "thresholded drag batches samples, flushes on release and guards its click" (a thresholded drag guards its click; a press that lifts before the threshold clicks) |

### reorder.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 228 | Space picks an item up, arrows move it, and Space drops it in one change | PORTED | test/upstream/reorder_test.dart |
| 254 | the moved item keeps focus when the list moves its element | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "keyboard and imperative group moves retain focus on their originating control"; ui_sdk_flutter/test/reorder_test.dart "a keyboard grab groups items, announces moves and keeps focus on its handle" |
| 264 | Home and End move the item to either end, and arrows stop there | PORTED | test/upstream/reorder_test.dart |
| 280 | Escape puts the item back and changes nothing | PORTED | test/upstream/reorder_test.dart |
| 298 | arrows move focus between items until one is picked up | PORTED | test/upstream/reorder_test.dart |
| 306 | other keys are swallowed while an item is up, so focus stays on it | PORTED | test/upstream/reorder_test.dart |
| 298 | focus moving to another control puts the item back, as Tab does | COVERED | ui_sdk_jaspr/test/sortable_focus_browser_test.dart "focus moving to another control puts the item back, as Tab does"; ui_sdk_flutter/test/sortable_focus_test.dart "focus moving to another control puts a keyboard move back, as Tab does" |
| 321 | an item picked up from code after the app removed the one the keyboard held stays picked up when focus moves | COVERED | ui_sdk_jaspr/test/sortable_focus_browser_test.dart "an item picked up from code after the app removed the one the keyboard held stays picked up when focus moves"; ui_sdk_flutter/test/sortable_focus_test.dart "an item picked up from code keeps the move however focus moves" |
| 316 | horizontal lists move with Left and Right, swapped right to left | PORTED | test/upstream/reorder_test.dart |
| 330 | a disabled item can't be picked up, but others move past it | PORTED | test/upstream/reorder_test.dart |
| 391 | an item enabled after it binds can be picked up | PORTED | test/upstream/reorder_test.dart |
| 347 | a canceled change puts the item back | PORTED | test/upstream/reorder_test.dart |
| 365 | a controlled list shows the dropped order until its new value arrives, without the old one between | PORTED | test/upstream/reorder_test.dart |
| 391 | a controlled list whose parent keeps the old value shows it again | COVERED | ui_sdk_core/test/reorder_test.dart "controlled drops retain the draft until acknowledgment, veto or next task" (next task restores the owner's order) |
| 407 | a controlled list whose new value also drops an item lets go of the dropped one | PORTED | test/upstream/reorder_test.dart |
| 429 | move() commits at once, for a menu item like Move to top | COVERED | ui_sdk_core/test/reorder_test.dart "a grabbed group skips disabled members, moves together and commits once" (move() true with reason imperative, repeated move false) |
| 445 | a drag past the threshold picks the item up, reorders by the items' middles, and drops in one change | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows and clears its preview or translation (preview=$preview)" |
| 471 | the dragged element gets --drag-x and --drag-y that keep it under the pointer, cleared on drop | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows and clears its preview or translation" checks --drag-y is set during the drag and cleared on drop; the exact 10px/5px residual offsets are not asserted |
| 487 | a press that doesn't move is a click, and changes nothing | PORTED | ui_sdk_jaspr/test/reorder_gaps_browser_test.dart |
| 501 | a press something else already handled, like a toggle inside the item, doesn't start a drag | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (a defaultPrevented pointerdown is refused) |
| 525 | Escape during a drag puts the item back | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows and clears its preview or translation" (Escape during a second drag clears the draft without a change) |
| 550 | pointercancel, like the browser taking over for a scroll, puts the item back | PORTED | ui_sdk_jaspr/test/reorder_gaps_browser_test.dart |
| 566 | destroying the list mid-drag stops following the pointer | PORTED | ui_sdk_jaspr/test/reorder_gaps_browser_test.dart (after the unmount, a document move, Escape and release are no longer handled) |
| 589 | dropIndex counts the middles the pointer has passed, backwards right to left | PORTED | test/upstream/reorder_test.dart |
| 595 | movedTo returns the same array when the item is already there | PORTED | test/upstream/reorder_test.dart |
| 601 | movedTo moves several keys as one block in list order | PORTED | test/upstream/reorder_test.dart |
| 608 | gridDropIndex goes after rows above the pointer and the passed middles on its row | PORTED | test/upstream/reorder_test.dart |
| 623 | columnsOf counts the items on the first row | PORTED | test/upstream/reorder_test.dart |
| 665 | picking up a grouped item gathers the group where it is and moves it as one block | COVERED | ui_sdk_core/test/reorder_test.dart "a grabbed group skips disabled members, moves together and commits once" |
| 686 | Escape puts the whole group back where each item was | PORTED | test/upstream/reorder_test.dart |
| 701 | announcements count the items that move together | COVERED | ui_sdk_core/test/reorder_test.dart "a grabbed group skips disabled members, moves together and commits once" ("Picked up 2 items, position 5 of 6."); ui_sdk_flutter/test/reorder_test.dart "a keyboard grab groups items, announces moves..." |
| 717 | Left and Right move by one, Up and Down by a row, and a row past either end stays put | COVERED | ui_sdk_core/test/reorder_test.dart "grid and RTL keyboard moves preserve the draft at row limits and Tab cancels" |
| 737 | a drag finds its place by rows, then by the middles on the pointer's row | COVERED | ui_sdk_core/test/reorder_test.dart "pointer geometry counts crossed middles and rows in their physical order"; ported "gridDropIndex goes after rows above the pointer..." |
| 758 | a copy follows the pointer above the page with the group's count, and goes on drop | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "outline supports nesting a branch below a collapsed row" (data-drag-count) and "a pointer drag reorders real rows... (preview=true)"; ui_sdk_jaspr/test/drag_preview_browser_test.dart "a top-layer drag copy preserves the grab offset..." |
| 781 | reports nothing before the threshold, then starts once and moves once per frame | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "thresholded drag batches samples, flushes on release and guards its click" |
| 808 | a press canceled before the threshold ends once, as canceled | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "refusal and manual cleanup discard samples while a missed mouse release flushes them" (pointercancel ends once as canceled; a following pointerup is not sent) |
| 820 | a drag canceled with Escape swallows the click its release sends | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "Escape waits for the threshold, cancels and preserves the next independent click" |
| 856 | another pointer's release doesn't disarm the click guard of a drag canceled with Escape | PORTED | ui_sdk_jaspr/test/drag_pointer_gaps_browser_test.dart (`bindDrag`) |
| 888 | a release that sends no click after Escape, like a finger lifting, leaves the next click alone | PORTED | ui_sdk_jaspr/test/drag_pointer_gaps_browser_test.dart (`bindDrag`) |
| 918 | Escape ends the drag for good | PORTED | ui_sdk_jaspr/test/drag_pointer_gaps_browser_test.dart (`bindDrag`) |
| 943 | Escape's click guard prevents the dragged pointer's click and lets another pointer's click through | PORTED | ui_sdk_jaspr/test/drag_pointer_gaps_browser_test.dart (`bindDrag`) |
| 984 | onStart returning false stops following the pointer | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "refusal and manual cleanup discard samples while a missed mouse release flushes them" (onStart false: no moves, no end) |
| 1000 | a new pen press ends the drag that missed its release, without committing it, and picks up the pressed item | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" covers the session; the reorder list's pick-up of the newly pressed item is not asserted in a browser test |
| 1040 | an item the owner removes mid-drag stays removed when the drag drops | PORTED | test/upstream/reorder_test.dart |
| 1059 | an item the owner removes mid-drag stays removed when the value renders before it lands | N/A | React renders a controlled value through `preview()` before handing it over; Dart has a single `syncOrder`, ported as "an item the owner removes mid-drag stays removed when the drag drops". |
| 1078 | an order the owner changes mid-move stays when the item drops where it was | PORTED | test/upstream/reorder_test.dart |
| 1088 | an order the owner changes mid-move keeps the moved item where the user put it | PORTED | test/upstream/reorder_test.dart |
| 1098 | a group the owner reverses mid-move stays where the user put it | COVERED | ui_sdk_core/test/reorder_test.dart "owner changes rebase a held block in the new source order" |

### auto-scroll.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 40 | a drag held past the list's edge keeps scrolling it at full speed | PORTED | test/upstream/auto_scroll_test.dart |
| 53 | a drag past the edge onto another target, or off to the side, leaves the list alone | COVERED | ui_sdk_jaspr/test/auto_scroll_browser_test.dart "a held drag uses sticky insets and ignores preview, siblings and side space"; ui_sdk_flutter/test/auto_scroll_test.dart "a held drag uses sticky insets, continues into blank space and stops over another target" |
| 73 | a drag that never was over the list leaves it alone | COVERED | ui_sdk_jaspr/test/auto_scroll_browser_test.dart "a held drag uses sticky insets and ignores preview, siblings and side space" (a pointer past the edge after leaving the list doesn't scroll it); ui_sdk_flutter/test/auto_scroll_test.dart "a held drag uses sticky insets, continues into blank space and stops over another target" |
| 82 | onScroll hears how far each scroller has gone since the drag began | PORTED | test/upstream/auto_scroll_test.dart |
| 95 | an inset moves the edge past a sticky header | PORTED | test/upstream/auto_scroll_test.dart |

### resize-keys.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 51 | Home and End take an edge handle's box to its smallest and largest | PORTED | test/upstream/resize_keys_test.dart |
| 59 | Home and End keep the opposite edge in place for a north or west handle | PORTED | test/upstream/resize_keys_test.dart |
| 67 | Page Up and Page Down move an edge handle by a large step | PORTED | test/upstream/resize_keys_test.dart |
| 80 | End leaves the key alone with no largest size to reach | PORTED | test/upstream/resize_keys_test.dart |
| 86 | a corner or the whole box takes none of these keys | PORTED | test/upstream/resize_keys_test.dart |

### sortable-move-focus.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 44 | move() from a button inside a row keeps focus there (disabled after: %s) | COVERED | ui_sdk_jaspr/test/sortable_focus_browser_test.dart "move() from a button inside a row keeps focus there (disabled after: $disables)" (both expansions) |

### hold.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 45 | holds once a press lasts past its delay | PORTED | test/upstream/hold_test.dart |
| 60 | a short press isn't held, and its click goes through | PORTED | test/upstream/hold_test.dart |
| 73 | a held press doesn't click what it's released on | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "pointer holds keep clicks for short taps and suppress them after a hold or cancellation" |
| 82 | repeats while held, and stops repeating when onHold returns false | PORTED | test/upstream/hold_test.dart |
| 93 | a pointer that moves past the tolerance before it's held cancels the press | PORTED | test/upstream/hold_test.dart |
| 104 | a held press keeps going as its pointer moves | PORTED | test/upstream/hold_test.dart |
| 112 | a finger that starts to scroll cancels the press | COVERED | ui_sdk_flutter/test/hold_test.dart "a surrounding scroll cancels the pending hold" (Jaspr's adapter cancels on pointercancel; no browser test of a touch scroll) |
| 123 | Escape cancels the press without reaching anything around it | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (Escape returns false, so it doesn't reach anything around it) |
| 136 | a press canceled with Escape doesn't click when it's released, held or not | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "pointer holds keep clicks for short taps and suppress them after a hold or cancellation"; ui_sdk_flutter/test/hold_test.dart "keyboard activation waits for release and Escape consumes the remaining press" |
| 155 | a press that moved past the tolerance doesn't click when it's released | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "pointer holds keep clicks for short taps and suppress them after a hold or cancellation" (pen moved past the tolerance: cancelled, click suppressed) |
| 170 | a pointer press is canceled when the element loses focus | PORTED | ui_sdk_jaspr/test/hold_gaps_browser_test.dart |
| 182 | a key press is canceled when the window loses focus | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (blur during a key hold ends it as cancelled) |
| 194 | a Space press canceled with Escape keeps its keyup from clicking | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (Escape, then Space repeat and keyup return false) |
| 205 | an Enter press canceled with Escape keeps the key's repeats from clicking | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" |
| 220 | an onHold that unbinds or moves focus mid-repeat stops the repeats | COVERED | core test/hold_test.dart "a hold can unbind or replace itself inside a callback" |
| 239 | a keydown another handler prevented doesn't start a press | PORTED | ui_sdk_jaspr/test/hold_gaps_browser_test.dart |
| 250 | ignores a press onPress turns down | PORTED | test/upstream/hold_test.dart |
| 258 | ignores another mouse button and a second finger | PORTED | test/upstream/hold_test.dart |
| 268 | a mouse released outside the window ends the press | PORTED | ui_sdk_jaspr/test/hold_gaps_browser_test.dart |
| 279 | Space held holds, and its release doesn't click | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (a held key ends held, and its keyup returns false) |
| 294 | a short press of Enter clicks once, however often the key repeats | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (repeats return true; one press) |
| 303 | leaves keys alone when keys is empty | PORTED | ui_sdk_jaspr/test/hold_gaps_browser_test.dart |
| 312 | a disabled element can't be pressed, and stops repeating once disabled | PORTED | test/upstream/hold_test.dart |
| 325 | marks the press and the hold for CSS, with the delay as a variable | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "pointer holds keep clicks for short taps and suppress them after a hold or cancellation" (data-holding, data-held and --hold-delay set and removed) |
| 338 | keeps a long press from opening the browser's context menu | PORTED | ui_sdk_jaspr/test/hold_gaps_browser_test.dart |
| 349 | cleanup stops a press under way without calling onEnd | PORTED | test/upstream/hold_test.dart |

### gesture/curves.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 7 | without an undimmed snap point, the dim ramps in up to the smallest | PORTED | test/upstream/gesture_curves_test.dart |
| 13 | above an undimmed snap point, the dim ramps to the next one | PORTED | test/upstream/gesture_curves_test.dart |
| 19 | expand runs from the second-largest snap point to the largest | PORTED | test/upstream/gesture_curves_test.dart |

### gesture/golden.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 31 | there are 24 recorded gestures | PORTED | test/upstream/gesture_golden_test.dart (fixtures in test/upstream/gesture_goldens/) |
| 35 | the iOS preset rests where UIKit rested for at least 22 of 24 gestures | PORTED | test/upstream/gesture_golden_test.dart (22 of 24, the same two misses as upstream: custom-detents-07, detents-13) |
| 46 | the median path error is under 15px | PORTED | test/upstream/gesture_golden_test.dart (median RMS 10.87px; upstream 10.76px) |

### gesture/machine.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 76 | a tap doesn't move the sheet | PORTED | test/upstream/gesture_machine_test.dart |
| 82 | past the slop the sheet follows the finger less the slop, whatever the input rate | COVERED | ui_sdk_core/test/drawer_test.dart "handle follows its axis beyond the device slop and leaves cross-axis motion alone" (extent follows the finger less the slop) |
| 92 | a horizontal move leaves the gesture to the page | COVERED | ui_sdk_core/test/drawer_test.dart "handle follows its axis beyond the device slop and leaves cross-axis motion alone" (cross-axis move returns false) |
| 101 | a slow release settles on the nearest snap point | PORTED | test/upstream/gesture_machine_test.dart |
| 118 | a flick up from medium snaps to large with some bounce | PORTED | test/upstream/gesture_machine_test.dart |
| 136 | a flick down from the smallest snap point dismisses | PORTED | test/upstream/gesture_machine_test.dart |
| 149 | past the largest snap point the sheet rubber-bands | PORTED | test/upstream/gesture_machine_test.dart |
| 158 | a sheet that can't be dismissed resists, settles back and reports the attempt | PORTED | test/upstream/gesture_machine_test.dart |
| 174 | a touch during a settle catches the sheet where the spring is | PORTED | test/upstream/gesture_machine_test.dart |
| 188 | a tap on an opening sheet lets it open, wherever the spring is | PORTED | test/upstream/gesture_machine_test.dart (Dart opens and moves between snap points with the renderer's transition, so the caught spring is a release's settle; `DrawerController.resumeDrag`); ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "a $device tap that catches a settling drawer lets it go on to where it was heading, and a drag past the slop can still dismiss it"; ui_sdk_flutter/test/drawer_test.dart "a tap that catches a settling drawer lets it go on to where it was heading" |
| 206 | a drag that catches an opening sheet past the slop can still dismiss it | PORTED | test/upstream/gesture_machine_test.dart; ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart (same test as above) |
| 218 | a catch that goes on into scrolling the content flings the content on release | COVERED | The renderers drop a catch's resume once the content takes the drag (ui_sdk_jaspr sheet_body_drag.dart, ui_sdk_flutter drawer_body.dart), so the release flings the content as in ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "logical start drawer transfers travel into an RTL list and coasts after release" and ui_sdk_flutter/test/drawer_test.dart "a list keeps the drag and its release momentum with scroll expansion disabled" |
| 240 | pulling down on scrolled content scrolls it first, then moves the sheet in the same gesture | COVERED | ui_sdk_flutter/test/drawer_test.dart "one drawer gesture expands, scrolls the inner list and returns across its edge"; ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "pointer drawer hands a body touch between its sheet and list (expand=$expand)" |
| 259 | pushing up at the largest snap point scrolls the content instead | COVERED | ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "pointer drawer hands a body touch between its sheet and list (expand=$expand)" |
| 278 | a release while scrolling the content rests on the largest snap point and lets the content coast | COVERED | ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "logical start drawer transfers travel into an RTL list and coasts after release"; ui_sdk_flutter/test/drawer_test.dart "a list keeps the drag and its release momentum with scroll expansion disabled" |
| 295 | a programmatic snap settles with the imperative reason | PORTED | test/upstream/gesture_machine_test.dart |
| 305 | the scroll-snap driver's rest reports the snap point it landed on | COVERED | ui_sdk_jaspr/test/dialog_browser_test.dart "native drawer settles from the browser offset and reports a refused bounce once (dismissible=$dismissible)" |
| 314 | a snap carries the reason that asked for it | PORTED | test/upstream/gesture_machine_test.dart |
| 325 | a refused dismissal dips toward closing and springs back to where it rested | COVERED | ui_sdk_core/test/drawer_test.dart "a vetoed swipe returns to the resting extent, next session reopens at initial"; ui_sdk_core/test/upstream/sheet-refused-swipe_test.dart |
| 338 | a closed sheet ignores a nudge | PORTED | test/upstream/gesture_machine_test.dart |
| 344 | with the iOS preset, the band past the largest snap point stops near 23px | PORTED | test/upstream/gesture_machine_test.dart |

### gesture/projection.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 8 | 1000pt/s projects 499pt at 0.998 and 99pt at 0.99 | PORTED | test/upstream/gesture_projection_test.dart |
| 20 | a slow release goes to the nearest candidate | PORTED | test/upstream/gesture_projection_test.dart |
| 25 | a fling lands on the candidate nearest its projection, passing others | PORTED | test/upstream/gesture_projection_test.dart |
| 29 | a fling moves at least one candidate in its direction | PORTED | test/upstream/gesture_projection_test.dart |
| 35 | without skipping, a fling moves at most one candidate | PORTED | test/upstream/gesture_projection_test.dart |
| 46 | a fling down from the smallest candidate projects to dismissal | PORTED | test/upstream/gesture_projection_test.dart |

### gesture/rubber-band.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 9 | matches UIScrollView's curve with c = 0.55 and d = 800 | PORTED | test/upstream/gesture_rubber-band_test.dart |
| 15 | never reaches the dimension | PORTED | test/upstream/gesture_rubber-band_test.dart |
| 19 | the inverse returns the travel that shows a given overshoot | PORTED | test/upstream/gesture_rubber-band_test.dart |
| 28 | the slope is the curve's derivative | PORTED | test/upstream/gesture_rubber-band_test.dart |

### gesture/spring.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 9 | with damping %f it starts at its displacement and velocity | PORTED | test/upstream/gesture_spring_test.dart "with damping $damping it starts at its displacement and velocity" (0.6, 1.0, 1.4) |
| 18 | with damping %f its velocity is the derivative of its position | PORTED | test/upstream/gesture_spring_test.dart "with damping $damping its velocity is the derivative of its position" (0.6, 1.0, 1.4) |
| 30 | a 500px critically damped move with response 0.5 settles in about 0.735s | PORTED | test/upstream/gesture_spring_test.dart |
| 35 | an underdamped spring overshoots and a critically damped one doesn't | PORTED | test/upstream/gesture_spring_test.dart |
| 42 | the linear() easing runs from 0 to 1 | PORTED | test/upstream/gesture_spring_test.dart |
| 49 | a spring that starts at its target has no progress to ease, so the easing is plain linear | PORTED | test/upstream/gesture_spring_test.dart: `SpringMotion.cssEasing` is plain `linear` when from equals to |

### gesture/velocity.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 31 | a flick sampled at %iHz reads within 10%% of its true release velocity | PORTED | test/upstream/gesture_velocity_test.dart "a flick sampled at ${rate}Hz reads within 10% of its true release velocity" (60, 120, 240) |
| 39 | the three rates agree with each other within 10% | PORTED | test/upstream/gesture_velocity_test.dart |
| 46 | a slow drag that ends in a 2px/ms flick reads at least 1.8px/ms | PORTED | test/upstream/gesture_velocity_test.dart |
| 53 | a 50ms rest before lifting reads 0 | PORTED | test/upstream/gesture_velocity_test.dart |
| 61 | samples with a repeated timestamp are dropped | PORTED | test/upstream/gesture_velocity_test.dart |
| 70 | the estimate is clamped to 8px/ms | PORTED | test/upstream/gesture_velocity_test.dart |
| 78 | two samples fall back to their slope | PORTED | test/upstream/gesture_velocity_test.dart |
| 82 | three samples that decelerate hard keep the direction of travel | PORTED | test/upstream/gesture_velocity_test.dart |
| 86 | a steady 1px/ms drag with ±0.5px of noise reads within 10% | PORTED | test/upstream/gesture_velocity_test.dart |
| 93 | samples older than the horizon are ignored | PORTED | test/upstream/gesture_velocity_test.dart |

### orientation.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 20 | anything but the two values is the default | N/A | Dart orientation is an enum (Axis or Orientation), so no other value can be passed. |
| 27 | a typo renders the default orientation in every component | N/A | As 20: a typo is a compile error in Dart, so no component can render it. |

### grid-cell-moved.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 45 | a cell moved to another row is reached there by the arrow keys | PORTED | test/upstream/grid-cell-moved_test.dart |
| 84 | when two elements claim one cell, the newest bind wins | PORTED | test/upstream/grid-cell-moved_test.dart |

### grid-focus-ctrl-ends.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 26 | Control+End reaches the last cell when the last row isn't full | PORTED | test/upstream/grid-focus-ctrl-ends_test.dart |
| 30 | Control+Home reaches the first cell when the first row starts late | PORTED | test/upstream/grid-focus-ctrl-ends_test.dart |
| 34 | Control+Home and Control+End still reach the corners of a full grid | PORTED | test/upstream/grid-focus-ctrl-ends_test.dart |

### svg-button-keys.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 10 | Enter and Space press a button rendered as an SVG element | PORTED | packages/ui_sdk_jaspr/test/svg_button_gaps_browser_test.dart :: same name. `SdkButton(svg: true, tag: 'g')` renders the SVG element itself (role=button, tabindex) with no HTML wrapper or live region; key presses dispatch a click since SVG elements have no `click()`. |

### press-keeps-focus.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 31 | a press on the element keeps focus where it is | PORTED | ui_sdk_jaspr/test/press_keeps_focus_browser_test.dart (`holdFocus`, `pressKeepsFocus` in ui_sdk_jaspr) |
| 36 | a press on a field inside the element focuses the field | PORTED | ui_sdk_jaspr/test/press_keeps_focus_browser_test.dart (`holdFocus`, `pressKeepsFocus` in ui_sdk_jaspr) |
| 44 | a press on a field a portal renders from inside the element focuses the field | PORTED | ui_sdk_jaspr/test/press_keeps_focus_browser_test.dart (`holdFocus`, `pressKeepsFocus` in ui_sdk_jaspr) |
| 55 | a press on a part's non-editable item inside an editor keeps the caret in the editor | PORTED | ui_sdk_jaspr/test/press_keeps_focus_browser_test.dart (`holdFocus`, `pressKeepsFocus` in ui_sdk_jaspr) |
| 68 | a press on a token's remove button keeps the caret in the editor around it | PORTED | ui_sdk_jaspr/test/press_keeps_focus_browser_test.dart (`holdFocus`, `pressKeepsFocus` in ui_sdk_jaspr); the Jaspr token remove button uses `pressKeepsFocus()` on pointerdown and mousedown |

### pointer-kind.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 49 | starts unknown, or at the server's guess, then reads the device | PORTED | test/upstream/pointer_kind_test.dart: `PointerKind` and `pointerKindOf` over a `MediaQueryView`; the Jaspr view is `webMediaView()` (ui_sdk_jaspr/test/pointer_kind_browser_test.dart) |
| 68 | hears a trackpad attached to a tablet, sharing one set of listeners between kinds | PORTED | test/upstream/pointer_kind_test.dart: `PointerKind` and `pointerKindOf` over a `MediaQueryView`; the Jaspr view is `webMediaView()` (ui_sdk_jaspr/test/pointer_kind_browser_test.dart) |
| 90 | reads unknown where the browser doesn't know the features | PORTED | test/upstream/pointer_kind_test.dart: `PointerKind` and `pointerKindOf` over a `MediaQueryView`; the Jaspr view is `webMediaView()` (ui_sdk_jaspr/test/pointer_kind_browser_test.dart) |
| 100 | guesses from Sec-CH-UA-Mobile only when it's sent | PORTED | test/upstream/pointer_kind_test.dart: `PointerKind` and `pointerKindOf` over a `MediaQueryView`; the Jaspr view is `webMediaView()` (ui_sdk_jaspr/test/pointer_kind_browser_test.dart) |

### tap-target.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 30 | a slider's control listens for clicks | PORTED | ui_sdk_jaspr/test/tap_target_gaps_browser_test.dart. The SdkSlider control now listens for clicks |
| 41 | a color picker's area and channel slider listen for clicks | PORTED | ui_sdk_jaspr/test/tap_target_gaps_browser_test.dart. The SdkColorPicker area and SdkArea now listen for clicks; the picker's channel sliders are native range inputs, which WebKit already treats as clickable |

### repeat.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 51 | a mouse press steps at once, then repeats after the delay at the interval | PORTED | test/upstream/repeat_test.dart |
| 69 | waits 400 milliseconds, then steps every 60 by default | PORTED | test/upstream/repeat_test.dart |
| 78 | releasing stops the repeats and reports how many steps ran | PORTED | test/upstream/repeat_test.dart |
| 90 | a pointer cancel or focus leaving stops the repeats | PORTED | test/upstream/repeat_test.dart |
| 101 | repeats wait while the pointer is off the element, and go on when it's back | PORTED | test/upstream/repeat_test.dart |
| 114 | the click after a pointer press doesn't step again | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "mouse steps immediately, pauses outside, and reports a single release count" (the click after pointerup doesn't step) |
| 122 | a click with no press behind it steps once and ends | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "mouse steps immediately, pauses outside, and reports a single release count" (el.click() with no press steps once and ends with input click) |
| 135 | a click another listener prevented doesn't step | PORTED | ui_sdk_jaspr/test/repeat_gaps_browser_test.dart |
| 144 | a tap steps once on release, and a finger that scrolls never steps | PORTED | test/upstream/repeat_test.dart |
| 158 | a held finger steps once held, then repeats, and its release doesn't step again | PORTED | test/upstream/repeat_test.dart |
| 166 | a tap released off the element doesn't step | PORTED | test/upstream/repeat_test.dart |
| 178 | a key press steps once on keydown, however often the key repeats | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (Enter steps once; repeats and keyup don't step) |
| 190 | a held key repeats like a pointer, and stops on keyup | PORTED | ui_sdk_jaspr/test/repeat_gaps_browser_test.dart |
| 200 | with keys empty, the browser's click steps once per key press | PORTED | ui_sdk_jaspr/test/repeat_gaps_browser_test.dart |
| 210 | stops repeating when onStep returns false | PORTED | test/upstream/repeat_test.dart |
| 221 | a press onPress turns down doesn't step, and neither does its click | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (a refused keyboard press doesn't step, and its clicks don't either) |
| 230 | a first step that moves focus ends the press, for a pointer and a key | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (a first step that blurs ends the press with a blur event) |
| 260 | a first step that unbinds leaves no press behind, for a pointer and a key | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (stop() removes the listeners: a later click doesn't step) |
| 276 | the click that follows a key press onPress turns down doesn't step, from Enter or Space | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (clicks after a refused Enter press don't step); Space refusal is not separately checked |
| 293 | a disabled element doesn't step from a press, a tap or a click | PORTED | test/upstream/repeat_test.dart |
| 303 | cleanup stops a press under way and removes its listeners | PORTED | test/upstream/repeat_test.dart |

### viewport-pan.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 72 | fit centers a box in the room a padding per side leaves | COVERED | ui_sdk_core/test/canvas_viewport_test.dart "fit and reveal honor uniform and asymmetric screen-space padding" (`ViewportPadding(bottom: 100)`, maxZoom 4 gives x 0, y 0, zoom 2) |
| 81 | fit with one padding number keeps that much clear on every side | COVERED | ui_sdk_core/test/canvas_viewport_test.dart "fit and reveal honor uniform and asymmetric screen-space padding" (`ViewportPadding.all(50)` gives x 50, y 50, zoom 1) |
| 90 | reveal keeps a box clear of a padded side | COVERED | ui_sdk_core/test/canvas_viewport_test.dart "fit and reveal honor uniform and asymmetric screen-space padding" (reveal with `ViewportPadding(bottom: 60)` gives y -50) |
| 99 | a press on an item pans while Space is held, and the item doesn't hear it | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart "Space and middle-button panning preserve control activation and consume drag clicks" (Space sets data-panning, the item hears no pointerdown, the pan moves x by 30, keyup clears data-panning) |
| 114 | the middle button pans from an item | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart "Space and middle-button panning preserve control activation and consume drag clicks" (button 1 from the item pans x to 40) |
| 123 | Space on a button inside the canvas stays the button's | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart "Space and middle-button panning preserve control activation and consume drag clicks" (Space keydown on the inner button isn't prevented and sets no data-panning) |
| 131 | Space in a field inside a shadow root stays the field's | PORTED | ui_sdk_jaspr/test/viewport_pan_gaps_browser_test.dart :: Space in a field inside a shadow root stays the field's |
| 146 | a middle button pan doesn't press what it ends on | COVERED | ui_sdk_jaspr/test/canvas_viewport_browser_test.dart "Space and middle-button panning preserve control activation and consume drag clicks" (the auxclick after a middle-button pan is cancelled) |
| 157 | the surface has data-panning while a drag pans it | PORTED | ui_sdk_jaspr/test/viewport_pan_gaps_browser_test.dart :: the surface has data-panning while a drag pans it |
| 167 | Space on a role button inside the canvas stays the button's | PORTED | ui_sdk_jaspr/test/viewport_pan_gaps_browser_test.dart :: Space on a role button inside the canvas stays the button's |
| 176 | a padding side left undefined counts as none | COVERED | ui_sdk_core/test/canvas_viewport_test.dart "fit and reveal honor uniform and asymmetric screen-space padding" (`ViewportPadding` sides are non-nullable and default to 0, so a side left out of `ViewportPadding(bottom: 100)` counts as none) |
| 185 | a press that pans doesn't click the surface, and one that stays put does | PORTED | ui_sdk_jaspr/test/viewport_pan_gaps_browser_test.dart :: a press that pans doesn't click the surface, and one that stays put does |

### move-snap.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 74 | a drag moves by the offset snap returns, and its draft carries the guides | PORTED | ui_sdk_core/test/upstream/move_snap_test.dart :: a drag moves by the offset snap returns, and its draft carries the guides |
| 93 | snap gets the pointer move, so a held key can turn it off | PORTED | ui_sdk_core/test/upstream/move_snap_test.dart :: snap gets the pointer move, so a held key can turn it off |
| 106 | onDraftChange hears a drag start, every step, then null before the drop commits | PORTED | ui_sdk_core/test/upstream/move_snap_test.dart :: onDraftChange hears a drag start, every step, then null before the drop commits |
| 123 | onDraftChange hears null when Escape puts the items back | PORTED | ui_sdk_core/test/upstream/move_snap_test.dart :: onDraftChange hears null when Escape puts the items back |

### resize-draw.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 89 | a drag on empty space draws a new box from the press to the pointer | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: a drag on empty space draws a new box from the press to the pointer |
| 102 | a box drawn up and to the left grows from the press that way | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: a box drawn up and to the left grows from the press that way |
| 115 | Shift keeps a drawn box square, and bounds keep it inside | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: Shift keeps a drawn box square, and bounds keep it inside |
| 130 | Shift follows the longer side of a drawn box | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: Shift follows the longer side of a drawn box |
| 152 | a disabled key draws nothing | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: a disabled key draws nothing |
| 160 | a press that doesn't move draws nothing | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: a press that doesn't move draws nothing |
| 167 | a resize uses the box snap returns | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: a resize uses the box snap returns |
| 183 | onDraftChange hears a resize start, each step, then null before the drop commits | PORTED | ui_sdk_core/test/upstream/resize_draw_test.dart :: onDraftChange hears a resize start, each step, then null before the drop commits |

### virtualizer-measure-cost.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 34 | measuring a row doesn't read every row's key again | PORTED | ui_sdk_core/test/upstream/virtualizer_measure_cost_test.dart :: measuring a row doesn't read every row's key again (Dart's `Virtualizer` takes its keys as a list, with no per-index key callback; the per-row cost counted is the estimate callback, which measuring each shown row of 100,000 never runs again) |
| 44 | rows after a measured one move by its new size | PORTED | ui_sdk_core/test/upstream/virtualizer_measure_cost_test.dart :: rows after a measured one move by its new size |
