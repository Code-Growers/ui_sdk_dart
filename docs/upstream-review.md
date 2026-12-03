# Upstream review through 941398e

This review covers all 60 commits from the catalogue pin at `3fe7192` through `941398e`. The catalogue stays pinned while the applicable gaps below are open. [Upstream comparison](https://github.com/vercel-labs/ui/compare/3fe7192e00cc14700ac9a29b4e4776e7467df84d...941398eca5e21ec443cfa6083d3e0c106e4ebc1b)

## Covered in Dart

| Upstream | Dart behavior |
| --- | --- |
| `a91eb90`, `83e116e` | Jaspr observation excludes private text from discovered accessible names, including references into protected DOM. |
| `78a66e3`, `0e2ca5b` | Agent toggle-group writes honor the individual toggle callback and refuse releasing a disabled pressed member. |
| `eb1a0ac`, `0118f40` | Jaspr Trigger Menu recognizes shadow-root focus and refuses writes to read-only fields. |
| `0c63e51` | Jaspr modal isolation preserves inert state that the page sets while the modal is open. |
| `d6535c8`, `7157307` | Token Input preserves the caret when a change is canceled or the same value is written back. |
| `abed07b`, `a14cbce` | Tree accepts a unique visible label in agent bulk writes and refuses a leaf as an expansion target. |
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
| `1b9191a` | Navigation Menu agent queries list panel triggers, resolve their unique labels and refuse plain links or unknown panel values. |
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
| `9945702`, `0f7dffc`, `df2999f` | Jaspr snapshots and queries follow live document order, including nested components, marked native controls and controls moved into nested shadow hosts. Flutter snapshots follow widget tree order across keyed moves, keeping parent controls before their children and preserving refs. Jaspr Listbox snapshots list visible options in DOM order before applying the item limit. A query within the list can still retrieve its complete option data. Tabs expose rendered choices and accept an exact value or a unique folded accessible label. Jaspr follows live DOM order and availability. Flutter reads mounted labels and excludes decorative tab icons. Radio-backed controls in both renderers report available choices in layout order. They resolve a unique label or serialized key to the original typed value. Other components’ item order and shared popup row ownership still need verification. Dialogs, popovers and menus resolve the current list or table row from the opening trigger, including when two rows supply the same payload. Flutter exposes record labels through `SdkObservationRow`. Jaspr native controls, SDK editors, controller views and custom primitives accept a target combining the control label and row text. Flutter SDK controls and custom primitives use the nearest supplied record label. Matching respects word boundaries and folds accents and German sharp S. A row-targeted action rechecks the owner after approval. |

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
