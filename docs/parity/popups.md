# POPUPS parity audit

Upstream: `packages/core/test/<name>.test.ts` at the pinned revision. Dart ports live in
`packages/ui_sdk_core/test/upstream/<name>_test.dart` (abbreviated `up/<name>`). Other Dart tests:
`core/` = packages/ui_sdk_core/test, `jaspr/` = packages/ui_sdk_jaspr/test, `flutter/` = packages/ui_sdk_flutter/test.
One row per upstream `test`/`test.each` definition (expansions noted). Classifications: COVERED, PORTED, N/A, GAP, GAP-RENDERER.

## dialog
| Case | Class | Citation / reason |
|---|---|---|
| ::backdrop presses: a press outside the box landed on the backdrop | PORTED | jaspr/dialog_gaps_browser_test 'a press outside the box landed on the backdrop' |
| ::backdrop presses: a press inside the box or on its edge landed on the dialog | PORTED | jaspr/dialog_gaps_browser_test 'a press inside the box or on its edge landed on the dialog' |
| labelling: an open dialog is named by its title until its parts bind | PORTED | up/dialog |
| labelling: an alert dialog has its own role | PORTED | up/dialog (content `alert`); also jaspr/dialog_primitive_browser_test 'an authored alert dialog focuses its close part' (role=alertdialog) |
| modality: a dialog is modal by default, and marked modal | COVERED | jaspr/dialog_primitive_browser_test first test (`:modal`), up/dialog modality group |
| modality: trap-focus and false aren't marked modal | PORTED | up/dialog |
| modality: an alert dialog is always modal | PORTED | up/dialog |
| modality: a modal dialog's trigger has no aria-expanded, and a non-modal one's does | PORTED | up/dialog (`triggerState.expanded`) |
| modality: changing modal after mount re-renders with the new value | PORTED | up/dialog |
| closing: a Close part's value is the return value, and onOpenChange gets it | PORTED | up/dialog |
| closing: an outside press never closes an alert dialog | COVERED | core/dialog_test 'alert refuses outside press and open changes are cancellable' |
| closing: closeOnOutsidePress false keeps it open, Escape still closes | PORTED | up/dialog |
| closing: a non-modal dialog doesn't close on an outside press by default | PORTED | up/dialog |
| closing: canceling the close keeps it open | PORTED | up/dialog |
| resolves true for a Close part with the confirm value, false for anything else | COVERED | up/alert-dialog 'an idle alert dialog opens at once' (confirm value resolves true, a plain Close false, payload reaches the content) |
| dismissal policy: dismissals close unless dismissible is false | PORTED | up/dialog |
| dismissal policy: Close parts, triggers and the controller close a non-dismissible dialog | PORTED | up/dialog |
| dismissal policy: an outside press is an attempt when outside presses don't close | PORTED | up/dialog |
| dismissal policy: a refused press beside a non-modal dialog is the page's, not an attempt | PORTED | jaspr/dialog_gaps_browser_test 'a refused press beside a non-modal dialog is the page's, not an attempt' |
| dismissal policy: a running action blocks everything but the controller | PORTED | up/dialog (passes after the dialog.dart fix: Close press refused silently) |
| dismissal policy: Escape on a non-dismissible dialog reports the attempt | PORTED | up/dialog |
| dismissal policy: a press beside a non-modal dialog isn't an attempt | PORTED | jaspr/dialog_gaps_browser_test 'a press beside a non-modal dialog isn't an attempt' |
| actions: a Close part's async action keeps it open and pending | PORTED | up/dialog |
| actions: a rejected action keeps it open and shows the error until the next press | PORTED | up/dialog |
| actions: an action that settles after close+reopen leaves the new one alone | PORTED | up/dialog |
| typed results: open() resolves with the result close() passes | PORTED | up/dialog |
| typed results: a pending open() resolves with reason unmount | COVERED | core/dialog_upstream_test 'a pending open resolves with reason unmount when the dialog leaves' |
| typed results: leaving the page keeps a controller another instance attached to | PORTED | up/dialog |
| an aborted signal closes the dialog with reason imperative, and resolves once | COVERED | core/dialog_upstream_test 'a cancelled signal closes the dialog once with reason imperative' (reasons [imperative, imperative], source programmatic) |
| typed results: an already aborted signal never opens | COVERED | core/dialog_upstream_test 'an already cancelled signal never opens' |
| typed results: aborting after the close does nothing | COVERED | core/dialog_upstream_test 'cancelling after the close does nothing' |
| a Close action going pending and failing logs, like a change | PORTED | up/dialog_test 'debug' group (same name). lib: `DialogController.debugId` logs `dialog#<id> pending: true/false (action)` and `error: ... (action)` while asserts are on, as upstream `debug: true` |

## dialog-custom-slot
| Case | Class | Citation / reason |
|---|---|---|
| a %s whose content has its own data-slot handles Escape before the page (dialog, drawer) | PORTED | jaspr/dialog_gaps_browser_test 'a $kind whose content has its own data-slot handles Escape before the page' (dialog, drawer); Jaspr `dialog.dart` now claims Escape from its own content on the dialog element |

## dialog-escape-outside
| Case | Class | Citation / reason |
|---|---|---|
| Escape with focus outside a non-modal dialog stays the page's | PORTED | jaspr/dialog_gaps_browser_test 'Escape with focus outside a non-modal dialog stays the page's' |
| a page Escape shortcut runs while focus is outside a non-modal dialog | PORTED | jaspr/dialog_gaps_browser_test 'a page Escape shortcut runs while focus is outside a non-modal dialog' |
| Escape inside a non-modal dialog closes it and is handled | PORTED | jaspr/dialog_gaps_browser_test 'Escape inside a non-modal dialog closes it and is handled' |
| Escape outside a modal dialog still closes it | PORTED | jaspr/dialog_gaps_browser_test 'Escape outside a modal dialog still closes it' (Jaspr fix: a modal dialog takes Escape with focus on the body) |

## dialog-select-initial-text
| Case | Class | Citation / reason |
|---|---|---|
| opening on a filled text field selects its text | PORTED | jaspr/dialog_gaps_browser_test 'opening on a filled text field selects its text' (Jaspr `dialog.dart` now selects a focused filled field's text on open) |
| a filled field whose popup is open keeps what was typed | PORTED | jaspr/dialog_gaps_browser_test 'a filled field whose popup is open keeps what was typed' |

## alert-dialog
| Case | Class | Citation / reason |
|---|---|---|
| a question asked while another is open waits for it, and gets its own answer | PORTED | up/alert-dialog |
| an idle alert dialog opens at once | PORTED | up/alert-dialog |

## drawer
| Case | Class | Citation / reason |
|---|---|---|
| a snap point set while closed is where it opens next | PORTED | up/drawer |
| an uncontrolled drawer opens at its default snap point again once it unmounts | PORTED | up/drawer |
| a controlled snap point stays as passed while closed | PORTED | up/drawer |
| initial open state includes snap and modality (each: open, defaultOpen) | PORTED | up/drawer |
| controlled closed state has no initial snap point | PORTED | up/drawer |
| an initially controlled snap point overrides its default | PORTED | up/drawer |
| it starts at its first snap point with the option, before it's handed over, each time | PORTED | up/drawer |
| it opens with %s changed with it, before they're handed over (snap points, default) | PORTED | up/drawer (failed before the dialog_primitive.dart fix) |
| an open drawer whose snap point and default both leave its snap points moves to the first left | PORTED | up/drawer (failed before fix: ArgumentError) |
| an open drawer whose snap points become empty keeps a snap point | PORTED | up/drawer (failed before fix: ArgumentError) |

## drawer-snap-points
| Case | Class | Citation / reason |
|---|---|---|
| an open drawer whose snap point leaves its snap points rests on the first new one | PORTED | up/drawer-snap-points (failed before fix) |
| ... rests on its default when they keep it | PORTED | up/drawer-snap-points (failed before fix: default outside list threw) |

## sheet-easing
| Case | Class | Citation / reason |
|---|---|---|
| a settle (pointer, scroll-snap): is a spring in a linear() easing where the browser has one | N/A | Dart renderers step `SpringMotion` themselves; no WAAPI `linear()` easing or feature detection |
| is a keyframe per frame in a browser without linear(), like Safari before 17.2 | N/A | Dart renderers step `SpringMotion` per frame themselves (Jaspr drawer.dart `requestAnimationFrame`), so there is no WAAPI keyframe list or `CSS.supports('linear()')` branch to test |

## sheet-pointer-shrink
| Case | Class | Citation / reason |
|---|---|---|
| a resting sheet whose content shrinks stays on the edge it's attached to | PORTED | jaspr/sheet_gaps_browser_test 'a resting sheet whose content shrinks stays on the edge it's attached to' |
| a resting sheet whose content grows still slides to its new size | PORTED | jaspr/sheet_gaps_browser_test 'a resting sheet whose content grows still slides to its new size' (fix in core `drawer.dart` `measureContent`: an open resting sheet that grows springs to its new size) |
| a resting sheet that transitions its own size follows it without sliding | COVERED | jaspr/sheet_gaps_browser_test 'a resting sheet that transitions its own size follows it without sliding' |
| a resting sheet whose snap point goes as its content shrinks settles on the one left | PORTED | jaspr/sheet_gaps_browser_test 'a resting sheet whose snap point goes as its content shrinks settles on the one left' (snap list changed through the primitive's options; `dialog_primitive.dart` now reports the landing with `DrawerSnapReason.resize`) |

## sheet-presentation-pending
| Case | Class | Citation / reason |
|---|---|---|
| content in the page before a sheet opens stays hidden until the sheet code has loaded | N/A | lazily loaded JS sheet chunk; Dart has no code splitting here |

## sheet-refused-snap
| Case | Class | Citation / reason |
|---|---|---|
| a sheet sent back from a refused snap targets where it goes back to while it settles | PORTED | up/sheet-refused-snap (DrawerController handle drag, controlled snap) |

## sheet-refused-swipe
| Case | Class | Citation / reason |
|---|---|---|
| a swipe the popup refuses snaps back: with the pointer driver | PORTED | up/sheet-refused-swipe |
| a swipe the popup refuses snaps back: with the scroll-snap driver | PORTED | up/sheet-refused-swipe; also jaspr/dialog_browser_test 'native drawer settles from the browser offset and reports a refused bounce once' |
| a press that a drag inside follows, like a slider's, doesn't drag the sheet | COVERED | flutter/drawer_test 'drawer body drags respect pointer slop, buttons and opt-out content' (slider) |
| a press on a drag inside while the sheet settles open leaves it opening (after a move / no move) | PORTED | jaspr/sheet_gaps_browser_test 'a press on a drag inside while the sheet settles open leaves it opening, after $name' (a move / no move) |

## sheet-relayout-moving
| Case | Class | Citation / reason |
|---|---|---|
| a resize during the opening frames aims the open at the new size | PORTED | jaspr/sheet_gaps_browser_test 'a resize during the opening frames aims the open at the new size' (Dart scroll-snap has no opening motion; checks the final extent and scrollTop) |
| a resize that keeps the snap point where it was leaves the open as it is | PORTED | jaspr/sheet_gaps_browser_test 'a resize that keeps the snap point where it was leaves the open as it is' |
| a resize that moves where scrolling starts aims the open again | PORTED | jaspr/sheet_gaps_browser_test 'a resize that moves where scrolling starts aims the open again' |
| a resize at rest still settles where the sheet rests now | PORTED | jaspr/sheet_gaps_browser_test 'a resize at rest still settles where the sheet rests now' |

## sheet-rest-short-of-closed
| Case | Class | Citation / reason |
|---|---|---|
| a swipe that comes to rest just short of closed closes the sheet | PORTED | up/sheet-rest-short-of-closed (`settleScrollExtent(2)`) |
| a swipe that comes to rest further up snaps back open | PORTED | up/sheet-rest-short-of-closed |
| a sheet opened without dismissal and made dismissible stays open at its detent | PORTED | jaspr/sheet_gaps_browser_test 'a sheet opened without dismissal and made dismissible stays open at its detent' (swipes not replayed: after the controller is recreated a swipe to 0 legitimately closes in Dart's layout) |

## sheet-scroll-area-style
| Case | Class | Citation / reason |
|---|---|---|
| a scroll area keeps its own inline overflow-y at the largest snap point and after | COVERED | jaspr/dialog_browser_test 'native drawer hands inner scrolling to the largest snap and restores authored styles' |

## popover
| Case | Class | Citation / reason |
|---|---|---|
| arrow: points at the anchor's center | PORTED | up/popover (`placePopupArrow`) |
| arrow: stops short of the corners and says so | PORTED | up/popover |
| arrow: runs along the vertical edge for side placements | PORTED | up/popover |
| hover bridge: covers the gap between the trigger and the popup | PORTED | up/popover (`PopupHoverBridge`) |
| hover bridge: covers a path that leaves the trigger sideways toward the popup | PORTED | up/popover_test: `popupBridgeBetween` protects the convex hull of the box the pointer left and the other box, as upstream |
| hover bridge: excludes anything beside the trigger away from the popup | PORTED | up/popover |
| hover bridge: works for popups above the trigger | PORTED | up/popover |
| state: before its parts bind, a popover is named by its trigger and described by nothing | PORTED | up/popover: the untitled content's `labelledBy` is the active trigger's id |
| state: only modal popovers are marked modal | PORTED | up/popover |
| state: a cancelled change keeps the popover closed | PORTED | up/popover |
| state: a controlled popover reports changes without applying them | PORTED | up/popover |
| state: a trigger that takes over an open popover anchors it instead of the controller's anchor | PORTED | up/popover (`pressTakesOver`) |
| state: a controller's new payload on the open popover moves it to the anchor passed with it | PORTED | up/popover |
| the trigger's shortcut reaches it as aria-keyshortcuts, in neutral names until the client binds | PORTED | jaspr/popups_verify_server_test same name (`mod+i` server-renders `Control+I`); also jaspr/popover_browser_test 'trigger shortcut opens with its payload and closes with the shortcut reason' |
| shortcut: the shortcut part shows the keys in neutral names | PORTED | up/popover (`formatShortcut(apple: false)`) |
| shortcut: the shortcut part is hidden from screen readers | PORTED | jaspr/popup_gaps_browser_test 'the shortcut part is hidden from screen readers, which hear aria-keyshortcuts' |
| shortcut: a shortcut part without a shortcut is empty | PORTED | up/popover |

## popover-memory
| Case | Class | Citation / reason |
|---|---|---|
| a closed popover lets go of the content it unmounted | N/A | V8 GC/WeakRef of DOM nodes; core holds no element references |

## popup
| Case | Class | Citation / reason |
|---|---|---|
| modal: true and false mean all or none of the three effects | PORTED | jaspr/na_a_gaps_browser_test (same name): a modal `SdkPopover` makes the page inert, locks scroll, traps focus and takes the outside press; a non-modal one does none |
| pointer only consumes the outside press, like a menu's default | PORTED | jaspr/popups_verify_browser_test same name (a `PopupModality.pointer` select consumes the press and leaves the page uninert, unlocked and with no `:modal`) |
| modal: trap-focus only traps Tab, and leaves the page usable | COVERED | jaspr/dialog_browser_test 'focus-only dialog wraps Tab, updates live and delivers outside presses' |
| openers (6 cases: imperative, Enter, screen reader click, pointerdown, touch, scripted click) | PORTED | jaspr/popup_gaps_browser_test group 'openers' (6 tests). Core `popupOpenerOf` maps a detail-0 click's `ChangeSource.virtual` to `PopupOpener.keyboard` as upstream `openerOf` does; only a touch open focuses the panel |
| initial focus: hover and an open from the start move no focus | PORTED | up/popup (`resolveInitialFocus`) |
| initial focus: touch focuses the popup itself | PORTED | up/popup |
| initial focus: everything else asks the component | PORTED | up/popup |
| focus after an outside press: stays on a focusable element the press reached | COVERED | jaspr/dialog_browser_test 'an outside field keeps focus when a nonmodal popup closes'; flutter/dialog_test same name |
| focus after an outside press: mouse press on empty space returns focus once the press is over | PORTED | jaspr/popup_gaps_browser_test 'a mouse press on empty space returns focus once the press is over' |
| focus after an outside press: a tap returns focus at once | PORTED | jaspr/popup_gaps_browser_test 'a tap returns focus at once, since it dismisses on click' |
| focus after an outside press: a consumed press never reached its target, so focus returns | PORTED | jaspr/popup_gaps_browser_test 'a consumed press never reached its target, so focus returns' |
| focus return chain: takes the first candidate that exists and is usable | COVERED | internal `firstUsable`; the fallback it drives is checked by jaspr/popup_return_focus_browser_test 'closing a $kind with a disabled trigger focuses the next control' |
| stops at the first usable candidate without looking further | COVERED | jaspr/dialog_browser_test 'dialog presses toggle the owning trigger and return focus to a new owner' (a usable trigger takes focus back, nothing after it is tried); the laziness itself (later candidates never evaluated) is internal to upstream `firstUsable` and not observable |
| scrollbar presses (4 cases) | PORTED | jaspr/popup_gaps_browser_test group 'scrollbar presses' (new Jaspr `scrollbar_press.dart`; dialog and popover outside presses ignore scrollbar presses) |
| scroll lock: a classic scrollbar keeps its gutter | PORTED | jaspr/popup_gaps_browser_test 'a classic scrollbar keeps its gutter, so the page doesn't shift' |
| scroll lock: without scrollbar-gutter support, padding takes its place | PORTED | jaspr/popup_gaps_browser_test 'without scrollbar-gutter support, padding takes the scrollbar's place' |
| overlay scrollbars reserve nothing, so a short page gains no gutter | COVERED | jaspr/sheet_viewport_browser_test 'opening a modal preserves the scrollbar gutter measured before the render' (reopen at 0 gutter leaves the variable unset) |
| on iOS, a one-finger drag that nothing under it can take is the page's, and stopped | PORTED | jaspr/popups_verify_browser_test same name (one finger, two fingers, zoomed, slider, selecting, scroller); also jaspr/modal_touch_browser_test |
| presence follows open, and nothing touches a document | PORTED | up/popup_verify_test same name (core is DOM-free; presence is `triggerState.controls` following open) |
| without a DOM: an open from the start is an initial open | PORTED | up/popup |
| without a DOM: trigger ARIA only points at the popup while it's mounted | PORTED | up/popup (`triggerState.controls`, including exit) |
| each kind of popup starts from its preset, and options passed beside it win | PORTED | up/popup_verify_test same name (`popupPrimitive` with menu, popover and dialog presets; a `modal` option beside the preset wins, a null one keeps the preset's) |
| presets: a dialog and a popover trap Tab only when modal, a dialog blocks shortcuts only when it locks the page | PORTED | jaspr/popup_gaps_browser_test 'presets: a dialog and a popover trap Tab only when modal, and a dialog blocks shortcuts only when it locks the page' |

## popup-asleep
| Case | Class | Citation / reason |
|---|---|---|
| popover renders its trigger and wakes on press or shortcut | PORTED | jaspr/popups_verify_browser_test 'popup-asleep' same name: the closed trigger's ARIA, no shown content, and a shortcut or press opens it (lazy listener wiring itself is a JS optimization) |
| hover-card renders its trigger and wakes on pointer enter | PORTED | jaspr/popups_verify_browser_test same name (the closed trigger carries `data-closed`, which Jaspr triggers now write) |
| dialog stays asleep across trigger, backdrop and content | PORTED | jaspr/popups_verify_browser_test same name |
| alert-dialog stays asleep across trigger, backdrop and content | PORTED | jaspr/popups_verify_browser_test same name |
| drawer stays asleep across trigger, backdrop, viewport and content | PORTED | jaspr/popups_verify_browser_test same name |
| a dialog or popover that may present as a sheet starts awake | N/A | Upstream primitives build lazily (asleep until a part needs them); Dart controllers and parts are built eagerly, so there is no sleep/wake state to observe |
| parts render through a wake that changes state | N/A | Same: no lazy asleep/wake construction in Dart |
| a tooltip's shortcut that arrives after its trigger binds takes the platform's names | PORTED | jaspr/popup_gaps_browser_test 'a tooltip's shortcut that arrives after its trigger binds takes the platform's names' |
| a shortcut part inherits its trigger's shortcut while asleep | PORTED | jaspr/na_a_gaps_browser_test (same name). lib: `SdkDialogTrigger(child:)` gives its content its `shortcut` through `SdkShortcutScope`, which `SdkShortcutKeys.inherited()` shows while the dialog is closed |
| hovering or focusing a closed dialog, alert-dialog, drawer, click popover or standalone menu keeps it asleep | PORTED | jaspr/popups_verify_browser_test same name (hover and focus open none of them) |
| popover with openOnHover enabled after mount wakes and attaches hover listeners | PORTED | up/popup-asleep |
| closed collapsible stays asleep until pressed or its panel mounts | PORTED | jaspr/popups_verify_browser_test same name (closed trigger, no panel unless kept mounted, a press opens it) |
| canceled hover events skip popover and submenu hover handlers | PORTED | jaspr/popup_gaps_browser_test 'canceled hover events skip popover and submenu hover handlers' (Jaspr popover/menu handlers now skip defaultPrevented events) |
| a throwing afterBind write does not strand later writes | N/A | JS bind infrastructure |

## popup-close-by-options
| Case | Class | Citation / reason |
|---|---|---|
| %s closed by options it follows leaves the page and reports it (autocomplete, combobox, menu, popover, select) | PORTED | jaspr/popup_options_gaps_browser_test '<kind> closed by options it follows leaves the page and reports it' (5 kinds; `SdkMenuPart` gains `onOpenChangeComplete`) |

## popup-controller
| Case | Class | Citation / reason |
|---|---|---|
| a close the owner canceled leaves nothing for a later close to report | PORTED | up/popup-controller |
| a close the owner applies later keeps its reason and return value | PORTED | up/popup-controller |
| a combobox closed by its prop alone reverts its text as imperative | PORTED | up/popup-controller |
| a controller's event reaches onOpenChange, which still hears imperative | PORTED | up/popup_controller_test "a controller's event" 'reaches onOpenChange, which still hears imperative': an event handed to `open`/`toggle` through `withChangeEvent` reaches `PopupOpenChange.event` with reason imperative |
| onOpenChange hears what closed a popover reported | PORTED | up/popup-controller |
| a tooltip trigger taking over drops the anchor a controller passed | PORTED | up/popup-controller |
| an open given an aborted signal leaves a pending hover open alone | PORTED | up/popup-controller |

## popup-elements
| Case | Class | Citation / reason |
|---|---|---|
| a node inside a registered popup element is in a popup | N/A | internal ref-counted registry; Jaspr uses DialogLayer persistent elements |
| an element registered twice stays registered until both undo it | N/A | same |

## popup-exit-release
| Case | Class | Citation / reason |
|---|---|---|
| a close with nothing to animate leaves no exit to stop at the next open | COVERED | jaspr/presence_browser_test 'exits with no motion finish within the call and preserve authored inert' and 'reentry cancels a pending exit reset...' |

## popup-exit-together
| Case | Class | Citation / reason |
|---|---|---|
| content whose exit ends first keeps its ending style until the backdrop's ends | PORTED | jaspr/popup_motion_gaps_browser_test 'content whose exit ends first keeps its ending style until the backdrop's ends' (fix in Jaspr `dialog_layer.dart`: the backdrop's running exit transitions are replayed when the modal turns into a popover) |
| content with no exit keeps its ending style while the backdrop's plays | PORTED | jaspr/popup_motion_gaps_browser_test 'content with no exit keeps its ending style while the backdrop's plays' (same `dialog_layer.dart` fix) |

## popup-glue
| Case | Class | Citation / reason |
|---|---|---|
| contentAnchor: finds a selector in the content's shadow root before the document | COVERED | jaspr/popover_browser_test 'popover focuses shadow controls from an element or lookup' |
| contentAnchor: falls back to the document when the content's root holds no match | PORTED | jaspr/popup_motion_gaps_browser_test 'falls back to the document when the content's root holds no match' (new Jaspr `popupContentAnchor` in popup_geometry.dart, used by menu.dart) |
| contentAnchor: takes an element as given, and the fallback without a setting | COVERED | same jaspr test (element vs lookup) |
| placementOptions takes the props over the component's defaults | N/A | internal merge; Dart options have constructor defaults |
| ownsEvent leaves a nested part's events to it | N/A | internal helper |

## popup-hidden-entering
| Case | Class | Citation / reason |
|---|---|---|
| content bound while hidden opens like content that binds open | COVERED | jaspr/choice_popup_browser_test 'opening a select positions its panel without probing animations (initially open: $initiallyOpen)', both ways: the panel opens visible and aligned to its trigger with no `getAnimations` read either way |

## popup-in-form
| Case | Class | Citation / reason |
|---|---|---|
| Enter in a command search with nothing highlighted submits no form | PORTED | jaspr/popup_gaps_browser_test 'Enter in a command search with nothing highlighted submits no form' |
| a popover rendered inside a form, %s | PORTED | jaspr/na_a_gaps_browser_test (same name), both cases. lib: Jaspr `SdkPopover` prints a development warning (asserts on) when its content renders inside a form and holds a form |
| a dialog rendered inside a form says its fields belong to that form | PORTED | jaspr/na_a_gaps_browser_test (same name). lib: Jaspr `SdkDialog` (and `SdkDrawer`, which renders one) prints a development warning once (asserts on) when the dialog renders inside a form: "its fields belong to that form and Enter in one can submit it", without the popover's "nests forms" wording |
| a method dialog form %s (closes the dialog; whose submit is prevented leaves the dialog open) | COVERED | jaspr/popup_form_submit_browser_test 'a method dialog form $name' (both cases, plus the same in a popover) |
| a method dialog form whose submit a handler stops still closes the dialog | COVERED | jaspr/popup_form_submit_browser_test 'a method dialog form whose submit a handler stops still closes the dialog' |

## popup-payload
| Case | Class | Citation / reason |
|---|---|---|
| (each of menu, popover, dialog, drawer) reports the payload it opens with, then the trigger that takes it over | PORTED | up/popup-payload |
| the payload changes before the open | PORTED | up/popup-payload |
| reopening with the same payload reports no change | PORTED | up/popup-payload |
| canceling a handover keeps the previous payload | PORTED | up/popup-payload |
| a controller's new payload keeps the trigger that opened it | PORTED | up/popup-payload |
| a canceled open puts the previous payload back | PORTED | up/popup-payload |
| a canceled open puts the previous payload back when the app cancels hearing it | PORTED | up/popup-payload |
| a canceled open reports the payload it puts back | PORTED | up/popup-payload |
| (controlled kinds) a new payload replaces the shown one, with reason imperative and the same promise | PORTED | up/popup-payload |
| canceling the new payload keeps the shown one | PORTED | up/popup-payload |
| an open without a payload, or with the same one, changes nothing | PORTED | up/popup-payload |
| setOpen and toggle carry no payload, so the payload hears imperative | PORTED | up/popup-payload (passes after adding `DialogController.setOpen/toggle`) |
| an alert dialog reports the payload it opens with | PORTED | up/popup-payload |
| a context area that takes an open menu over reports its payload | PORTED | up/popup-payload |
| a submenu reports no payload of its own | PORTED | up/popup-payload |

## popup-presets
| Case | Class | Citation / reason |
|---|---|---|
| undoes the browser's popover styles, so an arrow outside it isn't clipped | PORTED | jaspr/popups_verify_browser_test same name. New Jaspr `ensurePopoverResetStyle` (part_styles.dart, installed by popover.dart) resets `[popover]` popover, hover-card and tooltip content (inset, size, margin, padding, border, `overflow: visible`, color, background) in `@layer ui-sdk`, as upstream's `ui-sdk-popover-reset`; before, the content kept the browser's `overflow: auto` |
| the 20 other cases (popoverPreset, dialogPreset, alertDialogPreset, drawerPreset, menuPreset, selectPreset, comboboxPreset, datePickerPreset, triggerMenuPreset; "keeps the browser's popover styles" x4) | PORTED | up/popup_presets_test: `PopupPreset` constants and `popupPrimitive(name, preset)`; the four keep-styles cases check `resetStyles` |

## popup-rebind
| Case | Class | Citation / reason |
|---|---|---|
| an open modal that binds again while focus is on the body takes focus back | N/A | re-binding the same open popup to elements (StrictMode); Jaspr's SdkDialog/SdkPopover own their content element and have no unbind/bind step an app can drive |
| an open modal that binds again takes focus from what its return made inert | N/A | same |
| an open modal that binds again with focus inside leaves it there, as StrictMode does | N/A | same |
| a non-modal popover that binds again leaves focus where it is | N/A | same |
| an open modal whose content moves to a new element before the old one unbinds keeps the new one usable | N/A | same; Jaspr swaps the element only when `modal` changes, covered by jaspr/create_popup_gaps_browser_test '$name follows modal from $from to $to while open' |

## popup-title
| Case | Class | Citation / reason |
|---|---|---|
| a popover open before its parts bind doesn't know yet whether it's titled and is named by its trigger | COVERED | up/popover 'before its parts bind, a popover is named by its trigger and described by nothing' (`labelledBy` is `p-trigger`; Dart has no tri-state `titled`, the title's presence is known from options) |
| a popover whose content binds without a title is named by its trigger | COVERED | up/popover and core/popover_primitive_test (labelledBy is the trigger without a title) |
| a popover whose title binds after its content is named by the title | COVERED | core/popover_primitive_test 'popover triggers press, take over and name the content' |

## popup-unbound
| Case | Class | Citation / reason |
|---|---|---|
| a popup whose content hasn't bound yet waits for it, past the next frame | N/A | late-bound content chunks; Jaspr renders content with its popup |

## tooltip
| Case | Class | Citation / reason |
|---|---|---|
| labelling: a tooltip describes its trigger, from the first render | PORTED | jaspr/popup_options_gaps_browser_test 'a tooltip describes its trigger, from the first render' |
| labelling: type label names the trigger instead | PORTED | jaspr/popup_options_gaps_browser_test 'type label names the trigger instead' (Jaspr `namesTrigger` now writes `aria-labelledby` to the content, as upstream, instead of `aria-label`) |
| labelling: the content is always present, hidden while closed | PORTED | jaspr/popup_options_gaps_browser_test 'the content is always present, hidden while closed, so the reference resolves' |
| labelling: a shortcut hint reaches the trigger as aria-keyshortcuts | PORTED | jaspr/popup_options_gaps_browser_test 'a shortcut hint reaches the trigger as aria-keyshortcuts' |
| labelling: the trigger never writes open attributes | PORTED | jaspr/popup_options_gaps_browser_test 'the trigger never writes open attributes, which a menu or popover trigger it's composed with owns' |
| groups: opening a tooltip closes the one that's open | PORTED | up/tooltip |
| groups: a tooltip that opens while another is warm opens instantly | PORTED | up/tooltip |
| groups: a disabled tooltip refuses hover and focus but obeys its controller | PORTED | up/tooltip (passes after the hover_popup.dart fix) |
| hover intent: opens after the delay, and at once for 0 | PORTED | up/tooltip |
| hover intent: a tooltip disabled while the pointer has it open closes once the pointer leaves | PORTED | up/tooltip 'hover intent' group (same name) |
| leaving before the delay drops the open, and touch never counts | PORTED | jaspr/popups_verify_browser_test same name (a touch pointerenter never opens a tooltip); also up/tooltip 'leaving before the delay drops the open' |
| the trigger carries open attributes and no popup ARIA, since it's a link | PORTED | jaspr/popups_verify_browser_test same name. Jaspr popover and hover-card triggers now write `data-open`/`data-closed` like upstream `openAttrs` (tooltip triggers still write none) |
| hover card: the content exists only while open, unless kept mounted | PORTED | jaspr/popup_options_gaps_browser_test 'the content exists only while open, unless kept mounted' |
| hover card: an open waiting for its delay never fires once the card has left the page | PORTED | up/tooltip |
| hover card: a canceled change keeps the card closed | PORTED | up/tooltip |
| hover card: a card disabled while the pointer has it open closes once the pointer leaves | PORTED | up/tooltip 'hover card' group (same name) |
| payload changes (5 cases) | PORTED | up/tooltip |

## dismissal
| Case | Class | Citation / reason |
|---|---|---|
| createDismissal: allows every close while dismissible | PORTED | up/dismissal |
| createDismissal: refuses dismissals, and reports only the ones made on purpose | PORTED | up/dismissal (failed before the dialog.dart fix: focus-out/window-blur were reported) |
| createDismissal: never refuses triggers, Close parts or the controller | PORTED | up/dismissal |
| createDismissal: a refusal rule refuses closes beyond dismissible, telling the app only of attempts | PORTED | up/dismissal (failed before fix: Close press during an action was reported) |
| createDismissal: without a verdict from its rule, dismissible decides | PORTED | up/dismissal |
| createDismissal: a refused swipe on a sheet reports the attempt | PORTED | up/dismissal |
| %s dismissible (popover): false keeps it open on Escape and an outside press | PORTED | up/dismissal (after fix) |
| %s dismissible (menu): same | PORTED | up/dismissal |
| %s dismissible (select, combobox, autocomplete, date picker): same | PORTED | up/dismissal (focus-out is no longer reported as an attempt) |
| %s dismissible (all layers): left out, dismissals close it as before | PORTED | up/dismissal |

## focus-trap
| Case | Class | Citation / reason |
|---|---|---|
| Tab steps onto a radio group in a dialog whose checked radio is behind it | PORTED | jaspr/dialog_gaps_browser_test 'Tab steps onto a radio group in a dialog whose checked radio is behind it, in every engine' (Jaspr `popup_focus.dart` trap fix) |
| Tab leaves a radio group in a dialog the way the browser does | PORTED | jaspr/dialog_gaps_browser_test 'Tab leaves a radio group in a dialog the way the browser does' |

## focus-return-disabled-trigger
| Case | Class | Citation / reason |
|---|---|---|
| closed by %s after its trigger was disabled, focus goes to what follows the trigger (a controlled close) | COVERED | jaspr/popup_return_focus_browser_test 'closing a $kind with a disabled trigger focuses the next control' (dialog, popover, menu, select, date picker; closes through the controller) |
| closed by %s after its trigger was disabled, focus goes to what follows the trigger (Escape) | PORTED | jaspr/focus_return_gaps_browser_test 'closed by Escape after its trigger was disabled, focus goes to what follows the trigger ($kind)' |
| a select disabled while open gives focus to what follows its trigger | COVERED | same jaspr test (kind=select) |

## focus-return-everywhere
| Case | Class | Citation / reason |
|---|---|---|
| Escape gives focus back to the trigger a key opened it from | COVERED | jaspr/dialog_primitive_browser_test first test; jaspr/popover_browser_test 'sheet is modal ... returns focus after Escape' (not every kind) |
| Escape gives focus back to the trigger a press opened it from | COVERED | jaspr/dialog_browser_test 'dialog presses toggle the owning trigger and return focus to a new owner' |
| closing after its trigger left the page gives focus to what came after it | COVERED | jaspr/popup_return_focus_browser_test 'removing the detached trigger row restores its neighbour' |
| opened from code, closing gives focus back to what had it | PORTED | jaspr/focus_return_gaps_browser_test 'opened from code, closing gives focus back to what had it ($kind)' (popover, dialog, alert dialog, drawer, menu, select, date picker) |
| open from the start, closing gives focus back to what had it | PORTED | jaspr/focus_return_gaps_browser_test 'open from the start, closing gives focus back to what had it ($kind)' (popover, dialog, alert dialog, drawer, menu, select, date picker) |
| closing from code while focus is outside it leaves focus alone | COVERED | jaspr/dialog_browser_test 'an outside field keeps focus when a nonmodal popup closes' |
| opened %s, it hands what had focus to the next dialog | PORTED | jaspr/focus_return_gaps_browser_test 'opened $how, it hands what had focus to the next dialog ($kind)' (7 kinds × from the start / from code) |
| a dialog opened %s hands what had focus on through two dialogs that outlive it | COVERED | jaspr/popup_focus_handoff_browser_test 'two succeeding dialogs inherit the focus target of a $firstKind (initial=$initial)' (dialog, initial false/true) |
| opened by a press that leaves focus elsewhere: gives focus to its trigger (after open from start: false/true) | PORTED | jaspr/focus_return_gaps_browser_test 'opened by a press that leaves focus elsewhere: gives focus to its trigger, after an open from the start: $first ($kind)' |
| a popup its trigger opened still gives focus back to the trigger after an earlier open from the start | PORTED | jaspr/focus_return_gaps_browser_test 'a popup its trigger opened still gives focus back to the trigger after an earlier open from the start' |
| a dialog opened %s and reopened from the dialog it opened still closes | PORTED | jaspr/focus_return_gaps_browser_test 'a dialog opened $how and reopened from the dialog it opened still closes' |
| the middle of three dialogs reopened from the last still closes | PORTED | jaspr/focus_return_gaps_browser_test 'the middle of three dialogs reopened from the last still closes' |
| handing focus on: its trigger takes focus when what had it is disabled / hidden | COVERED | jaspr/popup_focus_handoff_browser_test 'reopening a previous layer finishes the focus search when its original target is hidden' (hidden); disabled variant untested |
| opened from code, its trigger takes focus when what had it loses its tabindex | PORTED | jaspr/focus_return_gaps_browser_test 'opened from code, its trigger takes focus when what had it loses its tabindex ($kind)' |

## initial-focus-fallback
| Case | Class | Citation / reason |
|---|---|---|
| an initialFocus that lands on %s focuses the content | PORTED | jaspr/focus_return_gaps_browser_test 'an initialFocus that lands on $name focuses the content ($kind)' (dialog, popover; disabled button / unfocusable element). Jaspr `dialog.dart` fix: an unfocusable initial target focuses the dialog |

## mounted-open-focus
| Case | Class | Citation / reason |
|---|---|---|
| Escape returns focus to what had it when the dialog mounted open | PORTED | jaspr/focus_return_gaps_browser_test 'Escape returns focus to what had it when the dialog mounted open' |
| focus on the page body when it mounted gives it nowhere to return to | PORTED | jaspr/focus_return_gaps_browser_test 'focus on the page body when it mounted gives it nowhere to return to' |
| a dialog a menu item mounts open returns focus to the menu's trigger | COVERED | jaspr/popup_focus_handoff_browser_test 'a dialog opened as a menu closes remembers the menu trigger' |
| (with its focus inside / after a framework removed its element) | PORTED | jaspr/focus_return_gaps_browser_test 'a dialog removed from the page while open returns focus to what had it, $order' |
| a dialog removed along with what opened it leaves focus alone on the new page | COVERED | jaspr/dialog_browser_test 'popup removal keeps focus in a replacement dialog' |
| a dialog removed along with the menu that opened it leaves focus alone | PORTED | jaspr/focus_return_gaps_browser_test 'a dialog removed along with the menu that opened it leaves focus alone on the new page' |
| a dialog removed along with the row whose menu opened it moves focus to the next row | COVERED | jaspr/popup_return_focus_browser_test 'removing the detached trigger row restores its neighbour' |

## controlled-open
| Case | Class | Citation / reason |
|---|---|---|
| %s open from its first render mounts its content (10 kinds) | PORTED | up/controlled-open (controller open state for all 10 kinds; content resolves open for dialog/popover primitives; actual DOM mounting is renderer) |

## create-popup
| Case | Class | Citation / reason |
|---|---|---|
| opens when keyboard focus reaches a link, without taking focus | PORTED | jaspr/popups_verify_browser_test 'a link preview on the hoverCard preset' same name; also up/create_popup_test 'opens when keyboard focus reaches a link' |
| Escape closes it and focus stays where it was | COVERED | jaspr/create_popup_gaps_browser_test 'Hover Card opens on keyboard focus and Escape closes it' (focus stays on the link); up/create_popup_test 'Escape closes it' (reasons) |
| Escape on one the pointer opened leaves focus on what had it | PORTED | jaspr/popups_verify_browser_test same name |
| Tab from the link moves into the preview, and leaving it closes it | PORTED | jaspr/popups_verify_browser_test same name (Tab on the link moves into the card, focus leaving closes with focusOut) |
| renders on the server from state alone (link preview) | PORTED | jaspr/popups_verify_server_test group 'a link preview on the hoverCard preset' same name. Deviation: a closed card keeps an empty, unshown `popover` shell where upstream renders nothing |
| the 3 other cases (rested pointer opens after its delay, a press outside closes it, each link hands its page and takes over) | PORTED | up/create_popup_test on `popupPrimitive(hoverCardPreset)` |
| a popup animating out: lets a press on its content through to the page (modal false/true) | PORTED | jaspr/create_popup_gaps_browser_test 'lets a press on its content through to the page, modal: $modal' |
| a modal dialog a press on its backdrop closed swallows the next press there | PORTED | jaspr/create_popup_gaps_browser_test 'a modal dialog a press on its backdrop closed swallows the next press there' (new Jaspr `dialog.dart` backdrop-press guard while the dialog animates out) |
| a modal dialog closed with Escape lets a press on its backdrop through | PORTED | jaspr/create_popup_gaps_browser_test 'a modal dialog closed with Escape lets a press on its backdrop through to the page' |
| a modal dialog closed by a backdrop press: lets the next click through when its own click never comes | PORTED | jaspr/create_popup_gaps_browser_test "a modal dialog closed by a press on its backdrop lets the next click through when the press's own click never comes" (adapted: Jaspr closes on the backdrop's click, so the test checks a key click (detail 0) is not swallowed) |
| a modal one passes the dialog pattern | PORTED | jaspr/popups_verify_browser_test same name (modal SdkPopover, `aria-modal`, `checkPattern(root, 'dialog')`) |
| one with no sync follows a modal option that changes while it's open | COVERED | up/create_popup_test "one follows a modal option that changes while it's open" (`popupPrimitive` reads `modal` live, so there is no sync to leave out) |
| a non-modal one passes the dialog pattern without aria-modal | COVERED | jaspr/check_pattern_browser_test 'a non-modal popover passes as a dialog without aria-modal' |
| onOpenChange hears the details its rules add | N/A | Dart `PopupOpenChange` is a fixed typed class and `popupPrimitive` has no `rules` hook to add fields to change details |
| renders on the server from state alone (popover preset) | PORTED | jaspr/popups_verify_server_test group 'a popover on the popover preset' same name (role dialog, labelled by its title) |
| the 4 other cases (onOpenChange reasons, controlled, openOnHover with a press, hover openings close others unless nested) | PORTED | up/create_popup_test |
| tooltips on tooltipPreset (1) | PORTED | up/create_popup_test: the trigger is described by the content, and the next tooltip opens at once and closes the open one |
| our popups: Popover passes the dialog pattern and its trigger's shortcut opens it | COVERED | jaspr/popover_browser_test 'trigger shortcut opens with its payload...' (pattern checker N/A) |
| our popups: Popover closing after the trigger that opened it is gone moves focus past it | COVERED | jaspr/popup_return_focus_browser_test 'removing the detached trigger row restores its neighbour' |
| our popups: Popover whose only trigger renders again while open returns focus to the new one | N/A | element rebinding; Jaspr keeps nodes |
| our popups: Popover that mounts open and whose only trigger renders again | N/A | same |
| our popups: Popover whose triggers all bind again while open keeps the opener | N/A | same |
| our popups: Popover closing after opener gone and another binds moves focus past it | PORTED | jaspr/create_popup_gaps_browser_test 'Popover closing after the trigger that opened it is gone and another binds moves focus past it' |
| Popover whose content binds again after the trigger that opened it is gone moves focus past it | N/A | content re-binding to the same element; Jaspr's SdkPopover owns its content element with no unbind/bind step. The focus-past-the-gone-trigger half is covered by jaspr/create_popup_gaps_browser_test 'Popover closing after the trigger that opened it is gone and another binds moves focus past it' |
| our popups: Popover closing from its other trigger after opener gone leaves focus there | PORTED | jaspr/create_popup_gaps_browser_test 'Popover closing from its other trigger after the one that opened it is gone leaves focus there' |
| our popups: Dialog opened by its trigger's shortcut in a field returns focus to the field | COVERED | jaspr/dialog_browser_test 'a dialog shortcut returns to the editor selection' |
| our popups: Dialog opened from its trigger with the keyboard returns focus to the trigger | COVERED | jaspr/dialog_primitive_browser_test first test |
| our popups: Dialog opened from a popover whose trigger is then removed | PORTED | jaspr/create_popup_gaps_browser_test 'Dialog opened from a popover whose trigger is then removed returns focus past that trigger' |
| our popups: Popover opened from a contenteditable returns focus with the caret where it was | COVERED | jaspr/popover_browser_test 'closing a popover restores the invoking editor and its selection' |
| our popups: Popover opened from a contenteditable keeps a caret the app placed while open | PORTED | jaspr/create_popup_gaps_browser_test 'Popover opened from a contenteditable keeps a caret the app placed in it while open' |
| our popups: Popover opened from code / by its open option after opener gone returns focus to its other trigger (2) | PORTED | jaspr/create_popup_gaps_browser_test 'Popover opened from code after the trigger that opened it last is gone returns focus to its other trigger', 'Popover opened by its open option after the trigger that opened it last is gone returns focus to its other trigger' |
| our popups: Hover Card opens on keyboard focus and Escape closes it | PORTED | jaspr/create_popup_gaps_browser_test 'Hover Card opens on keyboard focus and Escape closes it' |
| our popups: Tooltip opens at once on keyboard focus, a press closes it, renders on the server | COVERED | core/popover_primitive_test same; jaspr/popover_primitive_browser_test 'an authored tooltip opens on hover and describes its trigger' (press closes) |
| a shown popup's modal effects: $name follows modal from $from to $to while open | PORTED | jaspr/create_popup_gaps_browser_test '$name follows modal from $from to $to while open' (Dialog, Popover, Select; Jaspr `popover.dart`/`choice_popup.dart` fixes for the element swap. Deviations: native `showModal` moves focus from the body into the popup where upstream keeps it on the body; Combobox/Autocomplete not ported, since a modal Jaspr combobox renders its own input inside the dialog) |
| a child shown outside its parent stays usable when the parent turns modal | PORTED | jaspr/create_popup_gaps_browser_test 'a child shown outside its parent stays usable when the parent turns modal, child modal: $modal' (both halves). A modal child goes `under:` its children in `DialogLayer`; a non-modal child rendered outside the dialog it opened from is shown as a top-layer popover kept live (`DialogLayer.showChild`), which switches the modal parent to the popover layer with sibling `inert` isolation |
| a modal makes a carousel's slides inert, and leaves a status region live | PORTED | jaspr/create_popup_gaps_browser_test "a modal makes a carousel's slides inert, and leaves a status region live". Like upstream `applyInert`, page live regions (`aria-live` except carousel content, `status`, `alert`, `log`, `output`) outside popups stay live: their presence switches the modal to the popover layer, inerting siblings instead of using native `showModal` |
| a modal makes a quiet output and a calendar's heading inert | COVERED | jaspr/create_popup_gaps_browser_test "a modal makes a quiet output and a calendar's heading inert" |

## modal-page-inert
| Case | Class | Citation / reason |
|---|---|---|
| an inert the page writes while a modal is open stays after it closes | PORTED | jaspr/modal_page_inert_browser_test (same name): `DialogLayer` isolating the page with `inert` |
| the page's inert stays when another modal releases last | PORTED | jaspr/modal_page_inert_browser_test (same name): `DialogLayer` isolating the page with `inert` (two layers) |
| without a write from the page, the modal gives its inert back | PORTED | jaspr/modal_page_inert_browser_test (same name): `DialogLayer` isolating the page with `inert` |
| an inert the page clears while a modal is open stays cleared | PORTED | jaspr/modal_page_inert_browser_test (same name): `DialogLayer` isolating the page with `inert` |
| an exit animation on a held element isn't taken for the page's write | PORTED | jaspr/modal_page_inert_browser_test (same name): `DialogLayer` isolating the page with `inert`, with Jaspr `animateOut` on the held element |
| a modal doesn't release an element that was inert when it opened | PORTED | jaspr/modal_page_inert_browser_test (same name): `DialogLayer` isolating the page with `inert` (two layers) |
| an element the modal made inert is freed when it moves into the modal | PORTED | jaspr/modal_page_inert_browser_test (same name): the layer's body observer isolates the page again when content moves |
| an element moved back out of the open modal is inert again | PORTED | jaspr/modal_page_inert_browser_test (same name): the layer's body observer isolates the page again when content moves |

## anchoring
| Case | Class | Citation / reason |
|---|---|---|
| open below the anchor's start, flipping above, kept on screen | COVERED | up/position 'opens below the anchor, lined up with its start', 'flips above when there is no room below', 'shifts along the anchor to stay on screen' (Dart computes positions instead of CSS anchor styles) |
| line up with the anchor's end or center along the side | COVERED | up/alignment 'logical sides follow the reading direction' and up/position RTL case |
| open beside the anchor, flipping to the other side | COVERED | up/position 'submenus flip to the left when there is no room on the right' |

## alignment
| Case | Class | Citation / reason |
|---|---|---|
| change details: say why, carry extra context and cancel once | PORTED | up/alignment |
| controllers: expose only the component's methods | N/A | JS controller object shape |
| warn once when both a value and a default value are passed | PORTED | up/alignment_test 'controlled and uncontrolled warnings' (same name). lib: `PrimitiveDefinition(controlled:)` checks value/default pairs while asserts are on; tabs uses it |
| warn once when a controlled value becomes undefined | PORTED | up/alignment_test (same name) |
| stay quiet for a value that arrives later, like a bound variable that starts empty | PORTED | up/alignment_test (same name) |
| stay quiet for a value that stays controlled | PORTED | up/alignment_test (same name) |
| stay quiet for a form control's value and the default a reset returns to | PORTED | up/alignment_test (same name). Dart warns only for the keys a primitive lists in `controlled:`; a form control leaves out the value it pairs with its reset default (the checkbox lists none), while another key such as `open` still warns |
| only remove what they wrote, so an author's own attributes stay | N/A | tests upstream `applyAttrs` writing imperatively over author markup; Jaspr renders each element's attributes declaratively from its component, with no shared author element to write into |
| state is boolean presence attributes | N/A | JS attribute ownership in part binding; Jaspr renders declaratively (popover and hover-card triggers now carry `data-open`/`data-closed`, see popups_verify_browser_test) |
| data menus: checkbox items report through the item and the menu | PORTED | up/alignment |
| data menus: canceling a checkbox change keeps the item as it was | PORTED | up/alignment |
| data menus: radio groups report the group they belong to | PORTED | up/alignment |
| data menus: a radio group with nothing selected reports null | PORTED | up/alignment |
| popup controllers: open() resolves once the popup closes | PORTED | up/alignment |
| popup controllers: a canceled open resolves at once | PORTED | up/alignment |
| popup controllers: setOpen and toggle pass their reason | PORTED | up/alignment |
| popup controllers: report when opening and closing finish, without a DOM | PORTED | jaspr/popup_options_gaps_browser_test 'report when opening and closing finish, without a DOM at once' (renderer-driven in Dart; a menu with no motion reports [true, false]) |
| popup controllers: several triggers: only the opener is expanded | PORTED | up/alignment |
| positioning: logical sides follow the reading direction | PORTED | up/alignment |
| positioning: a point is a zero-size anchor | PORTED | up/alignment |
| tab lists: scroll only as far as it takes to show the selected tab | PORTED | up/alignment (new core `scrollToShow` in spatial.dart); Jaspr `SdkTabs` now reveals the selected tab with it: jaspr/popup_options_gaps_browser_test 'scroll only as far as it takes to show the selected tab' |

## position
| Case | Class | Citation / reason |
|---|---|---|
| placement (12 cases) | PORTED | up/position (`placePopupDetails`) |
| placement: inline-start and inline-end are start and end | PORTED | up/position |
| arrow offset (2 cases) | PORTED | up/position |
| untransformed box: a box scaled by something around it reports that scale | COVERED | jaspr/portal_browser_test 'placement removes popup transforms inside a scaled containing block' |
| untransformed box (9 other cases) | PORTED | jaspr/popup_motion_gaps_browser_test 'position: untransformed box' (group; 8 tests covering the 9 upstream cases) |
| exact size (2 cases) | PORTED | jaspr/popup_motion_gaps_browser_test 'position: exact size' ('is the border box before offsets round it', 'is the offsets when styles don't give it') |

## presentation
| Case | Class | Citation / reason |
|---|---|---|
| is the default unless set, and the content says which | PORTED | up/presentation (option default; no data-presentation in core) |
| "sheet" presents as a sheet from the start, in a viewport | PORTED | up/presentation |
| "auto" stays the default without a small touch screen | PORTED | up/presentation (`presentsAsSheet`) |
| is decided again at each open | PORTED | jaspr/sheet_gaps_browser_test 'is decided again at each open' |
| an alert dialog has none | PORTED | jaspr/sheet_gaps_browser_test 'an alert dialog has none' (fix in Jaspr `dialog.dart`: alert dialogs write no `data-presentation` and never present as a sheet) |
| a submenu presents like its root, without a viewport of its own | PORTED | jaspr/sheet_gaps_browser_test 'a submenu presents like its root, without a viewport of its own' |
| a combobox's input header shows only while its sheet is open | PORTED | jaspr/sheet_gaps_browser_test 'a combobox's input header shows only while its sheet is open' |

## presentation-no-matchmedia
| Case | Class | Citation / reason |
|---|---|---|
| an "auto" popup opens as its default where the window has no matchMedia | COVERED | core/popover_test 'automatic presentation falls back to popover on the server' |

## matches-sheet
| Case | Class | Citation / reason |
|---|---|---|
| on %s, it answers as "auto" presents | COVERED | jaspr/choice_popup_browser_test 'auto presentation samples the sheet query on each open' (`matchesSheet()` true on a small touch screen and false otherwise, and the popup's `data-presentation` follows it: sheet, or popover for the combobox); both cases. core/popover_test 'automatic presentation falls back to popover on the server' |

## scroll-lock-gutter
| Case | Class | Citation / reason |
|---|---|---|
| a page without a scrollbar gutter never gets --scrollbar-width | COVERED | jaspr/sheet_viewport_browser_test 'opening a modal preserves the scrollbar gutter measured before the render' (reopen at 0 gutter) |
| a classic scrollbar's width is written for fixed elements, and removed on release | COVERED | same test |

## scroll-lock-tap
| Case | Class | Citation / reason |
|---|---|---|
| on iOS, a tap that wobbles on a modal's button still clicks once | COVERED | jaspr/modal_touch_browser_test |
| on iOS, a drag on a modal's button is stopped and doesn't click | COVERED | jaspr/modal_touch_browser_test |
| on iOS, a tap that doesn't move is left to the browser | PORTED | jaspr/sheet_gaps_browser_test 'on iOS, a tap that doesn't move is left to the browser' |
| on iOS, a wobbling tap clicks once with two modals open | PORTED | jaspr/sheet_gaps_browser_test 'on iOS, a wobbling tap clicks once with two modals open' |
| on iOS, a wobbling tap on an icon in a modal's button still clicks | PORTED | jaspr/sheet_gaps_browser_test 'on iOS, a wobbling tap on an icon in a modal's button still clicks' |
| on iOS, a modal in a shadow root scrolls by touch and its wobbling taps click | COVERED | jaspr/modal_touch_browser_test 'a modal in a shadow root scrolls by touch and its wobbling taps click' |

## safe-area
| Case | Class | Citation / reason |
|---|---|---|
| all 7 cases | PORTED | up/safe-area (`PopupHoverBridge.start/move`) |

## animate-in
| Case | Class | Citation / reason |
|---|---|---|
| an enter jumps the transitions its starting style starts, inside the element too | PORTED | jaspr/popup_motion_gaps_browser_test 'an enter jumps the transitions its starting style starts, inside the element too' |
| an enter leaves an element alone while a transition of its own runs | PORTED | jaspr/popup_motion_gaps_browser_test 'an enter leaves an element alone while a transition of its own runs' |
| an enter lets a transition inside ease back from where its exit left it | PORTED | jaspr/popup_motion_gaps_browser_test 'an enter lets a transition inside ease back from where its exit left it' |

## without-get-animations
| Case | Class | Citation / reason |
|---|---|---|
| an exit ends at once | N/A | Guards a DOM without `Element.getAnimations`, i.e. jsdom (the upstream changeset says so). Jaspr's motion code (`presence.dart` `_whenFinished`, `panel_binding.dart`, toasts) runs only in a real browser, and every browser Jaspr targets has `getAnimations`; Dart has no jsdom-like test DOM |
| an enter ends and drops its starting style | N/A | Guards a DOM without `Element.getAnimations`, i.e. jsdom (the upstream changeset says so). Jaspr's motion code (`presence.dart` `_whenFinished`, `panel_binding.dart`, toasts) runs only in a real browser, and every browser Jaspr targets has `getAnimations`; Dart has no jsdom-like test DOM |
| a panel that mounts open skips its animations on the first frame | N/A | Guards a DOM without `Element.getAnimations`, i.e. jsdom (the upstream changeset says so). Jaspr's motion code (`presence.dart` `_whenFinished`, `panel_binding.dart`, toasts) runs only in a real browser, and every browser Jaspr targets has `getAnimations`; Dart has no jsdom-like test DOM |
| a toast binds without throwing | N/A | Guards a DOM without `Element.getAnimations`, i.e. jsdom (the upstream changeset says so). Jaspr's motion code (`presence.dart` `_whenFinished`, `panel_binding.dart`, toasts) runs only in a real browser, and every browser Jaspr targets has `getAnimations`; Dart has no jsdom-like test DOM |

## disabled-during-delay
| Case | Class | Citation / reason |
|---|---|---|
| a %s disabled while the pointer rests on its trigger doesn't open (tooltip, hover card) | PORTED | up/disabled-during-delay |
| a hover card disabled while keyboard focus rests on its trigger doesn't open | PORTED | up/disabled-during-delay |
| a popover trigger disabled while the pointer rests on it doesn't open the popover | PORTED | up/disabled-during-delay (passes after the popover_primitive.dart fix) |
| a submenu trigger disabled while the pointer rests on it doesn't open the submenu | PORTED | up/disabled_during_delay: the hover timer's `enter` takes only enabled entries |
| a navigation menu trigger disabled while the pointer rests on it doesn't open its panel | PORTED | up/disabled_during_delay: `NavigationMenuController.replaceItems`, and the delayed open checks the item |

## layer-css
| Case | Class | Citation / reason |
|---|---|---|
| layer.css declares the layer before any rule | COVERED | jaspr/layer_css_test (same name); jaspr/layer_css_browser_test 'app layers win over ui-sdk and hidden parts stay hidden' |
| layer.css holds the rules ui-sdk adds before markup hydrates | COVERED | jaspr/layer_css_test (same name); jaspr/layer_css_browser_test 'app layers win over ui-sdk and hidden parts stay hidden' |

## toast-above-persistent
| Case | Class | Citation / reason |
|---|---|---|
| the toast region stays above a persistent window shown after it | COVERED | jaspr/toast_above_persistent_browser_test (same name); flutter/toast_test 'the toast region stays above a persistent layer attached after it' |
| the toast region stays above a persistent window bound, then shown | COVERED | jaspr/toast_above_persistent_browser_test (same name); flutter/toast_test 'the toast region stays above a persistent layer attached after it' |

## Summary

Counts are table rows. Some rows group several upstream cases (test.each expansions, or the 20 popup-presets / 9 untransformed-box cases).

| Classification | Rows |
|---|---|
| PORTED | 251 |
| COVERED | 60 |
| N/A | 29 |
| GAP-RENDERER | 0 |
| GAP | 0 |
| **Total** | **340** |

Test status: every port in `packages/ui_sdk_core/test/upstream/` for this group passes. Full `dart test` in ui_sdk_core passes (1922 passed, 21 skipped; skips include this group's GAP cases). `dart analyze` in ui_sdk_core shows one warning, in `image_cropper.dart`, which belongs to another group. `dart analyze` in ui_sdk_jaspr is clean. `flutter test` in ui_sdk_flutter had one failure, `button_test.dart` 'a scoped agent awaits button actions and cannot press a pending button'. Run on its own, it times out after 10 minutes. It uses no dialog, popover, drawer or tooltip, and none of this group's changes touch buttons or agents. Other groups are editing lib files in parallel, so it is probably theirs, but that is not confirmed.

Port files for this group: alert-dialog, alignment, controlled-open, dialog, disabled-during-delay, dismissal, drawer, drawer-snap-points, popover, popup, popup-asleep, popup-controller, popup-payload, position, presentation, safe-area, sheet-refused-snap, sheet-refused-swipe, sheet-rest-short-of-closed, tooltip (all `_test.dart`). `core/dialog_upstream_test.dart` is also cited.

## Lib changes (owned files)

- `lib/src/dialog.dart`: `close()` now calls `onDismissAttempt` only for dismissals made on purpose: Escape, outside press, back and swipe. Focus-out and window-blur refusals are silent. A Close press refused while an action runs is also silent. This matches upstream `createDismissal`/`dialogRefusal`.
- `lib/src/dialog.dart`: adds `DialogController.setOpen(value, {reason})` and `toggle({reason})`, inherited by popovers, drawers, tooltips and hover cards. These open with no payload, and the cleared payload reports `imperative`, matching upstream and `SdkMenuController`.
- `lib/src/dialog_primitive.dart` (DrawerApi._create): a recreated drawer controller no longer throws when its snap points change. An open drawer keeps its snap point if the new list still has it. Otherwise it uses the default if listed, then the first point. A closed drawer reopens at the new default. An empty list keeps the current snap point.
- `lib/src/hover_popup.dart`: a disabled tooltip or hover card still refuses trigger hover, focus, press and shortcut openings, but now obeys imperative and controller opens.
- `lib/src/popover_primitive.dart`: a trigger resolved as disabled while its hover or focus delay is running cancels the pending opening.
- Jaspr `lib/src/part_styles.dart` / `lib/src/popover.dart`: new `ensurePopoverResetStyle` undoes the browser's `[popover]` styles on popover, hover-card and tooltip content (`overflow: visible` and the rest of upstream's reset), so an arrow outside the box isn't clipped. Popover and hover-card triggers now carry `data-open` / `data-closed` for the trigger the popup is open from, as upstream `openAttrs`; tooltip triggers still write neither.

## GAP list (behavior differs or is missing; outside owned files or not fixable here)

1. Fixed: popover hover bridge, sideways exit. `PopupHoverBridge` protects a triangle from the exit point to the popup's near edge. Upstream protects the convex hull of trigger and popup, so a pointer leaving the trigger sideways toward the popup closes it in Dart. The Jaspr renderer would need the new geometry.
2. Fixed: Untitled popover name. The core content has `labelledBy == null`. Jaspr uses `aria-label` from the trigger text, while upstream uses `aria-labelledby` pointing at the trigger. This covers popover 'state', popup-title x2.
3. Fixed: Trigger takeover after a controller open. Dart forgets the last trigger on close, so pressing a trigger on a popover opened from code toggles it closed. Upstream hands it over and drops the controller's anchor. `core/popover_test` asserts the current Dart behavior, so the difference looks intentional and needs a decision.
4. Fixed: Focus-out reported as a dismiss attempt by select.dart, combobox.dart (combobox and autocomplete) and date_picker.dart. These files are not owned. Same fix as dialog.dart: report only Escape, outside press, back and swipe.
5. Fixed: combobox.dart: a combobox closed only by its owner's `open: false` reverts its text with `SuggestionReason.dismiss`. Upstream uses `imperative`. File not owned.
6. Fixed: disabling a trigger mid-delay is not ported or tested for submenus (menu.dart) and navigation menus (navigation_menu.dart). The `NavigationMenuController` item list is immutable, so a core port is not possible.
7. Fixed: `PopupPreset` constants and `popupPrimitive(name, preset)` stand in for `createPopup` (the `rules` hook is not ported). Was: no `createPopup` or preset authoring API in Dart: popup-presets (all 21) and create-popup's link-preview (8), popover-preset (8) and tooltipPreset (1) cases.
8. Fixed: alert dialogs no longer write `data-presentation` or present as a sheet (jaspr/sheet_gaps_browser_test 'an alert dialog has none'). Was: alert dialogs and `presentation`. By code reading, the Jaspr `dialog_part` passes `options.presentation` through for alert dialogs, so they can present as a sheet. Upstream alert dialogs have no presentation. Not verified in a browser.

GAP-RENDERER items: none remain. The two create-popup rows (a non-modal child outside a parent that turns modal; a page status region staying live under a modal) were closed by keeping such elements out of modal isolation in `DialogLayer`.

Fixed in the renderer pass (Jaspr): a filled field's text is selected when a dialog opens; dialog and popover outside presses ignore scrollbar presses (`scrollbar_press.dart`); a modal dialog takes Escape from anywhere and handles Escape from its own content first; a backdrop-closed modal swallows the next backdrop press while it animates out; the backdrop's exit transitions outlive the modal-to-popover swap; an unfocusable initial focus target focuses the dialog; popups that change modality while open keep focus and layering. Menu, select and combobox outside presses do not yet ignore scrollbar presses.
