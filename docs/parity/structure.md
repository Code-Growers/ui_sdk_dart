# Parity audit: structure, media and gestures

Upstream: `packages/core/test` at the pinned revision. Dart ports are in `packages/ui_sdk_core/test/upstream/<upstream-name>_test.dart`; gesture/<name> ports are in `gesture_<name>_test.dart`. Paths are relative to `packages/`.

## Counts

Total: 592 cases in 46 files. PORTED 381, COVERED 83, N/A 38, GAP 21, GAP-RENDERER 69.

| File | PORTED | COVERED | N/A | GAP | GAP-RENDERER |
|---|---|---|---|---|---|
| accordion | 24 | 0 | 2 | 0 | 1 |
| collapsible | 11 | 0 | 0 | 0 | 0 |
| details | 0 | 3 | 6 | 0 | 4 |
| carousel | 19 | 6 | 2 | 1 | 3 |
| carousel-snap | 0 | 0 | 0 | 0 | 1 |
| tree | 21 | 9 | 2 | 1 | 1 |
| tree-checked | 9 | 0 | 0 | 0 | 0 |
| tree-collection | 8 | 0 | 2 | 0 | 0 |
| tree-reorder | 13 | 1 | 1 | 0 | 1 |
| waterfall | 11 | 0 | 1 | 0 | 0 |
| timeline | 4 | 3 | 1 | 0 | 3 |
| resizable | 39 | 0 | 1 | 0 | 1 |
| resizable-props | 12 | 0 | 3 | 0 | 1 |
| resizable-selects | 0 | 1 | 2 | 0 | 0 |
| scroll-area | 21 | 0 | 0 | 0 | 6 |
| image-cropper | 18 | 0 | 0 | 1 | 0 |
| image-cropper-zoom-repeat | 1 | 0 | 0 | 0 | 0 |
| avatar | 0 | 3 | 0 | 0 | 0 |
| button | 8 | 0 | 6 | 0 | 0 |
| busy-click | 0 | 0 | 0 | 0 | 2 |
| meter | 8 | 0 | 0 | 0 | 1 |
| gauge | 10 | 0 | 0 | 0 | 1 |
| gauge-value-hidden | 1 | 0 | 0 | 0 | 0 |
| pagination | 31 | 0 | 1 | 0 | 0 |
| toast | 24 | 2 | 3 | 4 | 0 |
| toast-height | 0 | 0 | 1 | 0 | 0 |
| toast-swipe | 2 | 0 | 0 | 2 | 1 |
| drag-helpers | 3 | 2 | 0 | 3 | 3 |
| drag-session | 0 | 9 | 0 | 0 | 18 |
| reorder | 19 | 18 | 1 | 0 | 7 |
| hold | 9 | 12 | 0 | 0 | 5 |
| gesture/curves | 3 | 0 | 0 | 0 | 0 |
| gesture/golden | 0 | 0 | 0 | 3 | 0 |
| gesture/machine | 11 | 7 | 0 | 0 | 0 |
| gesture/projection | 6 | 0 | 0 | 0 | 0 |
| gesture/rubber-band | 4 | 0 | 0 | 0 | 0 |
| gesture/spring | 5 | 0 | 0 | 1 | 0 |
| gesture/velocity | 10 | 0 | 0 | 0 | 0 |
| orientation | 0 | 0 | 2 | 0 | 0 |
| grid-cell-moved | 2 | 0 | 0 | 0 | 0 |
| grid-focus-ctrl-ends | 3 | 0 | 0 | 0 | 0 |
| svg-button-keys | 0 | 0 | 1 | 0 | 0 |
| press-keeps-focus | 0 | 0 | 0 | 1 | 4 |
| pointer-kind | 0 | 0 | 0 | 4 | 0 |
| tap-target | 0 | 0 | 0 | 0 | 2 |
| repeat | 11 | 7 | 0 | 0 | 3 |
| **total** | **381** | **83** | **38** | **21** | **69** |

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
| lib/src/grid_focus.dart (new) | `GridFocus<E>` gives roving grid focus by row and column: arrows, Home/End, Ctrl+Home/End over partly disabled rows, PageUp/PageDown, bind() with the newest binding winning, and pending focus for unrendered cells. **Not exported**: ui_sdk_core.dart is not owned, so tests import `package:ui_sdk_core/src/grid_focus.dart`. | grid-focus-ctrl-ends, grid-cell-moved. |

Not ours: lib/src/virtualizer.dart has a `reveal()` center-alignment hunk. A fork of this audit had written the same change and I reverted it, but it is present again, presumably from the virtualizer-find group (test/upstream/virtualizer-find_test.dart). It is left as is.

Verification: `dart test` (ui_sdk_core): all 1987 pass, ~21 skipped. `dart analyze` (ui_sdk_core and ui_sdk_jaspr): no issues. `flutter test` (ui_sdk_flutter): all 500 pass.

## GAP list

### GAP (behavior missing or different in Dart)

- **carousel:418** "before measuring, there's always a next page, no previous one on the first, and no progress": Design difference: Dart's `CarouselController` knows its slide count, so before measuring it reports a page count, and a looping carousel can go Previous from the first page; upstream has no pages and refuses Previous until measured. Changing this in carousel.dart would break the Flutter fixed-page loop, which never measures. "No progress before measuring" holds (`progress` is 0 without `readProgress`).
- **tree:325** "with `activation: "automatic"`, the child of a loading branch keeps the key press that stepped into it": Dart tree selection changes (`ValueChange<List<String>, TreeReason>`) carry no triggering event, so the delayed step-in selection cannot report the ArrowRight that caused it. Adding an input to tree changes would change the public `TreeChange` callback type used by both renderers.
- **image-cropper:270** "a new ratio fits the crop about its middle": Changing aspectRatio rebuilds the Dart controller with the old crop as its initial crop. That keeps the crop's corner, not its middle, and reports no change (no aspect-ratio-change reason exists).
- **toast:205** "the first toast asks the overlay host for a region, unless the app placed one": Partially ported as "the first toast asks the overlay host for a region" (test/upstream/toast_test.dart). The second half has no counterpart: `Overlays.toaster` (overlays.dart, not owned) mounts the host's toaster entry on first access, and nothing lets an app-placed region for the shared toaster suppress it.
- **toast:349** "a press becomes a swipe past a few pixels, on an axis with a direction": No axis lock: Jaspr (ui_sdk_jaspr/lib/src/toast.dart pointermove) and Flutter follow the pointer on both axes from the first move. Neither has the few-pixel threshold nor picks an axis from the allowed directions. Core has no `swipeAxis` counterpart.
- **toast:356** "movement toward a direction is free, and against it resists": No resistance against a disallowed direction: the Jaspr toast writes the raw pointer delta to --toast-swipe-x/y. Core has no `swipeOffset` counterpart.
- **toast:418** "focus goes to the next toast, else the one before, else back": When the focused toast closes, Jaspr (`focusFirst` in ui_sdk_jaspr/lib/src/toast.dart) moves focus to the first visible toast, not the next toast and then the previous one. Focus returns to the page only when none is left. Core has no `focusAfterClose` counterpart.
- **toast-swipe:50** "a second finger can't start another swipe of a toast while one swipes it": Jaspr's toast pointerdown replaces the running swipe with any new pointer (ui_sdk_jaspr/lib/src/toast.dart:291-303). A second finger takes over the swipe instead of being ignored.
- **toast-swipe:92** "a mouse drag %s": Jaspr swipes a toast on any primary-button press outside buttons and links. It doesn't leave selectable text to a mouse selection (ui_sdk_jaspr/lib/src/toast.dart:291).
- **drag-helpers:138** "moves focus off a button disabled while it has focus": Dart has no general keepFocus. keepDragFocus focuses only a moved sortable item's own descendants, so focus left on a button disabled mid-render is not moved to the next target.
- **drag-helpers:149** "moves focus off an element made inert while it has focus": As 138, for an element made inert while it has focus.
- **drag-helpers:163** "takes focus from an ancestor that a click focused instead": keepDragFocus leaves focus on any element other than body, so an ancestor focused by a click keeps it instead of handing it to the target.
- **gesture/golden:31** "there are 24 recorded gestures": Dart doesn't replay the 24 recorded UIKit gestures (upstream test/gesture/goldens), so the fitted iOS drawer preset is never checked against them.
- **gesture/golden:35** "the iOS preset rests where UIKit rested for at least 22 of 24 gestures": As 31: no check that the preset rests where UIKit rested.
- **gesture/golden:46** "the median path error is under 15px": As 31: no path-error check.
- **gesture/spring:49** "a spring that starts at its target has no progress to ease, so the easing is plain linear": A SpringMotion whose from equals its to gives a cssEasing of linear(0.0000,1.0000,…), a jump, not plain "linear" (progress() returns 0 at t=0 and 1 after). spring.dart is not owned.
- **press-keeps-focus:55** "a press on a part's non-editable item inside an editor keeps the caret in the editor": Dart has no shared pressKeepsFocus, and nothing keeps the caret on a press on a part's non-editable item inside an editor.
- **pointer-kind:49** "starts unknown, or at the server's guess, then reads the device": Dart has no pointer-kind store (createPointerKind/pointerKindOf). Renderers query (pointer: coarse) ad hoc, for example ui_sdk_jaspr/lib/src/drawer.dart:179.
- **pointer-kind:68** "hears a trackpad attached to a tablet, sharing one set of listeners between kinds": As 49: there are no shared listeners for pointer kinds.
- **pointer-kind:90** "reads unknown where the browser doesn't know the features": As 49.
- **pointer-kind:100** "guesses from Sec-CH-UA-Mobile only when it's sent": As 49: there is no server guess from Sec-CH-UA-Mobile.

### GAP-RENDERER (implemented in a renderer, but no browser test checks it)

- accordion:51 "values with spaces still make valid id references": Jaspr `SdkAccordion` builds ids as `${id}-${Uri.encodeComponent(value)}-trigger` (ui_sdk_jaspr/lib/src/accordion.dart:107), so spaces are encoded, but no browser test checks a value with spaces.
- details:23 "keys are the keyboard, and pointers say which kind they are": Implemented in ui_sdk_jaspr/lib/src/input_source.dart (`_sourceOf`, `_pointerSource`), but browser tests can dispatch only untrusted events, so no test reaches the trusted keyboard, mouse, touch or pen paths.
- details:42 "a click with no pointer or key behind it is virtual": `_sourceOf` maps a click with detail 0 outside a key target to virtual; untested for the same reason.
- details:46 "a pointer with no size and no pressure is made up, so virtual": `_pointerSource` maps a sizeless, pressureless pointer to virtual; untested for the same reason.
- details:59 "an event a script dispatched is programmatic": `_sourceOf` treats untrusted events as programmatic, then `ofEvent` falls back to the ambient source. No test isolates it; Jaspr tests set sources with `withChangeSource`.
- carousel:330 "renders the carousel pattern's roles before anything is measured": Jaspr sets region/carousel and group/slide roles (ui_sdk_jaspr/lib/src/carousel.dart:797,818), but no server or browser test asserts them on an unmeasured carousel. The browser test only asserts their absence on a static one.
- carousel:346 "the viewport and slides snap natively, so they page before hydration": Jaspr writes scroll-snap-type and per-slide scroll-snap-align (ui_sdk_jaspr/lib/src/carousel.dart:768-785,871), but no server-render test checks them before hydration.
- carousel:373 "indicators with a page select it, and the selected one holds the tab stop": Jaspr indicators use role tab (ui_sdk_jaspr/lib/src/carousel.dart:987). Browser tests check data-selected and focus but not aria-selected or tabindex roving.
- carousel-snap:6 "slides grouped into pages snap one by one again once a page holds one slide": Jaspr sets scroll-snap-align none on non-leading slides of a page and start otherwise (ui_sdk_jaspr/lib/src/carousel.dart:785), but no browser test changes perPage from 2 to 1 and checks that every slide snaps again.
- tree:442 "with `activation: "automatic"`, the child of a loading branch is selected inside a shadow root too": Jaspr checks focus through `stillFocused`, but no browser test runs the lazy step-in inside a shadow root.
- tree-reorder:376 "Escape during a drag puts the rows back": The shared sortable pointer adapter cancels on Escape, and that is checked for flat lists in ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows...". No browser test cancels an outline drag with Escape.
- timeline:41 "a list ignores busy": Jaspr emits aria-busy only when `feed && busy` (ui_sdk_jaspr/lib/src/timeline.dart:168), but no browser test renders a busy non-feed list; the core root part reports the raw busy flag.
- timeline:46 "items are list items in a list and articles in a feed": Jaspr sets item role article or listitem (ui_sdk_jaspr/lib/src/timeline.dart:93); no browser test asserts the item role.
- timeline:78 "markers and connectors are hidden from assistive technology": Jaspr sets aria-hidden on marker and connector (ui_sdk_jaspr/lib/src/timeline.dart:125,132); no browser test asserts it.
- resizable:492 "arrows move a handle, and leave Alt, Control and Meta to the browser": Jaspr (ui_sdk_jaspr/lib/src/resizable.dart keydown) and Flutter (HardwareKeyboard check) leave Alt, Control and Meta arrows unhandled, but no renderer test presses a modified arrow on a handle; core `ResizableController.key` takes no modifiers.
- resizable-props:334 "a handle disabled mid-drag stops following the pointer, like a disabled group": Core `disabledHandles` is fixed at construction and `drag()` does not re-check `locked`; disabling a handle mid-drag is a renderer prop change and no Jaspr or Flutter test checks that the drag stops and commits once.
- scroll-area:116 "a Firefox wheel in lines or pages scrolls as far as one in pixels": Jaspr scales a line-mode wheel by 16 px and a page-mode wheel by the viewport over a scrollbar (ui_sdk_jaspr/lib/src/scroll_area.dart:277-291), but no browser test sends a deltaMode 1 or 2 wheel. Core has no `wheelPixels` helper.
- scroll-area:173 "keys that scroll toward the start let go, but not while typing": Jaspr releases the end on ArrowUp, PageUp, Home and Shift+Space outside editors (ui_sdk_jaspr/lib/src/scroll_area.dart:357-366), the same set as upstream, but no browser test presses these keys.
- scroll-area:183 "the server assumes custom scrollbars, so native ones never flash": Jaspr writes `overflow:auto;scrollbar-width:none` on the viewport (ui_sdk_jaspr/lib/src/scroll_area.dart:347), but no server-render test asserts it.
- scroll-area:189 "scrollbars are hidden from assistive technology and hidden without overflow": Jaspr marks scrollbars and the corner aria-hidden. A scrollbar without overflow is hidden with `opacity:0;pointer-events:none`, not upstream's `display:none`. No browser test asserts either.
- scroll-area:196 "type always shows the scrollbar even without overflow": `type: always` showing without overflow is ported in core ("always shows even without overflow"), but no renderer test checks the scrollbar style.
- scroll-area:201 "a horizontal scrollbar runs along the bottom, short of the corner": Jaspr places a horizontal scrollbar at `bottom:0` and ends it short of the corner with `inset-inline-end:${cut}px`, a pixel value instead of `var(--scroll-area-corner-width)`. No browser test asserts this placement.
- busy-click:38 "a click on a busy page keeps the menu it opened": Jaspr Menu measures the press with the events' own `timeStamp` (ui_sdk_jaspr/lib/src/menu.dart:194,234), not the handler's run time, but no browser test delays the release handler. Menu is outside this group.
- busy-click:51 "a click on a busy page doesn't choose the option that opened under it": Jaspr Select compares `up.timeStamp - down.time` (ui_sdk_jaspr/lib/src/select.dart:289), but no browser test covers a delayed release landing on an option. Select is outside this group.
- meter:108 "the meter stays named while any of its labels is on the page": Core leaves label refcounting to the renderer (`GaugeView.attributes(hasLabel:)`). ui_sdk_jaspr/test/gauge_browser_test.dart "changes in page language reformat value text and multiple labels name the meter" names a meter from several labels but does not remove one label while another stays.
- gauge:102 "the bar stays named while any of its labels is on the page": Core leaves label refcounting to the renderer (`GaugeView.attributes(hasLabel:)`). ui_sdk_jaspr/test/gauge_browser_test.dart "changes in page language reformat value text and multiple labels name the meter" names a meter from several labels but does not remove one label while another stays.
- toast-swipe:65 "a swipe cut short by its region going away lets go of the toast": Jaspr clears data-swiping and the swipe variables on lostpointercapture (ui_sdk_jaspr/lib/src/toast.dart:338-347). No browser test unmounts the region mid-swipe.
- drag-helpers:70 "listens from the press when there is no threshold": Jaspr bindDrag with threshold 0 listens for Escape from the press, but no browser test binds without a threshold and cancelOnEscape.
- drag-helpers:117 "focuses the element again once a render moves it, or replaces it": Jaspr keepDragFocus (ui_sdk_jaspr/lib/src/drag_focus.dart) refocuses the moved or replaced item, but no browser test asserts document.activeElement after a reorder render.
- drag-helpers:175 "leaves focus that went somewhere else": keepDragFocus leaves focus that went elsewhere (now != body), but no browser test checks it.
- drag-session:64 "ends a drag as canceled when its component goes away": Jaspr components cancel their drag session on dispose, but no browser test unmounts a component mid-drag and checks the cancelled end.
- drag-session:136 "a held stepper stops stepping once its number input leaves the page": Number input family: Jaspr stops the repeat on unmount, but no browser test removes a held stepper.
- drag-session:169 "a slider that leaves the page mid-drag commits nothing": Slider family: no browser test unmounts a slider mid-drag and checks that nothing is committed.
- drag-session:182 "a new press on a slider ends a drag that missed its release, and takes over": Slider family: no browser test presses a slider again after a missed release.
- drag-session:203 "a held stepper commits nothing when its number input leaves the page": Number input family: no browser test checks the commit when a held stepper's input leaves the page.
- drag-session:223 "an area that leaves the page mid-drag commits nothing": Area (2D slider) family: no browser test unmounts an area mid-drag.
- drag-session:252 "a slider made read-only mid-drag stops following the pointer, and commits where it was": Slider family: no browser test makes a slider read-only mid-drag.
- drag-session:271 "an area disabled mid-drag stops following the pointer, and commits where it was": Area family: no browser test disables an area mid-drag.
- drag-session:310 "a second finger on a slider mid-drag leaves the value to the first": Slider family: no browser test puts a second finger on a slider mid-drag (the shared session rule is covered by ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once").
- drag-session:336 "a held stepper that leaves the page stops for good, and its release commits nothing": Number input family: no browser test removes a held stepper and then releases.
- drag-session:364 "a touch press while a mouse drags a slider leaves the drag to the mouse": Slider family: no browser test mixes a touch press with a mouse drag.
- drag-session:409 "a scrollbar thumb that leaves the page mid-drag leaves the content where the drag took it": Scroll area: no browser test unmounts a scrollbar mid-thumb-drag.
- drag-session:418 "Escape mid-drag still puts a scrollbar's content back where the drag began": Scroll area: Jaspr's thumb drag binds cancelOnEscape, but no browser test presses Escape mid-drag to check that the offset is restored.
- drag-session:432 "a new press on a scrollbar's thumb after a missed release leaves the content where the drag took it": Scroll area: no browser test presses a thumb again after a missed release.
- drag-session:443 "a scrollbar drag the browser cancels leaves the content where the drag took it": Scroll area: no browser test sends pointercancel during a thumb drag.
- drag-session:452 "a slider drag the browser cancels still commits where it got to": Slider family: no browser test sends pointercancel during a slider drag.
- drag-session:466 "a new press on a slider that the old drag's commit disabled, like through a fieldset, changes nothing": Slider family: no browser test disables a slider through a fieldset from a commit.
- drag-session:482 "a new press on a stepper that the old hold's commit disabled steps nothing": Number input family: no browser test disables a stepper from a hold's commit.
- reorder:487 "a press that doesn't move is a click, and changes nothing": No browser test presses and releases a reorder item without moving and asserts no change.
- reorder:550 "pointercancel, like the browser taking over for a scroll, puts the item back": bindDrag reports pointercancel as canceled (ui_sdk_jaspr/test/drag_pointer_browser_test.dart "refusal and manual cleanup..."), but no browser test checks that a reorder list restores its order on pointercancel.
- reorder:566 "destroying the list mid-drag stops following the pointer": No browser test unmounts SdkReorderList mid-drag and checks that document listeners are removed.
- reorder:856 "another pointer's release doesn't disarm the click guard of a drag canceled with Escape": No browser test releases a second pointer between an Escape cancel and the dragged pointer's release.
- reorder:888 "a release that sends no click after Escape, like a finger lifting, leaves the next click alone": No browser test checks that, after Escape and a release that sends no click, the next click passes without a new press.
- reorder:918 "Escape ends the drag for good": "Escape waits for the threshold..." checks the cancel but not that later moves and the release report nothing more.
- reorder:943 "Escape's click guard prevents the dragged pointer's click and lets another pointer's click through": The per-pointer click guard is checked only for a normal release ("thresholded drag ... guards its click"), not after an Escape cancel.
- hold:170 "a pointer press is canceled when the element loses focus": Jaspr ends a pointer press on blur (ui_sdk_jaspr/lib/src/hold.dart:194), but the browser test only blurs during a key press.
- hold:239 "a keydown another handler prevented doesn't start a press": Jaspr skips a keydown whose defaultPrevented is set (ui_sdk_jaspr/lib/src/hold.dart:166), but no browser test sends one.
- hold:268 "a mouse released outside the window ends the press": Jaspr ends a mouse press whose pointermove reports buttons 0 (ui_sdk_jaspr/lib/src/hold.dart:123), but no browser test releases a mouse outside the window.
- hold:303 "leaves keys alone when keys is empty": Jaspr takes a `keys` list (ui_sdk_jaspr/lib/src/hold.dart:16), but no test passes an empty one.
- hold:338 "keeps a long press from opening the browser's context menu": Jaspr prevents contextmenu during a touch press (ui_sdk_jaspr/lib/src/hold.dart:148), but no browser test checks it.
- press-keeps-focus:31 "a press on the element keeps focus where it is": Dart has no shared pressKeepsFocus. Jaspr components prevent mousedown one by one (for example token_input.dart and listbox.dart), and no browser test checks a press on non-field content.
- press-keeps-focus:36 "a press on a field inside the element focuses the field": As 31: no browser test checks that a press on a field inside still focuses the field.
- press-keeps-focus:44 "a press on a field a portal renders from inside the element focuses the field": As 31, for a field rendered through a portal.
- press-keeps-focus:68 "a press on a token's remove button keeps the caret in the editor around it": Jaspr's token remove button prevents pointerdown (ui_sdk_jaspr/lib/src/token_input.dart:453), but no browser test asserts it.
- tap-target:30 "a slider's control listens for clicks": WebKit tap retargeting: Jaspr's slider control has pointer listeners but no click listener, and no browser test checks it (slider family).
- tap-target:41 "a color picker's area and channel slider listen for clicks": As 30, for the color picker's area and channel slider (color family).
- repeat:135 "a click another listener prevented doesn't step": Jaspr's repeat adapter skips a click whose defaultPrevented is set, but no browser test sends one.
- repeat:190 "a held key repeats like a pointer, and stops on keyup": Jaspr repeats a held key through the shared RepeatPress timer, but no browser test holds a key past the delay.
- repeat:200 "with keys empty, the browser's click steps once per key press": Jaspr's repeat adapter takes a keys list, but no browser test passes an empty one.

### Fixes outside owned files

- Export `src/grid_focus.dart` from lib/ui_sdk_core.dart.
- spring.dart: a spring from a value to itself should ease as plain `linear`.
- Jaspr toast: ignore a second pointer during a swipe, and leave selectable text to mouse selection.
- overlays.dart: let the app tell the overlay host that it placed its own toast region.
- Add a shared pointer-kind store and a general keepFocus helper.


## Per-file tables

### accordion.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 13 | single mode keeps one item open | PORTED | test/upstream/accordion_test.dart |
| 21 | multiple mode adds and removes items in order | PORTED | test/upstream/accordion_test.dart |
| 31 | arrays with the same items are the same value | N/A | Upstream `sameValue` JS helper for array identity; the Dart equivalent behavior (equal list is not a change) is ported as "a controlled value passed as a new array each time doesn't render again". |
| 39 | a store doesn't render again for an equal array | N/A | Upstream framework-neutral `createStore` notification; Dart controllers notify through ChangeNotifier, and the equal-list case is ported in "a controlled value passed as a new array each time doesn't render again". |
| 51 | values with spaces still make valid id references | GAP-RENDERER | Jaspr `SdkAccordion` builds ids as `${id}-${Uri.encodeComponent(value)}-trigger` (ui_sdk_jaspr/lib/src/accordion.dart:107), so spaces are encoded, but no browser test checks a value with spaces. |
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
| 23 | keys are the keyboard, and pointers say which kind they are | GAP-RENDERER | Implemented in ui_sdk_jaspr/lib/src/input_source.dart (`_sourceOf`, `_pointerSource`), but browser tests can dispatch only untrusted events, so no test reaches the trusted keyboard, mouse, touch or pen paths. |
| 42 | a click with no pointer or key behind it is virtual | GAP-RENDERER | `_sourceOf` maps a click with detail 0 outside a key target to virtual; untested for the same reason. |
| 46 | a pointer with no size and no pressure is made up, so virtual | GAP-RENDERER | `_pointerSource` maps a sizeless, pressureless pointer to virtual; untested for the same reason. |
| 59 | an event a script dispatched is programmatic | GAP-RENDERER | `_sourceOf` treats untrusted events as programmatic, then `ofEvent` falls back to the ambient source. No test isolates it; Jaspr tests set sources with `withChangeSource`. |
| 65 | controllers, removed items and resets are programmatic, whatever the event | COVERED | ui_sdk_core/test/collapsible_test.dart "change details preserve controller events, cancellation, and source"; ui_sdk_core/test/dialog_upstream_test.dart "a pending open resolves with reason unmount when the dialog leaves" (unmount is programmatic); `ValueChange` sets programmatic for imperative reasons |
| 77 | a change without an event takes the source of the change that caused it | COVERED | ui_sdk_core/test/dialog_test.dart "controlled close keeps the input source through acknowledgement and nested dismissal"; ui_sdk_core/test/menu_test.dart "an item and its menu action share the initiating source" |
| 90 | closing a menu with a key closes its open submenu with the same source | N/A | Dart submenus are depth levels of one `SdkMenuController` with a single `onOpenChange`; there is no separate submenu instance to report its own source. |
| 110 | a change's source comes from its reason and its event | COVERED | ui_sdk_core/test/collapsible_test.dart "change details preserve controller events, cancellation, and source"; ui_sdk_core/test/toggle_group_test.dart "standalone toggle reports the event and source before the owner can veto" |
| 117 | isDismissal groups the reasons that dismiss a layer | N/A | Upstream's string-reason `isDismissal` helper; Dart reasons are per-component enums with no shared dismissal grouping. |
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
| 330 | renders the carousel pattern's roles before anything is measured | GAP-RENDERER | Jaspr sets region/carousel and group/slide roles (ui_sdk_jaspr/lib/src/carousel.dart:797,818), but no server or browser test asserts them on an unmeasured carousel. The browser test only asserts their absence on a static one. |
| 346 | the viewport and slides snap natively, so they page before hydration | GAP-RENDERER | Jaspr writes scroll-snap-type and per-slide scroll-snap-align (ui_sdk_jaspr/lib/src/carousel.dart:768-785,871), but no server-render test checks them before hydration. |
| 363 | Previous starts disabled and Next enabled, both still focusable | COVERED | ui_sdk_jaspr/test/carousel_browser_test.dart "carousel content accepts grid styling and exposes its live region to its controls" (Previous aria-disabled on the first page); ui_sdk_jaspr/test/carousel_primitive_browser_test.dart "an authored carousel scrolls to pages and follows scrolling" |
| 373 | indicators with a page select it, and the selected one holds the tab stop | GAP-RENDERER | Jaspr indicators use role tab (ui_sdk_jaspr/lib/src/carousel.dart:987). Browser tests check data-selected and focus but not aria-selected or tabindex roving. |
| 390 | rotation turns the live region off | COVERED | ui_sdk_jaspr/test/carousel_browser_test.dart "carousel content accepts grid styling and exposes its live region to its controls" (aria-live off and data-playing while playing) |
| 398 | pages before measuring, and reports why | PORTED | test/upstream/carousel_test.dart |
| 418 | before measuring, there's always a next page, no previous one on the first, and no progress | GAP | Design difference: Dart's `CarouselController` knows its slide count, so before measuring it reports a page count, and a looping carousel can go Previous from the first page; upstream has no pages and refuses Previous until measured. Changing this in carousel.dart would break the Flutter fixed-page loop, which never measures. "No progress before measuring" holds (`progress` is 0 without `readProgress`). |
| 427 | a canceled change stays on the page | PORTED | test/upstream/carousel_test.dart |
| 439 | paging by the user stops rotation, with the same reason | PORTED | test/upstream/carousel_test.dart |
| 454 | a controller's paging leaves rotation running | PORTED | test/upstream/carousel_test.dart |

### carousel-snap.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 6 | slides grouped into pages snap one by one again once a page holds one slide | GAP-RENDERER | Jaspr sets scroll-snap-align none on non-leading slides of a page and start otherwise (ui_sdk_jaspr/lib/src/carousel.dart:785), but no browser test changes perPage from 2 to 1 and checks that every slide snaps again. |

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
| 325 | with `activation: "automatic"`, the child of a loading branch keeps the key press that stepped into it | GAP | Dart tree selection changes (`ValueChange<List<String>, TreeReason>`) carry no triggering event, so the delayed step-in selection cannot report the ArrowRight that caused it. Adding an input to tree changes would change the public `TreeChange` callback type used by both renderers. |
| 366 | with `activation: "automatic"`, the child of a loading branch selects nothing once focus moved on | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "a second forward arrow waits for lazy children and respects focus ($destination)" (destination other row) |
| 403 | with `activation: "automatic"`, the child of a loading branch selects nothing once focus left the tree | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "a second forward arrow waits for lazy children and respects focus ($destination)" (destination outside) |
| 442 | with `activation: "automatic"`, the child of a loading branch is selected inside a shadow root too | GAP-RENDERER | Jaspr checks focus through `stillFocused`, but no browser test runs the lazy step-in inside a shadow root. |
| 489 | with `activation: "automatic"`, collapsing a loading branch forgets the key press that stepped into it | PORTED | test/upstream/tree_test.dart |
| 527 | `mode: "none"` writes no aria-selected and selects nothing | PORTED | test/upstream/tree_test.dart |
| 536 | Right expands, then steps in; Left steps out, then collapses | PORTED | test/upstream/tree_test.dart |
| 552 | a key on a child never reaches its parent's handler | PORTED | test/upstream/tree_test.dart |
| 565 | Up and Down skip items in collapsed branches; Home and End reach the ends | PORTED | test/upstream/tree_test.dart |
| 579 | `*` expands every sibling branch, and Alt+Right everything in one | PORTED | test/upstream/tree_test.dart |
| 592 | typeahead matches labels, never a branch's children | PORTED | test/upstream/tree_test.dart |
| 604 | right to left swaps Left and Right | PORTED | test/upstream/tree_test.dart |
| 616 | a branch shows mixed while only some of it is checked | PORTED | test/upstream/tree_test.dart |
| 636 | Space checks the focused item, and checking a branch checks what's in it | PORTED | test/upstream/tree_test.dart |
| 654 | disabled items keep their check | PORTED | test/upstream/tree_test.dart |
| 675 | development builds warn when checkboxes and a selection are both on | N/A | Development console.warn; Dart has no development warning channel. |
| 688 | items learn their place among their siblings once they're in the page | COVERED | ui_sdk_jaspr/test/tree_browser_test.dart "virtual rows retain hierarchy and End focuses the last leaf" (aria-level, aria-posinset, aria-setsize); ported "data gives every item its level and place among its siblings" covers the `TreeWindow` rows |
| 698 | a branch with no children loads them, then expands | PORTED | test/upstream/tree_test.dart |
| 720 | a failed load marks the branch, and the next expand tries again | PORTED | test/upstream/tree_test.dart |
| 740 | expanding again while loading cancels | COVERED | ui_sdk_core/test/tree_loading_test.dart "path branches precede files, load cancellation discards stale children and failure retries" |
| 759 | a key that moves past the rendered rows reports the row, and focus lands once it renders | COVERED | ui_sdk_flutter/test/tree_test.dart "virtual tree moves its window to the keyboard target"; ui_sdk_jaspr/test/tree_browser_test.dart "virtual rows retain hierarchy and End focuses the last leaf" |
| 786 | expands, collapses, reveals and focuses from outside | PORTED | test/upstream/tree_test.dart |
| 804 | focuses the item once a controlled tree's expanded value comes back | COVERED | ui_sdk_core/test/tree_test.dart "reveal waits for a controlled expansion and lands only on the latest requested item"; ui_sdk_jaspr/test/tree_browser_test.dart "controlled reveal focuses a nested row from outside the tree (virtual=$virtual)" |
| 827 | every item part hears the changes that touch it | N/A | Upstream's per-part subscription bookkeeping (`expectNoMissedUpdates`); Dart parts resolve from the controller on every notification. |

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
| 158 | subtreeEnd and placeOf read the outline | PORTED | test/upstream/tree-reorder_test.dart |
| 165 | depthRange keeps the row below with its parent | N/A | Upstream's `depthRange` helper is internal to its keyboard moves; Dart keeps the bound inside `_place`. The bounds are exercised by the ported Left/Right and "an item never takes another's children" cases. |
| 184 | movedRows moves an item with its children, shifting their depths | PORTED | test/upstream/tree-reorder_test.dart |
| 202 | Up and Down move an item and its children between rows, and Space drops it in one change | PORTED | test/upstream/tree-reorder_test.dart |
| 237 | Left and Right take an item out a level and in one, as far as the rows around it allow | PORTED | test/upstream/tree-reorder_test.dart |
| 254 | an item never takes another's children: above a deeper row it goes in as deep | PORTED | test/upstream/tree-reorder_test.dart |
| 267 | moving through a deeper branch comes back out at the depth it aimed for | PORTED | test/upstream/tree-reorder_test.dart |
| 288 | rows inside a collapsed item are skipped, and dropping in one goes after its children | PORTED | test/upstream/tree-reorder_test.dart |
| 312 | maxDepth caps how deep an item goes | PORTED | test/upstream/tree-reorder_test.dart |
| 321 | maxDepth counts the rows under an item too | PORTED | test/upstream/tree-reorder_test.dart |
| 336 | move() commits at once and reports the new parent | PORTED | test/upstream/tree-reorder_test.dart |
| 350 | a drag moves by the rows' middles and goes in a level for every indent sideways | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "outline supports nesting a branch below a collapsed row (pointer=$usePointer)" (one indent sideways nests under the row above); ui_sdk_flutter/test/reorder_test.dart "a branch nests under the previous parent with its descendants (pointer=$pointer)" |
| 376 | Escape during a drag puts the rows back | GAP-RENDERER | The shared sortable pointer adapter cancels on Escape, and that is checked for flat lists in ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows...". No browser test cancels an outline drag with Escape. |
| 396 | a row dropped where it was keeps the owner's rows | PORTED | test/upstream/tree-reorder_test.dart |
| 411 | a moved row lands where the user put it, among the owner's rows | PORTED | test/upstream/tree-reorder_test.dart |
| 444 | a row the owner deletes ends the move | PORTED | test/upstream/tree-reorder_test.dart |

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
| 218 | selecting, expanding and moving the stop reach the rows they change | N/A | Upstream's per-part subscription bookkeeping (`expectNoMissedUpdates` counts notified parts); Dart parts resolve from the controller on every notification. |

### timeline.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 12 | the root is a vertical list by default | PORTED | test/upstream/timeline_test.dart |
| 20 | an unknown orientation is vertical | N/A | Dart orientation is the typed `horizontal` bool, so an unknown orientation string cannot be passed. |
| 28 | a feed is busy only while busy is set | PORTED | test/upstream/timeline_test.dart |
| 41 | a list ignores busy | GAP-RENDERER | Jaspr emits aria-busy only when `feed && busy` (ui_sdk_jaspr/lib/src/timeline.dart:168), but no browser test renders a busy non-feed list; the core root part reports the raw busy flag. |
| 46 | items are list items in a list and articles in a feed | GAP-RENDERER | Jaspr sets item role article or listitem (ui_sdk_jaspr/lib/src/timeline.dart:93); no browser test asserts the item role. |
| 56 | the first item holds the tab stop before items bind | PORTED | test/upstream/timeline_test.dart |
| 62 | the current item says it's the current step | PORTED | test/upstream/timeline_test.dart |
| 78 | markers and connectors are hidden from assistive technology | GAP-RENDERER | Jaspr sets aria-hidden on marker and connector (ui_sdk_jaspr/lib/src/timeline.dart:125,132); no browser test asserts it. |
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
| 492 | arrows move a handle, and leave Alt, Control and Meta to the browser | GAP-RENDERER | Jaspr (ui_sdk_jaspr/lib/src/resizable.dart keydown) and Flutter (HardwareKeyboard check) leave Alt, Control and Meta arrows unhandled, but no renderer test presses a modified arrow on a handle; core `ResizableController.key` takes no modifiers. |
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
| 248 | a group that grows as a panel's pixel minimum changes fits the new minimum to the new size | PORTED | test/upstream/resizable-props_test.dart |
| 281 | a render that keeps a panel's size props measures nothing | PORTED | test/upstream/resizable-props_test.dart |
| 313 | disabling a group as its drag ends on new bounds commits and saves once | PORTED | test/upstream/resizable-props_test.dart |
| 334 | a handle disabled mid-drag stops following the pointer, like a disabled group | GAP-RENDERER | Core `disabledHandles` is fixed at construction and `drag()` does not re-check `locked`; disabling a handle mid-drag is a renderer prop change and no Jaspr or Flutter test checks that the drag stops and commits once. |
| 377 | a group disabled mid-drag gives the page back its cursor, text selection and iframes | N/A | Upstream writes a page-wide drag stylesheet (cursor, user-select, iframe pointer-events); the Jaspr handle uses pointer capture with handle-local `user-select:none` and cursor and writes no page-wide sheet. Ending the drag when the group is disabled is part of the 334 gap. |
| 432 | a touch drag resizes without writing the page's cursor and selection styles | N/A | Same design difference as above: Jaspr writes no page-wide cursor or selection styles for any pointer type. |
| 482 | a press outside every group measures no handle | N/A | Upstream listens for presses on the document; the Jaspr handle listens on its own element, so an outside press never reaches it. |

### resizable-selects.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 81 | no part misses a change | N/A | Upstream's per-part subscription bookkeeping (`expectNoMissedUpdates`); Dart parts resolve from the controller on every notification. |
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
| 116 | a Firefox wheel in lines or pages scrolls as far as one in pixels | GAP-RENDERER | Jaspr scales a line-mode wheel by 16 px and a page-mode wheel by the viewport over a scrollbar (ui_sdk_jaspr/lib/src/scroll_area.dart:277-291), but no browser test sends a deltaMode 1 or 2 wheel. Core has no `wheelPixels` helper. |
| 131 | always shows even without overflow | PORTED | test/upstream/scroll-area_test.dart |
| 135 | auto shows whenever there's overflow | PORTED | test/upstream/scroll-area_test.dart |
| 140 | scroll shows while scrolling or dragging, not on hover | PORTED | test/upstream/scroll-area_test.dart |
| 147 | hover shows on hover too, but never without overflow | PORTED | test/upstream/scroll-area_test.dart |
| 156 | moving away from the end lets go, whatever moved it | PORTED | test/upstream/scroll-area_test.dart |
| 160 | content growing or the end being reached keeps following | PORTED | test/upstream/scroll-area_test.dart |
| 167 | reaching the end while moving toward it follows again, and nothing else does | PORTED | test/upstream/scroll-area_test.dart |
| 173 | keys that scroll toward the start let go, but not while typing | GAP-RENDERER | Jaspr releases the end on ArrowUp, PageUp, Home and Shift+Space outside editors (ui_sdk_jaspr/lib/src/scroll_area.dart:357-366), the same set as upstream, but no browser test presses these keys. |
| 183 | the server assumes custom scrollbars, so native ones never flash | GAP-RENDERER | Jaspr writes `overflow:auto;scrollbar-width:none` on the viewport (ui_sdk_jaspr/lib/src/scroll_area.dart:347), but no server-render test asserts it. |
| 189 | scrollbars are hidden from assistive technology and hidden without overflow | GAP-RENDERER | Jaspr marks scrollbars and the corner aria-hidden. A scrollbar without overflow is hidden with `opacity:0;pointer-events:none`, not upstream's `display:none`. No browser test asserts either. |
| 196 | type always shows the scrollbar even without overflow | GAP-RENDERER | `type: always` showing without overflow is ported in core ("always shows even without overflow"), but no renderer test checks the scrollbar style. |
| 201 | a horizontal scrollbar runs along the bottom, short of the corner | GAP-RENDERER | Jaspr places a horizontal scrollbar at `bottom:0` and ends it short of the corner with `inset-inline-end:${cut}px`, a pixel value instead of `var(--scroll-area-corner-width)`. No browser test asserts this placement. |
| 217 | sticking to the end, it follows from the start, and its button starts hidden | PORTED | test/upstream/scroll-area_test.dart |
| 227 | a controller reads the area it's attached to | PORTED | test/upstream/scroll-area_test.dart |

### image-cropper.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 25 | setCrop keeps the crop inside the image, at the ratio and above the minimum | PORTED | test/upstream/image-cropper_test.dart |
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
| 270 | a new ratio fits the crop about its middle | GAP | Changing aspectRatio rebuilds the Dart controller with the old crop as its initial crop. That keeps the crop's corner, not its middle, and reports no change (no aspect-ratio-change reason exists). |
| 290 | a new image loads again and starts its own crop | PORTED | test/upstream/image-cropper_test.dart |
| 309 | nothing changes while disabled, and the buttons are disabled | PORTED | test/upstream/image-cropper_test.dart |
| 320 | a drag or a pan stops where it is once the cropper is disabled | PORTED | test/upstream/image-cropper_test.dart |
| 382 | Escape during a drag or a pan puts the crop back, and reports the last pointer event | PORTED | test/upstream/image-cropper_test.dart |
| 438 | a box shows the whole image, and a frame shows the crop as large as it fits | PORTED | test/upstream/image-cropper_test.dart |

### image-cropper-zoom-repeat.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 5 | the zoom input read back at the precision it keeps changes no crop | PORTED | test/upstream/image-cropper-zoom-repeat_test.dart |

### avatar.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 7 | reads an image's status without waiting for an event | COVERED | ui_sdk_core/test/avatar_test.dart "cached image survives replacement and stale results cannot overwrite it" (`sourceChanged(loaded:)` settles a cached or broken image without an event); the DOM read of `complete`/`naturalWidth` is in ui_sdk_jaspr/lib/src/avatar.dart:81 and exercised by ui_sdk_jaspr/test/avatar_browser_test.dart "loaded, replaced, failed and removed image update slots and callbacks" |
| 20 | renders the fallback and a hidden image until the image loads | COVERED | ui_sdk_jaspr/test/avatar_test.dart "initial markup loads an invisible image and honors fallback delay" (fallback present, image aria-hidden, data-loading-status idle) |
| 30 | a fallback with a delay isn't rendered at first, server markup included | COVERED | ui_sdk_jaspr/test/avatar_test.dart "initial markup loads an invisible image and honors fallback delay" (server markup omits a delayed fallback); ui_sdk_core/test/avatar_test.dart "fallback delay is measured from mount" |

### button.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 19 | debug logs the pending and error changes a press makes | N/A | console.debug logging of state changes; Dart has no debug option. |
| 36 | without debug, a press logs nothing | N/A | console.debug logging; see above. |
| 44 | the next press clears the last error, and a success keeps it clear | PORTED | test/upstream/button_test.dart |
| 66 | a handler that throws sets the error without going pending | PORTED | test/upstream/button_test.dart |
| 81 | a failed action warns with the error in development, thrown or rejected | N/A | Development console.warn on a failed action; Dart has no development warning channel. |
| 102 | a failed action keeps its error in strict mode instead of throwing | N/A | Upstream `__UI_SDK_STRICT__` global; Dart has no strict mode. Keeping the error instead of throwing is ported in "a handler that throws sets the error without going pending" and "the next press clears the last error...". |
| 130 | a successful action warns nothing | N/A | console.warn; see above. |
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
| 38 | a click on a busy page keeps the menu it opened | GAP-RENDERER | Jaspr Menu measures the press with the events' own `timeStamp` (ui_sdk_jaspr/lib/src/menu.dart:194,234), not the handler's run time, but no browser test delays the release handler. Menu is outside this group. |
| 51 | a click on a busy page doesn't choose the option that opened under it | GAP-RENDERER | Jaspr Select compares `up.timeStamp - down.time` (ui_sdk_jaspr/lib/src/select.dart:289), but no browser test covers a delayed release landing on an option. Select is outside this group. |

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
| 108 | the meter stays named while any of its labels is on the page | GAP-RENDERER | Core leaves label refcounting to the renderer (`GaugeView.attributes(hasLabel:)`). ui_sdk_jaspr/test/gauge_browser_test.dart "changes in page language reformat value text and multiple labels name the meter" names a meter from several labels but does not remove one label while another stays. |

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
| 102 | the bar stays named while any of its labels is on the page | GAP-RENDERER | Core leaves label refcounting to the renderer (`GaugeView.attributes(hasLabel:)`). ui_sdk_jaspr/test/gauge_browser_test.dart "changes in page language reformat value text and multiple labels name the meter" names a meter from several labels but does not remove one label while another stays. |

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
| 205 | the first toast asks the overlay host for a region, unless the app placed one | GAP | Partially ported as "the first toast asks the overlay host for a region" (test/upstream/toast_test.dart). The second half has no counterpart: `Overlays.toaster` (overlays.dart, not owned) mounts the host's toaster entry on first access, and nothing lets an app-placed region for the shared toaster suppress it. |
| 231 | a shown toast expires after its duration | PORTED | test/upstream/toast_test.dart |
| 241 | Infinity never expires | PORTED | test/upstream/toast_test.dart |
| 249 | pausing keeps the time left, and resuming continues from it | PORTED | test/upstream/toast_test.dart |
| 264 | pause reasons hold separately: one clearing never resumes while another holds | PORTED | test/upstream/toast_test.dart |
| 278 | a toast pushed out of view waits with its time, and one never shown never starts | PORTED | test/upstream/toast_test.dart |
| 292 | an update restarts the countdown, and a held toast waits | PORTED | test/upstream/toast_test.dart |
| 308 | a canceled timeout counts the full duration again, and a pause only pauses it | PORTED | test/upstream/toast_test.dart |
| 330 | a duration changed from Infinity to a number starts counting | PORTED | test/upstream/toast_test.dart |
| 342 | directions follow the side, and the alignment in the writing direction | PORTED | test/upstream/toast_test.dart |
| 349 | a press becomes a swipe past a few pixels, on an axis with a direction | GAP | No axis lock: Jaspr (ui_sdk_jaspr/lib/src/toast.dart pointermove) and Flutter follow the pointer on both axes from the first move. Neither has the few-pixel threshold nor picks an axis from the allowed directions. Core has no `swipeAxis` counterpart. |
| 356 | movement toward a direction is free, and against it resists | GAP | No resistance against a disallowed direction: the Jaspr toast writes the raw pointer delta to --toast-swipe-x/y. Core has no `swipeOffset` counterpart. |
| 363 | far enough or fast enough dismisses, toward allowed directions only | PORTED | test/upstream/toast_test.dart |
| 397 | offsets add up the heights in front, and closing toasts keep their place | COVERED | ui_sdk_jaspr/test/toast_browser_test.dart "stack measurement and inert exit follow CSS animation completion" (--toast-offset sums the heights in front); ui_sdk_core/test/toast_test.dart "leaving entries retain their index and pending announcements wait one second" |
| 418 | focus goes to the next toast, else the one before, else back | GAP | When the focused toast closes, Jaspr (`focusFirst` in ui_sdk_jaspr/lib/src/toast.dart) moves focus to the first visible toast, not the next toast and then the previous one. Focus returns to the page only when none is left. Core has no `focusAfterClose` counterpart. |
| 426 | without an alert dialog of yours, the overlay host renders one and it answers | PORTED | test/upstream/toast_test.dart |
| 445 | questions the host renders wait for the one before | COVERED | ui_sdk_core/test/confirm_test.dart "concurrent questions receive their own answer and unmount drains the queue"; ui_sdk_jaspr/test/dialog_browser_test.dart "confirm host focuses Cancel and advances the question queue"; ui_sdk_flutter/test/dialog_test.dart "confirm host queues two questions and honors cancel" |
| 466 | a press that succeeds leaves no entry, and a failed one goes with its toast | PORTED | test/upstream/toast_test.dart |
| 503 | an action going pending and failing logs, like a change | N/A | Upstream console.debug logging; Dart has no debug log option. |
| 528 | a second copy of core finds the shared toast's internals | N/A | JS module duplication (two copies of core sharing internals through a global symbol); no Dart counterpart. |

### toast-height.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 5 | a height that couldn't be measured leaves its variable unset | N/A | Jaspr writes --toast-height from offsetHeight, which is always a finite whole number, so an unmeasurable height can't occur. |

### toast-swipe.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 50 | a second finger can't start another swipe of a toast while one swipes it | GAP | Jaspr's toast pointerdown replaces the running swipe with any new pointer (ui_sdk_jaspr/lib/src/toast.dart:291-303). A second finger takes over the swipe instead of being ignored. |
| 65 | a swipe cut short by its region going away lets go of the toast | GAP-RENDERER | Jaspr clears data-swiping and the swipe variables on lostpointercapture (ui_sdk_jaspr/lib/src/toast.dart:338-347). No browser test unmounts the region mid-swipe. |
| 92 | a mouse drag %s | GAP | Jaspr swipes a toast on any primary-button press outside buttons and links. It doesn't leave selectable text to a mouse selection (ui_sdk_jaspr/lib/src/toast.dart:291). |
| 110 | a quick short swipe held still before release snaps back, and one released at once dismisses | PORTED | test/upstream/toast-swipe_test.dart |
| 124 | a flick after a short rest dismisses, counting the move that starts the swipe | PORTED | test/upstream/toast-swipe_test.dart |

### drag-helpers.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 47 | ends a started gesture as canceled and keeps the key from anything else | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "Escape waits for the threshold, cancels and preserves the next independent click" (once past the threshold, Escape ends as cancelled and the event is consumed) |
| 62 | leaves Escape alone until the pointer passes the threshold | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "Escape waits for the threshold, cancels and preserves the next independent click" (Escape before the threshold returns true and is not consumed) |
| 70 | listens from the press when there is no threshold | GAP-RENDERER | Jaspr bindDrag with threshold 0 listens for Escape from the press, but no browser test binds without a threshold and cancelOnEscape. |
| 88 | clears now when the value already changed, like an uncontrolled store | PORTED | test/upstream/drag-helpers_test.dart |
| 95 | keeps the draft until a controlled value arrives | PORTED | test/upstream/drag-helpers_test.dart |
| 104 | clears a task later when the parent keeps the old value, and only once | PORTED | test/upstream/drag-helpers_test.dart |
| 117 | focuses the element again once a render moves it, or replaces it | GAP-RENDERER | Jaspr keepDragFocus (ui_sdk_jaspr/lib/src/drag_focus.dart) refocuses the moved or replaced item, but no browser test asserts document.activeElement after a reorder render. |
| 138 | moves focus off a button disabled while it has focus | GAP | Dart has no general keepFocus. keepDragFocus focuses only a moved sortable item's own descendants, so focus left on a button disabled mid-render is not moved to the next target. |
| 149 | moves focus off an element made inert while it has focus | GAP | As 138, for an element made inert while it has focus. |
| 163 | takes focus from an ancestor that a click focused instead | GAP | keepDragFocus leaves focus on any element other than body, so an ancestor focused by a click keeps it instead of handing it to the target. |
| 175 | leaves focus that went somewhere else | GAP-RENDERER | keepDragFocus leaves focus that went elsewhere (now != body), but no browser test checks it. |

### drag-session.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 46 | ignores a second finger while one drags, and takes the next press once it lifts | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" |
| 57 | ignores a press with another button | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (a button-2 press is refused) |
| 64 | ends a drag as canceled when its component goes away | GAP-RENDERER | Jaspr components cancel their drag session on dispose, but no browser test unmounts a component mid-drag and checks the cancelled end. |
| 74 | ends a drag as canceled through cancel | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (session.cancel() ends the drag as cancelled, once) |
| 81 | a drag that refuses to start leaves the way clear for the next press | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (an onStart that returns false leaves the next press free) |
| 92 | a new press of the same kind ends a drag that missed its release | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (a new primary press ends the stale drag as cancelled) |
| 102 | a press that lifts before startOnMove picks is a tap, and nothing starts | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "a deferred drag can tap, yield to scrolling, or take ownership on movement" (a press that lifts before moving taps) |
| 121 | a press startOnMove lets go of, like a scroll, leaves the way clear for the next | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "a deferred drag can tap, yield to scrolling, or take ownership on movement" (pointercancel from a scroll leaves the session free) |
| 136 | a held stepper stops stepping once its number input leaves the page | GAP-RENDERER | Number input family: Jaspr stops the repeat on unmount, but no browser test removes a held stepper. |
| 169 | a slider that leaves the page mid-drag commits nothing | GAP-RENDERER | Slider family: no browser test unmounts a slider mid-drag and checks that nothing is committed. |
| 182 | a new press on a slider ends a drag that missed its release, and takes over | GAP-RENDERER | Slider family: no browser test presses a slider again after a missed release. |
| 203 | a held stepper commits nothing when its number input leaves the page | GAP-RENDERER | Number input family: no browser test checks the commit when a held stepper's input leaves the page. |
| 223 | an area that leaves the page mid-drag commits nothing | GAP-RENDERER | Area (2D slider) family: no browser test unmounts an area mid-drag. |
| 252 | a slider made read-only mid-drag stops following the pointer, and commits where it was | GAP-RENDERER | Slider family: no browser test makes a slider read-only mid-drag. |
| 271 | an area disabled mid-drag stops following the pointer, and commits where it was | GAP-RENDERER | Area family: no browser test disables an area mid-drag. |
| 310 | a second finger on a slider mid-drag leaves the value to the first | GAP-RENDERER | Slider family: no browser test puts a second finger on a slider mid-drag (the shared session rule is covered by ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once"). |
| 336 | a held stepper that leaves the page stops for good, and its release commits nothing | GAP-RENDERER | Number input family: no browser test removes a held stepper and then releases. |
| 364 | a touch press while a mouse drags a slider leaves the drag to the mouse | GAP-RENDERER | Slider family: no browser test mixes a touch press with a mouse drag. |
| 409 | a scrollbar thumb that leaves the page mid-drag leaves the content where the drag took it | GAP-RENDERER | Scroll area: no browser test unmounts a scrollbar mid-thumb-drag. |
| 418 | Escape mid-drag still puts a scrollbar's content back where the drag began | GAP-RENDERER | Scroll area: Jaspr's thumb drag binds cancelOnEscape, but no browser test presses Escape mid-drag to check that the offset is restored. |
| 432 | a new press on a scrollbar's thumb after a missed release leaves the content where the drag took it | GAP-RENDERER | Scroll area: no browser test presses a thumb again after a missed release. |
| 443 | a scrollbar drag the browser cancels leaves the content where the drag took it | GAP-RENDERER | Scroll area: no browser test sends pointercancel during a thumb drag. |
| 452 | a slider drag the browser cancels still commits where it got to | GAP-RENDERER | Slider family: no browser test sends pointercancel during a slider drag. |
| 466 | a new press on a slider that the old drag's commit disabled, like through a fieldset, changes nothing | GAP-RENDERER | Slider family: no browser test disables a slider through a fieldset from a commit. |
| 482 | a new press on a stepper that the old hold's commit disabled steps nothing | GAP-RENDERER | Number input family: no browser test disables a stepper from a hold's commit. |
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
| 316 | horizontal lists move with Left and Right, swapped right to left | PORTED | test/upstream/reorder_test.dart |
| 330 | a disabled item can't be picked up, but others move past it | PORTED | test/upstream/reorder_test.dart |
| 347 | a canceled change puts the item back | PORTED | test/upstream/reorder_test.dart |
| 365 | a controlled list shows the dropped order until its new value arrives, without the old one between | PORTED | test/upstream/reorder_test.dart |
| 391 | a controlled list whose parent keeps the old value shows it again | COVERED | ui_sdk_core/test/reorder_test.dart "controlled drops retain the draft until acknowledgment, veto or next task" (next task restores the owner's order) |
| 407 | a controlled list whose new value also drops an item lets go of the dropped one | PORTED | test/upstream/reorder_test.dart |
| 429 | move() commits at once, for a menu item like Move to top | COVERED | ui_sdk_core/test/reorder_test.dart "a grabbed group skips disabled members, moves together and commits once" (move() true with reason imperative, repeated move false) |
| 445 | a drag past the threshold picks the item up, reorders by the items' middles, and drops in one change | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows and clears its preview or translation (preview=$preview)" |
| 471 | the dragged element gets --drag-x and --drag-y that keep it under the pointer, cleared on drop | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows and clears its preview or translation" checks --drag-y is set during the drag and cleared on drop; the exact 10px/5px residual offsets are not asserted |
| 487 | a press that doesn't move is a click, and changes nothing | GAP-RENDERER | No browser test presses and releases a reorder item without moving and asserts no change. |
| 501 | a press something else already handled, like a toggle inside the item, doesn't start a drag | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" (a defaultPrevented pointerdown is refused) |
| 525 | Escape during a drag puts the item back | COVERED | ui_sdk_jaspr/test/reorder_browser_test.dart "a pointer drag reorders real rows and clears its preview or translation" (Escape during a second drag clears the draft without a change) |
| 550 | pointercancel, like the browser taking over for a scroll, puts the item back | GAP-RENDERER | bindDrag reports pointercancel as canceled (ui_sdk_jaspr/test/drag_pointer_browser_test.dart "refusal and manual cleanup..."), but no browser test checks that a reorder list restores its order on pointercancel. |
| 566 | destroying the list mid-drag stops following the pointer | GAP-RENDERER | No browser test unmounts SdkReorderList mid-drag and checks that document listeners are removed. |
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
| 856 | another pointer's release doesn't disarm the click guard of a drag canceled with Escape | GAP-RENDERER | No browser test releases a second pointer between an Escape cancel and the dragged pointer's release. |
| 888 | a release that sends no click after Escape, like a finger lifting, leaves the next click alone | GAP-RENDERER | No browser test checks that, after Escape and a release that sends no click, the next click passes without a new press. |
| 918 | Escape ends the drag for good | GAP-RENDERER | "Escape waits for the threshold..." checks the cancel but not that later moves and the release report nothing more. |
| 943 | Escape's click guard prevents the dragged pointer's click and lets another pointer's click through | GAP-RENDERER | The per-pointer click guard is checked only for a normal release ("thresholded drag ... guards its click"), not after an Escape cancel. |
| 984 | onStart returning false stops following the pointer | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "refusal and manual cleanup discard samples while a missed mouse release flushes them" (onStart false: no moves, no end) |
| 1000 | a new pen press ends the drag that missed its release, without committing it, and picks up the pressed item | COVERED | ui_sdk_jaspr/test/drag_pointer_browser_test.dart "one session rejects secondary presses and cancels a stale primary drag once" covers the session; the reorder list's pick-up of the newly pressed item is not asserted in a browser test |
| 1040 | an item the owner removes mid-drag stays removed when the drag drops | PORTED | test/upstream/reorder_test.dart |
| 1059 | an item the owner removes mid-drag stays removed when the value renders before it lands | N/A | React renders a controlled value through `preview()` before handing it over; Dart has a single `syncOrder`, ported as "an item the owner removes mid-drag stays removed when the drag drops". |
| 1078 | an order the owner changes mid-move stays when the item drops where it was | PORTED | test/upstream/reorder_test.dart |
| 1088 | an order the owner changes mid-move keeps the moved item where the user put it | PORTED | test/upstream/reorder_test.dart |
| 1098 | a group the owner reverses mid-move stays where the user put it | COVERED | ui_sdk_core/test/reorder_test.dart "owner changes rebase a held block in the new source order" |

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
| 170 | a pointer press is canceled when the element loses focus | GAP-RENDERER | Jaspr ends a pointer press on blur (ui_sdk_jaspr/lib/src/hold.dart:194), but the browser test only blurs during a key press. |
| 182 | a key press is canceled when the window loses focus | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (blur during a key hold ends it as cancelled) |
| 194 | a Space press canceled with Escape keeps its keyup from clicking | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (Escape, then Space repeat and keyup return false) |
| 205 | an Enter press canceled with Escape keeps the key's repeats from clicking | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" |
| 220 | an onHold that unbinds or moves focus mid-repeat stops the repeats | COVERED | core test/hold_test.dart "a hold can unbind or replace itself inside a callback" |
| 239 | a keydown another handler prevented doesn't start a press | GAP-RENDERER | Jaspr skips a keydown whose defaultPrevented is set (ui_sdk_jaspr/lib/src/hold.dart:166), but no browser test sends one. |
| 250 | ignores a press onPress turns down | PORTED | test/upstream/hold_test.dart |
| 258 | ignores another mouse button and a second finger | PORTED | test/upstream/hold_test.dart |
| 268 | a mouse released outside the window ends the press | GAP-RENDERER | Jaspr ends a mouse press whose pointermove reports buttons 0 (ui_sdk_jaspr/lib/src/hold.dart:123), but no browser test releases a mouse outside the window. |
| 279 | Space held holds, and its release doesn't click | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (a held key ends held, and its keyup returns false) |
| 294 | a short press of Enter clicks once, however often the key repeats | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "keyboard hold owns repeats, cancellation, and short-key activation" (repeats return true; one press) |
| 303 | leaves keys alone when keys is empty | GAP-RENDERER | Jaspr takes a `keys` list (ui_sdk_jaspr/lib/src/hold.dart:16), but no test passes an empty one. |
| 312 | a disabled element can't be pressed, and stops repeating once disabled | PORTED | test/upstream/hold_test.dart |
| 325 | marks the press and the hold for CSS, with the delay as a variable | COVERED | ui_sdk_jaspr/test/hold_browser_test.dart "pointer holds keep clicks for short taps and suppress them after a hold or cancellation" (data-holding, data-held and --hold-delay set and removed) |
| 338 | keeps a long press from opening the browser's context menu | GAP-RENDERER | Jaspr prevents contextmenu during a touch press (ui_sdk_jaspr/lib/src/hold.dart:148), but no browser test checks it. |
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
| 31 | there are 24 recorded gestures | GAP | Dart doesn't replay the 24 recorded UIKit gestures (upstream test/gesture/goldens), so the fitted iOS drawer preset is never checked against them. |
| 35 | the iOS preset rests where UIKit rested for at least 22 of 24 gestures | GAP | As 31: no check that the preset rests where UIKit rested. |
| 46 | the median path error is under 15px | GAP | As 31: no path-error check. |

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
| 188 | pulling down on scrolled content scrolls it first, then moves the sheet in the same gesture | COVERED | ui_sdk_flutter/test/drawer_test.dart "one drawer gesture expands, scrolls the inner list and returns across its edge"; ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "pointer drawer hands a body touch between its sheet and list (expand=$expand)" |
| 207 | pushing up at the largest snap point scrolls the content instead | COVERED | ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "pointer drawer hands a body touch between its sheet and list (expand=$expand)" |
| 226 | a release while scrolling the content rests on the largest snap point and lets the content coast | COVERED | ui_sdk_jaspr/test/sheet_body_drag_browser_test.dart "logical start drawer transfers travel into an RTL list and coasts after release"; ui_sdk_flutter/test/drawer_test.dart "a list keeps the drag and its release momentum with scroll expansion disabled" |
| 243 | a programmatic snap settles with the imperative reason | PORTED | test/upstream/gesture_machine_test.dart |
| 253 | the scroll-snap driver's rest reports the snap point it landed on | COVERED | ui_sdk_jaspr/test/dialog_browser_test.dart "native drawer settles from the browser offset and reports a refused bounce once (dismissible=$dismissible)" |
| 262 | a snap carries the reason that asked for it | PORTED | test/upstream/gesture_machine_test.dart |
| 273 | a refused dismissal dips toward closing and springs back to where it rested | COVERED | ui_sdk_core/test/drawer_test.dart "a vetoed swipe returns to the resting extent, next session reopens at initial"; ui_sdk_core/test/upstream/sheet-refused-swipe_test.dart |
| 286 | a closed sheet ignores a nudge | PORTED | test/upstream/gesture_machine_test.dart |
| 292 | with the iOS preset, the band past the largest snap point stops near 23px | PORTED | test/upstream/gesture_machine_test.dart |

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
| 49 | a spring that starts at its target has no progress to ease, so the easing is plain linear | GAP | A SpringMotion whose from equals its to gives a cssEasing of linear(0.0000,1.0000,…), a jump, not plain "linear" (progress() returns 0 at t=0 and 1 after). spring.dart is not owned. |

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
| 10 | Enter and Space press a button rendered as an SVG element | N/A | Jaspr renders the button primitive as an element whose keys it handles itself, with no SVG host binding. Dart has no bind-to-any-element API for an SVG <g>. |

### press-keeps-focus.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 31 | a press on the element keeps focus where it is | GAP-RENDERER | Dart has no shared pressKeepsFocus. Jaspr components prevent mousedown one by one (for example token_input.dart and listbox.dart), and no browser test checks a press on non-field content. |
| 36 | a press on a field inside the element focuses the field | GAP-RENDERER | As 31: no browser test checks that a press on a field inside still focuses the field. |
| 44 | a press on a field a portal renders from inside the element focuses the field | GAP-RENDERER | As 31, for a field rendered through a portal. |
| 55 | a press on a part's non-editable item inside an editor keeps the caret in the editor | GAP | Dart has no shared pressKeepsFocus, and nothing keeps the caret on a press on a part's non-editable item inside an editor. |
| 68 | a press on a token's remove button keeps the caret in the editor around it | GAP-RENDERER | Jaspr's token remove button prevents pointerdown (ui_sdk_jaspr/lib/src/token_input.dart:453), but no browser test asserts it. |

### pointer-kind.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 49 | starts unknown, or at the server's guess, then reads the device | GAP | Dart has no pointer-kind store (createPointerKind/pointerKindOf). Renderers query (pointer: coarse) ad hoc, for example ui_sdk_jaspr/lib/src/drawer.dart:179. |
| 68 | hears a trackpad attached to a tablet, sharing one set of listeners between kinds | GAP | As 49: there are no shared listeners for pointer kinds. |
| 90 | reads unknown where the browser doesn't know the features | GAP | As 49. |
| 100 | guesses from Sec-CH-UA-Mobile only when it's sent | GAP | As 49: there is no server guess from Sec-CH-UA-Mobile. |

### tap-target.test.ts

| Line | Case | Class | Citation / reason |
|---|---|---|---|
| 30 | a slider's control listens for clicks | GAP-RENDERER | WebKit tap retargeting: Jaspr's slider control has pointer listeners but no click listener, and no browser test checks it (slider family). |
| 41 | a color picker's area and channel slider listen for clicks | GAP-RENDERER | As 30, for the color picker's area and channel slider (color family). |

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
| 135 | a click another listener prevented doesn't step | GAP-RENDERER | Jaspr's repeat adapter skips a click whose defaultPrevented is set, but no browser test sends one. |
| 144 | a tap steps once on release, and a finger that scrolls never steps | PORTED | test/upstream/repeat_test.dart |
| 158 | a held finger steps once held, then repeats, and its release doesn't step again | PORTED | test/upstream/repeat_test.dart |
| 166 | a tap released off the element doesn't step | PORTED | test/upstream/repeat_test.dart |
| 178 | a key press steps once on keydown, however often the key repeats | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (Enter steps once; repeats and keyup don't step) |
| 190 | a held key repeats like a pointer, and stops on keyup | GAP-RENDERER | Jaspr repeats a held key through the shared RepeatPress timer, but no browser test holds a key past the delay. |
| 200 | with keys empty, the browser's click steps once per key press | GAP-RENDERER | Jaspr's repeat adapter takes a keys list, but no browser test passes an empty one. |
| 210 | stops repeating when onStep returns false | PORTED | test/upstream/repeat_test.dart |
| 221 | a press onPress turns down doesn't step, and neither does its click | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (a refused keyboard press doesn't step, and its clicks don't either) |
| 230 | a first step that moves focus ends the press, for a pointer and a key | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (a first step that blurs ends the press with a blur event) |
| 260 | a first step that unbinds leaves no press behind, for a pointer and a key | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (stop() removes the listeners: a later click doesn't step) |
| 276 | the click that follows a key press onPress turns down doesn't step, from Enter or Space | COVERED | ui_sdk_jaspr/test/repeat_browser_test.dart "a refused keyboard press suppresses its native click, accepted keys step once" (clicks after a refused Enter press don't step); Space refusal is not separately checked |
| 293 | a disabled element doesn't step from a press, a tap or a click | PORTED | test/upstream/repeat_test.dart |
| 303 | cleanup stops a press under way and removes its listeners | PORTED | test/upstream/repeat_test.dart |
