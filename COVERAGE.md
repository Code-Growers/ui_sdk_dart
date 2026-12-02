# Port coverage

Component directories from [upstream revision 3fe7192](https://github.com/vercel-labs/ui/tree/3fe7192e00cc14700ac9a29b4e4776e7467df84d/packages/core/src/components). Partial means native implementations are available with open coverage items. Verified means the family-specific interactions, parts and accessibility contracts listed below have been checked for that renderer. Full parity requires checking the upstream options, parts, interaction cases and accessible output.

See the [upstream review](docs/upstream-review.md) for changes after the catalogue pin.

| Family | Jaspr | Flutter |
| --- | --- | --- |
| accordion | Partial | Partial |
| autocomplete | Partial | Partial |
| avatar | Verified | Verified |
| button | Partial | Partial |
| calendar | Partial | Partial |
| carousel | Partial | Partial |
| checkbox | Partial | Partial |
| collapsible | Partial | Partial |
| color-picker | Partial | Partial |
| combobox | Partial | Partial |
| command | Partial | Partial |
| date-input | Partial | Partial |
| date-picker | Partial | Partial |
| dialog | Partial | Partial |
| drawer | Partial | Partial |
| field | Partial | Partial |
| file-input | Partial | Partial |
| hover-card | Partial | Partial |
| image-cropper | Partial | Partial |
| input | Partial | Partial |
| label | Partial | Partial |
| listbox | Partial | Partial |
| menu | Partial | Partial |
| menubar | Partial | Partial |
| meter | Verified | Verified |
| navigation-menu | Partial | Partial |
| number-input | Partial | Partial |
| otp-input | Partial | Partial |
| pagination | Verified | Verified |
| password-input | Partial | Partial |
| popover | Partial | Partial |
| progress | Verified | Verified |
| radio | Partial | Partial |
| rating | Partial | Partial |
| resizable | Partial | Partial |
| scroll-area | Partial | Partial |
| segmented-control | Partial | Partial |
| select | Partial | Partial |
| separator | Verified | Verified |
| slider | Partial | Partial |
| switch | Partial | Partial |
| tabs | Partial | Partial |
| timeline | Verified | Verified |
| toast | Partial | Partial |
| toggle | Partial | Partial |
| token-input | Partial | Partial |
| toolbar | Partial | Partial |
| tooltip | Partial | Partial |
| tree | Partial | Partial |
| trigger-menu | Partial | Partial |
| waterfall | Partial | Partial |

The [upstream catalogue](UPSTREAM.md) lists each exported primitive, its options, slots and slot properties. Regenerate it with `bun tool/upstream_catalogue.mjs /path/to/pinned/upstream > UPSTREAM.md`.

## Primitive authoring

Agent actions on a closed Menu resolve a live trigger before opening or invoking an item. If the primary trigger is disabled, an enabled detached trigger supplies the anchor and payload. Tree expansion and checking actions accept exact keys and unique visible item labels. Searchable Select tracks the first enabled async result until the user moves the highlight.

Agent-driven toggle group edits call every affected toggle before the group commits, so a toggle can veto the change. Jaspr resolves agent label references in the control's own DOM tree, filters private host ancestry, and restores Trigger Menu focus and caret inside a shadow root.

The observation registry resolves Jaspr DOM labels at read time and omits text from sources marked `data-agent-hidden` or `data-agent-secret`. Agent toggle-group actions preserve disabled selections, and a read-only Trigger Menu editor refuses agent edits. The Jaspr managed dialog layer preserves an `inert` attribute the page writes during a modal session. The shared Token Input preserves the intended caret when an owner later writes back a vetoed edit.

The Dart kernel supports typed options, immutable state, a per-instance API, typed slots, cancellable changes, controlled state, subscriptions, and disposal. Both renderers expose a lifecycle-managed `SdkPrimitive` host. Observation scopes on both renderers publish opt-in primitive changes. Button, Toggle, Collapsible, Input, Textarea, Password Input, Checkbox, Switch, Radio, Select, Number Input, Pagination, Carousel, Tabs, Listbox, Menu, Accordion, Slider, Tree, Combobox, Autocomplete, Resizable, Color Picker, Image Cropper, Rating, Segmented Control, Dialog, Alert Dialog, Drawer, Popover, Tooltip, Hover Card, Calendar, Date Picker, OTP Input, Date Input, Time Input, Command, Waterfall, Navigation Menu, Menubar, Token Input, Trigger Menu, Checkbox Group, Toggle Group, File Input and Toast report changes in both renderers. The registry searches mounted controls and the items exposed by choice and command components. App-declared paths can open a section and wait for its controls to mount before continuing. A step can check a current value or option label before applying later edits. It runs menu actions by id or label, including asynchronous handlers. Custom primitives can require confirmation or opt out of discovery. One-time codes, passwords and sensitive autofill fields are redacted before listeners and history receive their values. History can seek through mounted controls that supply a setter, respects vetoes, stops at redacted or unavailable values, and discards redo entries after a new change. Source-specific undo preserves later edits by other sources and reports unavailable or redacted keys. Scoped history can fold continuous edits and describe recorded values. Staged changes snapshot the current value after confirmation and revert successful steps in reverse order when the previewed value is still present. The shared primitive catalogue exposes pinned option and slot schemas, reads typed HTML attributes, and resolves inherited slot properties. Separately composed Dart parts can look up their typed primitive instance in both renderers. SdkPrimitivePart resolves attributes from the nearest matching slot and supports explicit Dart overrides. Jaspr’s SdkDomPart renders slot attributes during SSR and attaches and releases browser element bindings. Jaspr’s `SdkDomObservation` discovers marked native controls within its DOM subtree. Browser tests cover accessible names, confirmation, undo, dynamic redaction and cleanup. Discovery of closed views uses app-declared reveal paths. The scoped registry can snapshot controls and run declared actions by ref or unique label. It checks availability and name ambiguity again after confirmation, expires unanswered approvals, redacts secret state and records actions with their source.

The shared `AsyncOptions` loader supports debounce, cancellation, IME composition, retained results, pagination and retry. App-managed pagination coalesces concurrent requests and skips repeated end-of-list triggers until the result count or search changes. Select, Combobox and Autocomplete can also display app-managed request status and invoke app-managed pagination. Combobox, Autocomplete and Select can bind it and retain selected labels across query pages. The autocomplete demo uses this path. Searchable Select, Combobox, Autocomplete and Command accept a results announcement formatter and announce after a 500 ms typing pause. A result can follow a loading announcement when the request finishes.

The shared popup placement and arrow logic covers logical sides, edge collision, placement inside a large anchor and available dimensions. The placement comparison matched the pinned upstream result for 10,368 geometries. Jaspr also updates its placement on changes to the visual viewport and resolves screen coordinates to CSS offsets. Chrome and Firefox fixtures cover a translated and rotated popup inside a scaled containing block. A hidden anchor requests dismissal once per disappearance and preserves the last placement when the owner vetoes it.

Both renderers expose an overlay host for imperative notifications, queued confirmations and custom entries. A registry can be shared across callers or supplied by an individual app.

## Behavior verification

| Family | Verified behavior | Open parity work |
| --- | --- | --- |
| Canvas viewport | Shared coordinate conversion, bounded zoom, fit and reveal with per-side padding. Jaspr and Flutter surfaces support pan, pinch, wheel and keyboard input. Chrome and Firefox verify offscreen scroll targets in LTR and RTL. Flutter tests cover child activation and focus reveal. | Physical trackpad and screen reader verification |
| Move and resize | Grouped move previews, snap guides, grid commits, edge and corner resizing with bounds or aspect limits, and drawing from empty space. Jaspr and Flutter tests exercise pointer release, Escape, nested handles and keyboard changes. | Physical assistive technology verification |
| Combobox and Autocomplete | Controlled disclosure and text, grouped recent options, ranked fuzzy or custom filtering, bounded navigation, IME-aware asynchronous results, multi-value caps, custom typed values, modal sheet and anchored editing, configurable outside press behavior, external HTML forms, portal targets, transition completion and Flutter validation, save and reset | Native IME verification |
| Segmented Control | Single selection, both arrow axes, disabled items, web form reset and submission, measured web indicator direction and animated Flutter indicator geometry | Indicator geometry under rotated ancestors and controlled form restoration |
| OTP Input | A single editor, Unicode NFKC and mixed-script decimal paste, selected-slot replacement, invalid input rejection, completion callbacks, web form reset and submission | Native clipboard and undo attribution, installed password-manager extension verification |
| Number Input | Locale-aware currency and percent values, typed drafts, bounds, step snapping, native editor interaction, release-time commits, external scrub handles, browser pointer-lock fallback, and Flutter form validation, save and reset | Platform-specific keyboards, real pointer-lock gestures and locale combinations |
| Toolbar | One tab stop, focusable disabled groups, RTL navigation, input caret boundaries, Flutter link activation, embedded toggle groups, disabled web fieldsets and multiline editors | Arbitrary independently mounted triggers and wrapped multiline caret movement |
| Waterfall | Time range across collapsed descendants, clipped bars, axis ticks, reveal, row and cell navigation, selection, focus repair, live data replacement, controlled selection and expansion, measured virtual rows, custom columns and time marks | Cross-browser screen reader traversal of virtual rows |
| Popover | Hover delays, cancellable dismissal, payload/result lifecycle, viewport placement, keyboard focus return, nonmodal outside interaction, pinned small-touch-screen sheet breakpoint, swipe dismissal, native modal focus return, trigger shortcut binding and detached trigger takeover with payload, placement and focus return, controlled disclosure, custom portal targets, independent anchors, arrow placement and transition completion | Responsive sheet integration across nested popups |
| Tooltip | Keyboard focus opens immediately and stays on the trigger, warm group takeover, Escape, toggle-on-press, accessible description, custom child content, detached shortcut hints, independent anchors and measured arrow offsets | Crossing adjacent tooltip groups |
| Hover Card | Delayed hover and focus, Tab from the Jaspr link into card content, dismissal, Flutter pointer travel across a gap, detached link anchors, payload takeover, link navigation callbacks and Jaspr portal targets | Nested hover layers |
| File Input | Ordered rejection reasons, size/type/count rules, cancellation, Chrome local, selector-scoped and document drop, selector-scoped paste, native form submission, keyboard removal and focus return, Flutter picker-result handling, form validation, save and reset, browser directory selection and cancellation, and Android Storage Access Framework directory traversal | Native system picker and directory provider verification on each target |
| Toast | Queue updates, visible-only countdowns, independent pause reasons, loading promise settlement, stale action handling, F6, Escape, focus return, browser timeout, inert animated exits, measured browser stack offsets, delayed pending action announcements, Flutter swipe tracking and dismissal, optional persistent placement above modal dialogs | Screen reader announcement order across platforms |
| Resizable | Constrained resizing and commits, Flutter pointer and keyboard input, Chrome keyboard resize, collapse, restore, dynamic panel sets and saved proportions | 108 upstream handle configurations and 8,748 drag positions matched. Native assistive technology remains unverified. |
| Scroll Area | Thumb and track geometry, content growth, release and resume, Chrome focus return, Flutter scroll, smooth start/end navigation, bidirectional scrolling, and jump to latest | Native scrollbar gestures and accessible output across platforms |
| Token Input | Atomic range edits, stable token IDs, escaped codec round trips, cancellable owner-controlled values and undo, Chrome clipboard paste and deletion, Flutter inline token editing, grouped history, codec and label clipboard formats, asynchronous token resolution across undo and redo, form validation and reset, multiline codec submission, configurable submit shortcuts, custom token rendering and descriptions, a placeholder, selected token state, and pointer removal with caret retention | System clipboard integration on physical devices, IME and assistive technology verification |
| Trigger Menu | Full-width and multi-character triggers, word boundaries, keyboard selection, editor focus retention, stale async result suppression, token insertion, argument suggestions and custom values, continuation and submit actions, plain text field editing, asynchronous token resolution and announcements, grouped suggestions, app-managed loading status, retained results during reload, caret-anchored placement, configurable shortcuts, awaitable opening, owner-controlled disclosure, an adapter for app-owned editors, separate textbox and combobox semantics on the web, custom Jaspr portal targets and CSS transition completion | Physical keyboard and IME verification |
| Menu | Checkbox cancellation, radio groups, disabled traversal, submenu keyboard entry and return, async duplicate suppression and stale completion handling, pointer and keyboard context triggers, collision-aware submenus, detached payload triggers, positioned and decorated content, custom item rendering, accessible panel names with opener fallback, configurable final focus, sheet drilldown and CSS exit completion with inert nested panels | Nested sheet modality on touch devices |
| Menubar | Roving triggers, open-menu switching with owner acknowledgements and vetoes, disabled triggers, keyboard traversal with focus in the open menu, and a modal presentation that keeps sibling triggers usable | Pointer travel between adjacent popups and native assistive technology |
| Navigation Menu | Disclosure and link semantics, RTL and bounded arrow movement, Escape returns focus, cancellation, modified links, nested navigation, measured and portalled Jaspr viewport with logical Tab order, shared Flutter viewport, measured Jaspr indicator, per-panel retention, mirrored decorative link icons, animated exit and completion, find-in-page reveal and native navigation callbacks | Native shared viewport layout and cross-platform link navigation verification |
| Carousel | Measured page grouping in core, fixed and variable-size pages on both renderers, cancellable navigation, rotation pause causes, Chrome keyboard paging, Flutter next and swipe, automatic regrouping on resize, free drag, roving indicator navigation, and bidirectional loop rotation on fixed and measured slides, retaining free-drag offsets across loop rotation. Hidden slides leave navigation and accessible counts, and reappear in source order | Cross-browser motion completion |
| Drawer | Snap constraints, directional keys, native modal focus return, Flutter drag, cancelable swipe, horizontal and vertical content measurement, modal thresholds, scroll-to-expand, detached outlets driven by live progress, expansion and dimming, projected release velocity, drag resistance, spring settling, native bottom-drawer CSS scroll snapping, toolbar tint restoration and opt-in edge-swipe suppression | Physical-device momentum, Safari toolbar color and edge gestures |
| Command | Ranked label and keyword matches, query restoration on Backspace, keyboard execution in Chrome and Flutter, pending and retry handling, grouped results, paginated sources, dynamic shortcut registrations and controlled query, highlight and page state, locale-aware search, localized result announcements and simulated IME commit without a text change | Device keyboard layout checks |
| Color Picker | HSV area and channel editing, hex/alpha and RGB/HSL parsing, cancelable changes and commits, Chrome swatch/keyboard/form synchronization, Flutter editable value and sliders, CSS Color 4 parsing and gamut mapping, OKLCH/HSL/sRGB editing axes, Display P3 form values and screen color sampling | Native eye-dropper dialog and assistive technology verification on supported devices |
| Image Cropper | Bounded image-space edits, eight handles, zoom, rotation, flips, actual PNG pixel export, Chrome download, Flutter controls, fixed opposing edges at constraints, frame pinch, scaled JPEG/PNG export, image-provider and native browser loading, source replacement, stale load rejection, circular selection, a thirds grid during drag, horizontal and vertical flips, continuous zoom with a release-time commit, keyboard crop and resize sliders, cancelled gestures and pointer-centered wheel zoom | Physical-device pinch verification |
| Separator | Default and vertical orientation, decorative exclusion, custom element or widget, noninteractive root, option changes on the same mount | Flutter exposes a named semantic boundary for structural separators |
| Progress and Meter | Shared bounds, clamped fill, raw and formatted values, indeterminate and completed states, named parts, multiple labels, Chrome page-language changes, accessible text, Flutter determinate and loading roles | Flutter represents meters through a labelled semantic value. Formatting uses a Dart callback for custom units. |
| Toggle | Uncontrolled and controlled presses, imperative controller, per-item and group vetoes, ordered multiple selection, disabled roving focus, keyboard interaction and custom native, link and non-button roots | Custom-group assistive technology verification |
| Label | Native association, naming and activation of custom controls, multiple labels in document order, author-supplied name precedence, target replacement and native multi-thumb slider group naming | Cross-root fixtures and native screen reader traversal |
| Checkbox and Switch | Shared change requests, optional visual indicators and thumbs, mixed group selection, read-only and disabled state, Chromium native form submission and reset, Flutter form validation and reset | Cross-browser form behavior and assistive technology verification |
| Tabs and Select | Programmatic changes rebuild both renderers, including Flutter overlay visibility. Select supports multiple values, cancellable changes, required validation, repeated web form values and form reset. Tabs support controlled selection, focusable disabled tabs, find-in-page reveal, manual and automatic keyboard activation, vertical orientation, RTL direction and bounded traversal. Dynamic tab lists repair selection, and the Jaspr indicator measures the active tab. Tab panels support per-panel retention and retain their content through exit motion. Both renderers expose decorative RTL-mirrored tab icons and custom indicators. Both Select renderers support custom rows and popup decoration, overlapping the selected row with the trigger, searchable popups, viewport collision handling and paged options on scroll or keyboard navigation, owner-controlled queries and disclosure, custom filtering, responsive bottom sheets, grouped options and stable domain-object adapters. Both Select renderers support grouped recent choices on an empty query, direct option focus and virtual focus, Page Up and Page Down, and Alt+ArrowUp to commit or close. The popup can allow, consume or block background interaction. Jaspr supports mounting the panel in a separate DOM container and choosing whether closed content stays mounted. | Physical assistive technology verification |
| Collapsible | Controlled and uncontrolled disclosure, cancellable changes, focusable disabled trigger, imperative focus, optional unmount, measured CSS exit animations, reversal, completion callbacks, Chrome and Firefox coverage of content added on close, Flutter size animation and Chromium beforematch handling | Native browser find interaction |
| Dialog | Detached triggers, shortcut activation, session-bound return values, cancellable payloads, pending close actions, retry and late completion handling, modal and nonmodal presentation, controlled and initially open sessions, CSS entrance and exit completion, Flutter route transition completion, nested parent-close handling, persistent external Jaspr controls, Flutter persistent overlays and nested document scroll locking | Physical assistive technology traversal between the dialog and external controls |
| Alert Dialog and Time Input | The pinned package also exports these variants from the Dialog and Date Input directories. Alert mode rejects outside dismissal, and ConfirmQueue serializes questions, and SdkConfirmHost presents questions submitted from descendant controls. SdkTimeInput and TimeInputController expose the time-only variant. DateInputController supports controlled values, locale-derived segment order, digits, 12/24-hour clocks and form validation in both renderers. | Renderer-specific accessibility verification |
| Field and Input groups | Named field sets with descriptions, native disabled inheritance, layout-only field groups, clear button visibility, Escape-to-clear, focus return, multiple legends and descriptions, and validity-specific error messages | Group state mirroring for arbitrary nested editors |
| Button | Pending action suppression, popup-opening actions, native submit behavior and Flutter form buttons, focus retention, delayed announcement and disabled fieldsets with first-legend exemption, custom button and link roots, input-source attribution, and confirmed agent activation through the native submit or action path | Physical assistive technology verification |
| Textarea | Enter and modifier-Enter submission, Shift and IME exceptions, native form submission, CSS content sizing, Flutter multiline editor and keyboard submit | Soft keyboards, cross-browser sizing, submit-handler composition |
| Shortcuts and text matching | Shared key matching and platform labels, named scopes, repeat and typing guards, dynamic command registration, modal-scoped shortcuts, accent-folded scoring and UTF-16 highlight ranges, ICU-derived locale folding, and matched option labels in both demos | Platform keyboard layout verification |
| Avatar | Initial and delayed fallback, hidden browser image and accessible alt, cached status and stale completion handling, Chrome source mutations, errors and removal, Flutter image replacement and decode failure | Flutter loads from an ImageProvider and exposes its semantic label when loaded |
| Radio | Cancellable controlled selection, native web forms, disabled fieldset inheritance, Flutter form validation and save, and decorative custom indicators that can stay mounted. Jaspr keeps an exiting indicator until its CSS motion completes. | Native assistive technology verification |
| Rating | Fractional fill and hover preview, one visual star for multiple keyboard-accessible score targets, Chrome form submission and deselection, Flutter left/right half taps, form validation and reset, read-only averages | Cross-browser screen-reader output |
| Calendar | IANA time zones for today, selectable months and years, locale-specific month and weekday formats, multi-month windows, unique day targets, keyboard traversal across grids, bounded month or page navigation, controlled month and selection, cancellable focus and range anchors | Custom parts and native accessibility checks |
| Accordion | Single and multiple expansion, item-level veto before the group callback, controlled state, imperative trigger focus, Chromium disclosure motion and Flutter reversal | Cross-browser find and native accessibility verification |
| Pagination | Controlled and uncontrolled pages, dynamic counts, clamping, range generation, real link targets during Chrome navigation, cancellation and semantic links in Flutter | Native Flutter navigation is delegated to the host callback |
| Slider | Owner-controlled ranges, directional stepping from off-grid values, release-time commits, localized output, native range inputs, external HTML form reset and Flutter form save/reset | Native screen reader and touch device verification |
| Tree | Stable indexed paths, controlled selection, checking and expansion, data replacement, lazy children with cancellation and retry, pending row actions, find-in-page reveals nested branches, measured virtual rows with hierarchical position and keyboard navigation | Native assistive technology verification |
| Timeline | Current event tab stop, feed paging from inside controls, ordered positions, live option changes, reorder, semantic labels and decorative parts | Flutter represents a feed using a labelled list and busy state |
| Listbox | Controlled and uncontrolled multi-selection, range and typeahead navigation, real or virtual focus, changing options, external HTML form validation and reset, Flutter form integration, grouped options and domain-object value adapters | Native screen reader traversal of grouped lists |

The Dart Select defaults to virtual option focus. Set `virtualFocus: false` for direct focus in the popup. Select, Combobox and Autocomplete default to click-through anchored panels and modal sheets. Set `modality: PopupModality.pointer` when an outside press should only dismiss the popup.

Date Picker reads localized numeric and named dates, including compact digits, omitted years, and named eras. Editors and format hints use the locale. Alt+Down opens the calendar from a date editor and puts keyboard focus on the active day. Reopening after browsing returns to the selected date, or to the starting month and its preferred available day. A controlled picker follows the date its owner accepts, including callback replacements. Hidden form fields and observed values use ISO dates. Date Picker validates uncommitted drafts, synchronizes committed dates on submission, and restores drafts on form reset. The Jaspr example supports external HTML form ownership. The Flutter adapter supports Form validation, reset and save. Both support collision-aware calendar placement, responsive bottom sheets, month and year selectors, and validated date presets.

Run the resizable comparison with `bun tool/verify_resizable.mjs /path/to/pinned/upstream`. It compares the Dart controller with the upstream TypeScript implementation, including collapsed sizes, bounds, locked handles and drag thresholds.

The cropper geometry comparison runs with `bun tool/verify_image_cropper.mjs /path/to/pinned/upstream`. It checks 2,328 initial crops, moves, resizes, zoom levels and rotations across both modes and four aspect settings.
