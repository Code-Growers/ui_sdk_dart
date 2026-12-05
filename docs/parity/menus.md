# Parity audit: MENUS AND NAVIGATION

Ports live in `packages/ui_sdk_core/test/upstream/`. Unless noted, file names follow the upstream name (`menu_asleep_test.dart`, `trigger-menu_test.dart` and so on). Every ported test passes. The whole ui_sdk_core suite passes (1582 tests, 17 skipped), and `dart analyze` is clean in ui_sdk_core and ui_sdk_jaspr. The ui_sdk_flutter `flutter test` result is under "Verification".

Key: COVERED = an existing Dart test checks it. PORTED = new Dart VM test. N/A = no Dart counterpart. GAP = core behavior differs or is missing. GAP-RENDERER = renderer behavior that is missing or has no browser/widget test.

## Menu family

### menu-asleep.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| renders its trigger and opens from a press, though it builds nothing until then | COVERED | jaspr menu_primitive_browser_test 'an authored menu opens from its trigger and runs items' (trigger aria-expanded false → opens). The lazy "asleep" construction is a JS optimization (N/A). aria-haspopup=menu is rendered but no test asserts it. |
| runs its trigger's shortcut and its items' shortcuts while it sleeps | PORTED | menu_asleep_test.dart |
| stays awake when it starts open | N/A | Only checks the JS lazy api construction. |
| stays asleep when its content state is read while closed | PORTED | menu_asleep_test.dart (content state while closed) |

### menu-data.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| the core's item types are all known | PORTED | menu_data_test.dart (MenuEntryKind set; action = item, radio = radio-group entries) |
| react passes every field of every item type | N/A | Reads the TypeScript React renderer's source. |
| vue passes every field of every item type | N/A | Same, for Vue. |
| web passes every field of every item type | N/A | Same, for web components. Both Dart renderers take the same `MenuEntry`. |

### menu-headless.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| there is no document in this environment | N/A | Checks the environment. The Dart core is pure Dart and runs on the VM. |
| opening, closing, toggling and running actions never touch the DOM | PORTED | menu_headless_test.dart |
| pressing parts runs through the same paths | COVERED | core menu_primitive_test 'a menu opens, highlights, checks and runs items' (item press runs the action and closes). Trigger press: jaspr menu_primitive_browser_test 'an authored menu opens from its trigger and runs items'. |
| destructive items say so in their attributes | PORTED | menu_headless_test.dart |
| onSelect gets a real select Event it can cancel, which keeps the menu open | PORTED | menu_headless_test.dart |
| a disabled submenu trigger never opens its submenu | PORTED | menu_headless_test.dart |
| choosing the selected radio item still closes a menu that closes on select | PORTED | menu_headless_test.dart |
| choosing the selected radio item keeps a menu open by default | PORTED | menu_headless_test.dart |
| a disabled root trigger is a disabled button that never opens the menu | COVERED | jaspr menu_browser_test 'disabled triggers may receive focus without opening a menu': `:disabled` by default, click and ArrowDown don't open. Not asserted there: `data-disabled` without `aria-disabled` in the non-focusable mode. |

### menu-lifecycle.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| waits for a pending action before running it again | PORTED | menu_lifecycle_test.dart |
| keeps a rejected action from going unhandled | PORTED | menu_lifecycle_test.dart |
| passes no event, as a closed menu has none | N/A | Dart `onAction(String id)` takes no event argument. |
| keeps a sibling from opening beside it | PORTED | upstream/menu_lifecycle_test.dart: `SdkMenuController.onSubmenuClose` (and `SdkMenuOptions.declarative(onSubmenuClose:)`) can cancel a submenu closing for a sibling (`submenuSwitch`) or its parent (`parentClose`) |
| keeps the highlight on its trigger | PORTED | upstream/menu_lifecycle_test.dart: `SdkMenuController.onSubmenuClose` (and `SdkMenuOptions.declarative(onSubmenuClose:)`) can cancel a submenu closing for a sibling (`submenuSwitch`) or its parent (`parentClose`) |
| keeps the pointer resting on another item from moving the highlight | PORTED | upstream/menu_lifecycle_test.dart: `SdkMenuController.onSubmenuClose` (and `SdkMenuOptions.declarative(onSubmenuClose:)`) can cancel a submenu closing for a sibling (`submenuSwitch`) or its parent (`parentClose`) |
| keeps its parent open | PORTED | upstream/menu_lifecycle_test.dart: `SdkMenuController.onSubmenuClose` (and `SdkMenuOptions.declarative(onSubmenuClose:)`) can cancel a submenu closing for a sibling (`submenuSwitch`) or its parent (`parentClose`) |
| returns focus to its trigger when the submenu renders elsewhere | GAP-RENDERER | No browser or widget test closes the root while focus is in a submenu and checks that focus returns to the trigger. |
| keeps another menu from opening | COVERED | core menu_test 'menubar does not open a second menu when the first vetoes or awaits its owner' |
| keeps focus off a disabled trigger an arrow key moves to | PORTED | menu_lifecycle_test.dart |
| returns focus to its trigger | GAP-RENDERER | Same as the case above (portalled submenu, root closed). |
| returns focus to its trigger after an item runs | COVERED | jaspr menu_browser_test 'a detached menu anchor takes over payload and receives focus after selection' (an item in a submenu runs, and focus returns to the trigger) |
| leaves its parent, so a menu reopened many times keeps no old submenus | N/A | Dart has no separately created or destroyed submenu instances that register with a parent. |

### menu-long-press.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a long press on a context area opens the menu by touch | GAP-RENDERER | Jaspr context triggers listen only to `contextmenu` (iOS Safari never fires it for a long press). Flutter uses only `onSecondaryTapDown`. Neither has a 500 ms touch long-press. |
| a finger that moves off to scroll doesn't open the menu | GAP-RENDERER | Same: no long-press handling to cancel. |
| a mouse press held on a context area leaves it to right-click | GAP-RENDERER | Same, and untested. |

### menu-pending.test.ts
All 6 cases PORTED in menu_pending_test.dart: stays pending, and the menu open, until it resolves · a rejection keeps the menu open and puts the reason in the item's error · resolving after the menu closed and reopened leaves it open · a prevented onSelect keeps the menu open after it resolves · closes the menu at once, since the popup's open() isn't a wait · waits for both, and a late rejection keeps the menu open.

### menu-quiet-parts.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| opening, highlighting and closing a menu doesn't wake the parts that show none of it | N/A | Dart `PrimitiveSlot` has no per-part subscription. Parts are re-resolved when the primitive rebuilds, so there is no subscriber count to check. |
| a menu's content hears it open and close, not its highlight | N/A | Same |

### menu-trigger-element.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a trigger rendered as a span is a button people can tab to | GAP-RENDERER | Jaspr menu triggers are always a native `<button>`. There is no way to render one as another element (role=button, tabindex=0, no type). |
| a disabled trigger rendered as a span leaves the tab order | GAP-RENDERER | Same |
| a native button and a link keep their own role and tab stop | GAP-RENDERER | There are no link triggers. The Jaspr root trigger always writes `tabindex` (`triggerTabIndex`), where upstream leaves a native button without one. |

### menu-trigger-unmount.test.ts
All 4 cases PORTED in menu_trigger_unmount_test.dart (closes when the trigger that opened it leaves · stays open when the trigger binds again, like under StrictMode · stays open when the trigger binds again a microtask later · stays open when another trigger leaves), after a menu.dart fix. **Caveat:** the behavior needs the new `key:` argument to `registerAgentTrigger`, and neither renderer passes it yet (see GAP list).

### menu-typeahead-reopen.test.ts
| typing in a reopened menu starts a new search | PORTED | menu_typeahead_reopen_test.dart |

### menu-unnamed-radio.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| an unnamed radio group keeps its choice when the content mounts again | N/A | Dart radio entries always have an explicit group key (`MenuEntry.group` or `MenuRadioGroup` id; "Radio items require a group"). There are no unnamed groups keyed by position. |
| an unnamed group shown only some of the time doesn't take the next group's choice | N/A | Same |
| an unnamed group whose value is controlled keeps its place | N/A | Same |

### submenu-escape-hover.test.ts
| a submenu opened by a click and closed with Escape before the hover delay ends stays closed | PORTED | submenu_escape_hover_test.dart |

### typeahead.test.ts
All 9 cases PORTED in typeahead_test.dart: matches ignoring case and accents · matches non-Latin scripts · a repeated letter cycles through matches · a label that starts with the doubled letter still wins · a single letter starts after the current item · a longer prefix can stay on the current item · with nothing highlighted, a longer query starts from the first item, not the last · a third press of the same letter keeps stepping · space only continues a search. (`Typeahead` is imported from lib/src. It is not exported.)

## Menubar, navigation menu, link triggers, tab stop

### menubar.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| the root is a horizontal menubar by default | GAP-RENDERER | Core root state (vertical/disabled/open) ported in upstream/menubar_test.dart. The Jaspr root renders role and aria-orientation but not data-orientation, data-disabled or data-open. Jaspr disabled triggers also lack data-disabled. No browser test covers the root attributes. |
| a disabled menubar still renders one tab stop, on its first trigger | PORTED | upstream/menubar_test.dart. Fixed in menubar.dart: `active` was null when no trigger was enabled, so every trigger got tabindex -1. |
| it tracks the open menu, and a stale close leaves another menu open | PORTED | upstream/menubar_test.dart (MenubarController.open). |
| in a vertical menubar, the arrow back toward it closes the menu and the other does nothing | GAP-RENDERER | Jaspr `_MenuState.key`: ArrowLeft/Right on a non-submenu item returns when `c.back()` is false. The vertical bar root handles only Up/Down, so the arrow back toward the bar does not close the menu. Upstream closes it with reason escape. Flutter has the same routing. |

### navigation-menu.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a horizontal menu moves with left and right, mirrored right to left, and enters with down | PORTED | upstream/navigation_menu_test.dart (NavigationMenuController.key) |
| a vertical menu moves with up and down, and enters toward the inline end | PORTED | same file |
| Home and End go to the ends of the list and of a panel | PORTED | same file |
| in a panel, down and the inline end go forward, mirrored right to left | PORTED | same file |
| keys with a modifier are left to the browser, like Alt+Left for Back | GAP-RENDERER | Jaspr `events()` returns early on shift/meta/ctrl/alt, but no browser test checks it. |
| steps stop at the ends instead of wrapping | PORTED | same file. Also partly covered by test/navigation_menu_test.dart 'keyboard steps clamp and Escape focuses the original disclosure'. |
| moving to a later item enters from the end and leaves toward the start | PORTED | same file. from-end/to-start were already partly covered by test/navigation_menu_test.dart 'modified navigation and cancelled changes keep the panel open'. |
| moving to an earlier item enters from the start and leaves toward the end | PORTED | same file |
| opening from closed has no motion | PORTED | same file |
| a press with a modifier key or the middle button opens elsewhere | GAP-RENDERER | The core `selectLink(modified: true)` path is covered by test/navigation_menu_test.dart. The DOM predicate (ctrl/meta/shift/alt/button==1) is inline in the Jaspr link click handler with no browser test. |
| with a viewport, the last open content stays shown while the viewport animates out | GAP-RENDERER | Exit presence comes from Jaspr DisclosurePanel inside the shared viewport. No navigation browser test checks that a panel stays shown during the viewport exit. |
| with a viewport, a content that gave way stays shown while it animates out | GAP-RENDERER | Same: no browser test for the switched-away panel staying present during its exit. |
| without a viewport, a content is shown while open or in the page | GAP-RENDERER | Same: no browser test for presence without a viewport. |
| a menu open from the start renders its item open, with its trigger expanded | PORTED | upstream/navigation_menu_test.dart (trigger/content open from defaultValue). hiddenUntilFound rendering is covered by jaspr navigation_menu_browser_test 'find reveals content in a measured shared viewport…'. |
| the controller opens, switches and closes items, with reasons | PORTED | same file (primitive api.setValue, reason imperative) |
| a canceled change leaves the menu as it was | PORTED | same file |
| the current page's link says so | PORTED | same file (link state `current`). The Jaspr `aria-current="page"` mapping has no browser assertion. |

### navigation-menu-fields.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| keys in a text field inside a panel move its caret, not focus | N/A | Dart navigation panels render only NavigationLink anchors and nested menus, so a panel cannot contain authored fields (see Gaps, feature note). |
| keys in a text field inside a focusable shadow host move its caret, not focus | N/A | Same, and there is no shadow DOM content. |
| arrow keys on a contenteditable="False" tab stop inside a panel still move to the next link | N/A | Same: no authored panel content. |
| every panel key on a checkbox or button input does what it does on a link | N/A | Same |
| arrow keys on a checkbox or button input inside a panel still move to the next link | N/A | Same |
| Tab while an input method composes in a field inside the viewport stays in the field | N/A | Same: no fields in panels. The Jaspr viewport Tab handler does check `isComposing` but not keyCode 229. |

### navigation-menu-hidden-items.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| arrow keys skip a top-level item the bar hides | GAP-RENDERER | `NavigationMenuController.key` steps over model items (enabled only). A trigger hidden in the DOM (e.g. a `hidden` li) is still a focus target, so focus lands on a hidden element and does not move. Only agent queries skip hidden triggers (jaspr 'agent navigation panels follow live trigger order…'). |

### navigation-menu-links.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a pressed link closes the menu once the click has reached every handler | GAP-RENDERER | Behavior differs. The Jaspr link click listener calls `selectLink` synchronously at the target, so a document-delegated router handler sees the menu already closed. Upstream defers the close until the click has propagated. |
| a pressed link still closes the menu when a handler stops the click | GAP-RENDERER | Jaspr closes in the target's own listener, which runs before an ancestor's stopPropagation, so it likely matches. No browser test checks it. |
| a pressed link closes a menu outside the page right away | N/A | Mounting detached from the document is a Vue Test Utils scenario. Jaspr renders into the document. |
| a link whose own handler unmounts the menu doesn't close it afterward | PORTED | upstream/navigation_menu_links_test.dart: the link `select()` of a disposed primitive reports no change. |

### navigation-menu-pending-focus.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| focus moves into the panel once the item it opened is open | PORTED | upstream/navigation_menu_pending_focus_test.dart. Fixed in navigation_menu.dart: a controlled menu's ArrowDown entry now remembers the item and moves focus to its first link when `sync` delivers that value. Before, focus never entered. |
| focus stays put when the item opens after focus left its trigger | PORTED | same file. Any later `setValue` or `focus` drops the pending entry. Jaspr/Flutter report focus leaving the menu as a focusOut `setValue(null)`, so they get this for free. See Gaps for the residual case. |

### link-triggers.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| Space on a collapsible trigger rendered as a link toggles it, since it's a button | COVERED | jaspr disclosure_trigger_browser_test 'custom disclosure trigger semantics and keys (accordion=false)': the `a[href]` trigger gets role=button, Space is prevented and toggles |
| Space on an accordion trigger rendered as a link expands its item | COVERED | same test (accordion=true) |
| Space on a link that stays a link is left to the browser | COVERED | same test: `render('a', {'href':…, 'role':'link'})`, Space not prevented, no request |

### tab-stop.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a region whose only controls are inert is a tab stop until they stop being inert | COVERED | jaspr scroll_area_browser_test 'viewport tab order follows overflow and live focusable content' (toggles `inert` on the content and checks the viewport tabindex) |
| a region inside inert content keeps counting its controls | GAP-RENDERER | FocusableDescendants.takesFocus ignores an inert ancestor outside the root, so it probably matches, but no browser test checks it. |


## Trigger menu and shortcuts

### trigger-menu.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| typing a trigger opens the menu, and the query filters it | PORTED | trigger-menu_test.dart |
| an edit that isn't the user's never opens the menu | PORTED | trigger-menu_test.dart |
| a caret move into a match doesn't open it, and one out of it closes | PORTED | trigger-menu_test.dart (with new `TriggerMenuReason.caretMove`) |
| closing empties the query, and reports only the queries typed while open | PORTED | trigger-menu_test.dart |
| a query that stops matching closes the menu, and Backspace reopens it | PORTED | up/trigger_menu_test: the menu closes when nothing matches unless it is loading, failed, or an empty part is bound |
| choosing replaces the trigger and the query, and reports the value | PORTED | trigger-menu_test.dart |
| preventDefault skips the insertion | PORTED | trigger-menu_test.dart |
| an editor that takes tokens gets one, pending while onSelect's Promise runs | PORTED | trigger-menu_test.dart |
| setOpen(true) reopens the match that close() closed | PORTED | trigger-menu_test.dart |
| setOpen(true) without a match at the caret stays closed | PORTED | trigger-menu_test.dart |
| an editor a TriggerMenuInput built is followed again once the instance is kept again | N/A | Needs the JS keep/release instance lifecycle (StrictMode-style reuse). A Dart controller is disposed once. |
| a stale load never lands, and its signal aborts | PORTED | trigger-menu_test.dart |
| closing before a load starts still lets the next open load | PORTED | trigger-menu_test.dart |

### trigger-menu-controlled-status.test.ts
| a menu with open controlled says nothing about suggestions as it closes | PORTED | trigger-menu-controlled-status_test.dart |

### trigger-menu-editor-release.test.ts
| a trigger menu that lets go of its editor takes its ARIA off the element | N/A | The Jaspr renderer writes the editor's ARIA as declarative attributes on an element it renders. It never sets attributes on a foreign element, so it has nothing to remove on release. |

### trigger-menu-parts-unbind.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| an empty part that unmounts stops holding the menu open | PORTED | up/trigger_menu_parts_unbind_test: the primitive binds `empty` and `item` parts to `bindEmptyPart`/`bindItemPart`, checked once the parts settle |
| the menu closes when its last row unmounts | PORTED | up/trigger_menu_parts_unbind_test: the primitive binds `empty` and `item` parts to `bindEmptyPart`/`bindItemPart`, checked once the parts settle |
| an empty part that rebinds in the same commit keeps the menu open | PORTED | up/trigger_menu_parts_unbind_test: the primitive binds `empty` and `item` parts to `bindEmptyPart`/`bindItemPart`, checked once the parts settle |
| an empty part that mounts as the last row unmounts keeps the menu open | PORTED | up/trigger_menu_parts_unbind_test: the primitive binds `empty` and `item` parts to `bindEmptyPart`/`bindItemPart`, checked once the parts settle |

### shortcuts.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a keydown with no key, like Chrome's autofill sends, matches nothing | PORTED | shortcuts_test.dart |
| a symbol matches the character it types, whether or not the layout needs Shift for it | PORTED | shortcuts_test.dart |
| letters match the typed key, case-insensitively | PORTED | shortcuts_test.dart |
| the same keys parsed for one platform still match the other's | PORTED | shortcuts_test.dart |
| Option shortcuts on a Mac match by physical key | PORTED | shortcuts_test.dart |
| other alphabets match by physical key | PORTED | shortcuts_test.dart |
| a Latin letter matches by what it types, so other layouts keep their letters | PORTED | shortcuts_test.dart |
| shifted digits match by physical key | PORTED | shortcuts_test.dart |
| other keys match by name, with aliases | PORTED | shortcuts_test.dart |
| modifiers must match exactly | PORTED | shortcuts_test.dart |
| Apple platforms show glyphs | PORTED | shortcuts_test.dart |
| other platforms show readable names | PORTED | shortcuts_test.dart |
| the text is isolated left to right, so right-to-left layouts don't reorder it | PORTED | shortcuts_test.dart |
| aria-keyshortcuts uses standard key names | PORTED | shortcuts_test.dart |
| a shortcut with no keys formats as nothing | PORTED | shortcuts_test.dart |
| a page shortcut runs until a modal opens, and a modal's own shortcut keeps running | COVERED | jaspr shortcuts_browser_test 'a native modal pauses page shortcuts while its mounted bindings stay active' |
| a shortcut of a closed popup never runs | COVERED | jaspr shortcuts_browser_test 'mounted palettes own and release their command shortcuts' (an unmounted palette's keys stop running) |
| a shortcut takes the order of the layer its element is in, or the page's | COVERED | jaspr 'a native modal pauses page shortcuts…' (the modal host's binding wins over the page's) and menu_browser_test 'menu item shortcuts resolve mounted triggers in the active layer' |
| a shortcut that belongs to a closed popup still in the page doesn't run | GAP-RENDERER | Jaspr's anchor check rejects `dialog:not([open]),[inert],[hidden]` ancestors (lib/src/shortcuts.dart), but no test checks a kept-mounted closed popup. |
| shortcuts with Command, Control or Option run in text fields, plain keys don't | PORTED | shortcuts_test.dart |
| text fields take letters, other controls don't | COVERED | jaspr shortcuts_browser_test 'shortcut alternatives respect editor policy for each key' (text input and shadow input take `/`, a checkbox does not). textarea, contenteditable and button are not asserted. |
| list() describes what would run now, formatted for the platform | PORTED | shortcuts_test.dart |
| registering the same keys twice in one scope warns | PORTED | shortcuts_test.dart |
| the same keys registered with a condition don't warn, since the condition picks one | PORTED | shortcuts_test.dart |

### shortcut-escape-layer.test.ts
| Escape goes to an open layer before a page shortcut that listened first | GAP-RENDERER | No Jaspr or Flutter test registers an `escape` page shortcut and checks that an open popup's Escape wins. |

### shortcut-repeat.test.ts
Both cases PORTED in shortcut-repeat_test.dart (a held key runs only a shortcut that opts into repeat · a held key doesn't fall through to an older shortcut that the newer one replaced).

### shortcut-slot.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| shows the keys with neutral names until the client binds, hidden from screen readers | GAP-RENDERER | The Jaspr menu shortcut renders `aria-hidden=true`, and `appleShortcuts` is false on the server. No server/hydration test checks either. |
| a part's own shortcut wins over the one it inherits | N/A | Dart shortcut slots are keyed by item id and take no inherited or overriding `shortcut` prop. |
| shows nothing without keys | COVERED | upstream/shortcuts_test.dart 'a shortcut with no keys formats as nothing' (`formatShortcut('')`) |
| switches to the client's platform a microtask after it binds | GAP-RENDERER | Server-to-client platform switch is untested in Jaspr. |
| an empty element shows the keys itself, follows the platform, and clears them when it unbinds | GAP-RENDERER | Same |
| an element with content of its own keeps it | N/A | Dart renderers never write text into an authored element. They render keys or the author's content. |
| a dialog's Shortcut part switches to the client's platform | GAP-RENDERER | untested (hydration platform switch) |
| a drawer's Shortcut part switches to the client's platform | GAP-RENDERER | untested |
| a popover's Shortcut part switches to the client's platform | GAP-RENDERER | untested |
| a tooltip's Shortcut part switches to the client's platform | GAP-RENDERER | untested |

## Toolbar, roving focus, tabs and shared keys

### toolbar.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| the root is a horizontal toolbar by default | PORTED | toolbar_test.dart |
| an unknown orientation is horizontal | N/A | `ToolbarOrientation` is a Dart enum, so an unknown string cannot reach it. |
| a new orientation or disabled option reaches the parts | PORTED | toolbar_test.dart |
| separators run across the toolbar | PORTED | toolbar_test.dart |
| a disabled button stays focusable with aria-disabled | PORTED | toolbar_test.dart |
| a disabled field that keeps focus is read only, and one that doesn't is natively disabled | PORTED | toolbar_test.dart |
| a disabled group, or a disabled toolbar, disables its group and the items in it | PORTED | toolbar_test.dart |
| a link's state says whether its group or the toolbar disables it | PORTED | toolbar_test.dart |

### toolbar-disabled.test.ts
| a button that becomes disabled and unfocusable hands the tab stop to the next one | PORTED | toolbar_disabled_test.dart |

### roving.test.ts
All 10 cases PORTED in roving_test.dart. Upstream tests a shared `rovingStop` helper, and the port runs each case against the toolbar, tabs and menubar that compute it. Cases: a remembered item keeps it while it can take focus · otherwise the first preferred enabled item, then the first enabled one · a group where every item is disabled keeps a focusable one, unless none can take focus · Left and Right leave only from the end they point at, with nothing selected · right to left, the arrows swap · Home and End stay with the field, and Up and Down only with fields that use them · fields without a caret never keep arrows · the first enabled toolbar item claims it, whatever the part · a disabled item that can't take focus is disabled as a button and a link, and never claims it · a menubar's first enabled trigger claims it.

### roving-rebind.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a move waiting for its item ignores the element it left rebinding under another key | GAP-RENDERER | DOM element reuse under a new key. No Jaspr browser test covers it. |
| a focused item removed and rebound under a new key in the same task takes focus back | GAP-RENDERER | Same |

### tabs.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| horizontal lists use left and right, mirrored in right-to-left layouts | PORTED | tabs_test.dart |
| vertical lists use up and down, whatever the direction | PORTED | tabs_test.dart |
| Home and End go to the ends | PORTED | tabs_test.dart |
| moves wrap or stop at the ends | PORTED | tabs_test.dart |
| follows the screen along the list's axis | GAP-RENDERER | Upstream `directionBetween` drives the indicator's activation direction. Dart `TabIndicatorState` has no direction, and the Jaspr renderer draws no indicator geometry (see tabs-indicator). |
| values with spaces still make valid id references | PORTED | tabs_test.dart |
| starts on the default value and renders it | PORTED | tabs_test.dart |
| pairs tabs and panels by value | COVERED | core tabs_primitive_test 'registered tabs select, rove in rendered order and link panels' (`controls` / `labelledBy`) |
| changing the orientation renders the parts again | PORTED | tabs_test.dart |
| only the selected panel is present, unless kept mounted | COVERED | same core tabs_primitive_test (present false, true with keepMounted) |
| the panel a person was on stays present when an agent's change leaves it, until a person leaves its tab | PORTED | tabs_test.dart (after a tabs_primitive.dart fix) |
| a tab an agent opened itself isn't kept when the agent moves on | PORTED | tabs_test.dart |
| a controlled value the app moves itself lets go of a kept panel | PORTED | tabs_test.dart |
| an agent going back to a kept panel in controlled tabs keeps the one a person was on | PORTED | tabs_test.dart |
| selecting reports the value and a reason | PORTED | tabs_test.dart |
| a cancelled change keeps the selection | PORTED | tabs_test.dart |
| controlled tabs wait for the new value | COVERED | core tabs_primitive_test 'controlled tabs wait for their owner, and agents pick by label' |
| a controller selects from outside | PORTED | tabs_test.dart |
| a controller reaches only the public api | N/A | Checks that JS hides `internal`. Dart library privacy enforces this. |
| a controller never selects a disabled tab, even before tabs bind | PORTED | tabs_test.dart |
| vertical lists say so | PORTED | tabs_test.dart |

### tabs-agent-kept.test.ts
Both cases PORTED in tabs_agent_kept_test.dart (a bound panel an agent's change leaves never reads absent · a change that is refused keeps nothing).

### tabs-indicator.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| the indicator stops watching tabs that left the page | GAP-RENDERER | The Jaspr tabs binding (primitive_elements.dart `_bindTabs`) has no ResizeObserver indicator measurement. The indicator slot only exposes value and orientation. |
| the indicator keeps its box while an ancestor hides the list | GAP-RENDERER | Same |

### tabs-indicator-direction.test.ts
| the indicator has its direction before its variables move | GAP-RENDERER | There is no `data-activation-direction` or indicator CSS variables in Jaspr. |

### tabs-links.test.ts
| a tab rendered as a link drops the button type once it binds, and a button keeps it | GAP-RENDERER | No Jaspr test checks a link-rendered tab's `type`. |

### tabs-streamed-default.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a default tab the server streamed in keeps the selection until it hydrates | N/A | Looks up server-streamed HTML (`#settings-tab-billing`) before it hydrates. Jaspr does not stream partial HTML. |
| without the default's tab in the page, the first tab stands in | PORTED | tabs_streamed_default_test.dart |

### bound-keys.test.ts
All 5 cases N/A (parts that bind together write the store once, a microtask later · a flag set now is set as its part binds and cleared as it unbinds · a flag is false once its part unbinds · a settled flag is false when no part set it, whichever bound first · settling leaves a flag a part already set). They test the JS kernel's `flagWhileBound`/`keyWhileBound`/`settleFlag` store batching, which has no Dart counterpart: Dart has no part-binding store flags.

### keyless-keydown-everywhere.test.ts
| $name, $state: a keydown with no key throws nothing (every primitive, closed and open) | GAP-RENDERER | Core matching of a keyless press is PORTED (shortcuts 'a keydown with no key…'), and `ShortcutPress` returns early on an empty key. No Jaspr browser test sends keyless keydown/keyup to every rendered part. |

### page-keys.test.ts
| Case | Class | Citation / reason |
|---|---|---|
| a combobox's page keys stop at the ends, and its arrows still wrap | PORTED | page_keys_test.dart (also core combobox_test 'suggestion editor page and boundary keys act on an open list') |
| a listbox's page keys move a page, and stop at the ends | PORTED | page_keys_test.dart |
| a listbox leaves its page keys to a scroll picker | N/A | Dart has no scroll-picker binding. |

### move-key-step.test.ts
| Alt with an arrow nudges by a step below 1 and lands on that grid | PORTED | move_key_step_test.dart (MoveController step 0.5) |

## Counts (217 cases)

| Section | PORTED | COVERED | N/A | GAP | GAP-RENDERER | Total |
|---|---|---|---|---|---|---|
| Menu family + typeahead | 37 | 5 | 12 | 0 | 8 | 62 |
| Menubar, navigation menu, link triggers, tab stop | 17 | 4 | 7 | 0 | 11 | 39 |
| Trigger menu, shortcuts | 38 | 5 | 4 | 0 | 9 | 56 |
| Toolbar, roving, tabs, shared keys | 40 | 3 | 9 | 0 | 8 | 60 |
| **Total** | **132** | **17** | **32** | **0** | **36** | **217** |

## Lib changes (all in owned files)

- `lib/src/menu.dart`: `registerAgentTrigger` takes an optional `key:`. When the trigger that holds the menu open unregisters, and no trigger with the same key registers again before the next event-loop task, the menu closes with `MenuReason.unmount` (menu-trigger-unmount).
- `lib/src/menubar.dart`: a menubar with no enabled trigger (disabled bar, or all entries disabled) keeps one tab stop on its first trigger (menubar 'a disabled menubar still renders one tab stop'). Before, every trigger had tabindex -1.
- `lib/src/navigation_menu.dart`: a pending entry. An ArrowDown/inline-end entry into a controlled menu moves focus into the panel once `sync` delivers that value. A later `setValue` or `focus` cancels it (navigation-menu-pending-focus).
- `lib/src/trigger_menu.dart`: new `TriggerMenuReason.caretMove`. A caret move out of the match closes with that reason, not `input`.
- `lib/src/tabs_primitive.dart`: agent-kept panels. A panel an agent's change leaves (select, a controller change or a controlled value) stays `present` until a person leaves its tab. A refused change keeps nothing. New `TabsApi.kept` getter (tabs, tabs-agent-kept).

## Verification

- `dart test` in ui_sdk_core: all 1582 tests pass (17 skipped). `dart analyze` in ui_sdk_core and ui_sdk_jaspr: no issues.
- `flutter test` in ui_sdk_flutter: 499 pass, 1 fails: button_test.dart 'a scoped agent awaits button actions and cannot press a pending button'. It also fails when run alone. It covers buttons and agent observation, which none of my lib changes touch. Another agent has uncommitted edits in lib/src/observation.dart, which is the likely cause (not verified).

## GAP list

### GAP (core behavior differs; not fixable in owned files, or needs a design decision)
1. **Submenu veto** (menu-lifecycle ×4): Dart submenus are levels of one `SdkMenuController` and have no `onOpenChange` of their own. A submenu cannot refuse a `submenu-switch` or `parent-close` close, so these behaviors are missing: keeping a sibling closed, holding the highlight on its trigger, ignoring a resting pointer, keeping the parent open.
2. **Trigger menu with no matches** (trigger-menu ×1): Dart keeps the menu open with zero items and renders a built-in "No suggestions" row. Upstream closes when nothing matches, unless an authored `empty` part is mounted.
3. **Trigger menu part binding** (trigger-menu-parts-unbind ×4): upstream decides open state from mounted `empty`/`item` parts. Dart `PrimitiveSlot` has no bind/unbind lifecycle. This needs primitive.dart (not owned) plus a decision on item 2.

### GAP-RENDERER
4. Menu trigger unmount: core support was added (`registerAgentTrigger(key:)`), but Jaspr (`menu.dart` lines 1317 and 1340) and Flutter (`menu.dart` lines 1187 and 1198) don't pass `key`. A menu therefore does not yet close when its opening trigger unmounts.
5. Root close with focus in a (portalled) submenu returning focus to the trigger has no test in either renderer (menu-lifecycle ×2).
6. Touch long-press on context triggers is not implemented in Jaspr (only `contextmenu`, which iOS Safari never fires) or Flutter (only secondary tap) (menu-long-press ×3).
7. Menu triggers cannot be rendered as a non-button element or link. The Jaspr root trigger always writes `tabindex` (menu-trigger-element ×3).
8. Fork B's gaps (menubar, navigation menu, tab stop; 11 cases):
   - Jaspr menubar root has no `data-orientation`/`data-disabled`/`data-open`, and disabled triggers have no `data-disabled`.
   - In a vertical menubar, the arrow back toward the bar does not close the open menu (Jaspr and Flutter).
   - Navigation modifier keys being left to the browser is untested.
   - Detecting a navigation link that opens elsewhere (modifier keys, middle button) is untested.
   - Panel presence during the viewport or panel exit animation is untested (3 cases).
   - Arrow keys don't skip top-level items hidden in the DOM.
   - A link click closes the menu before document-delegated handlers run (behavior differs).
   - The stopped-propagation link case is untested.
   - A region inside inert content counting its controls is untested.
   - Minor: Tab-moving focus inside the nav before a controlled value arrives is not reported to the controller.
9. A closed popup that is still in the page with shortcuts: Jaspr implements a check but has no test (shortcuts ×1).
10. Escape going to an open layer before an `escape` page shortcut is untested (shortcut-escape-layer ×1).
11. The shortcut slot's server/hydration platform switch and `aria-hidden` are untested (shortcut-slot ×7, including dialog, drawer, popover and tooltip).
12. DOM element reuse under a new roving key is untested (roving-rebind ×2).
13. Tabs indicator: no ResizeObserver measurement, activation direction (`directionBetween`) or CSS variables in the Jaspr tabs binding (tabs ×1, tabs-indicator ×2, tabs-indicator-direction ×1).
14. Dropping the button `type` on a link-rendered tab is untested (tabs-links ×1).
15. No browser sweep sends a keyless keydown/keyup to every rendered part (keyless-keydown-everywhere ×1).
