# Upstream core exports without a same-named Dart symbol

The 137 public exports of upstream `packages/core/src/index.ts`, `testing.ts` and `renderer.ts` that have no Dart symbol of the same name, each matched to its Dart counterpart.

- **MAPPED**: the behavior exists under another name or shape (class, controller, part or method).
- **IMPLEMENTED**: was missing; added with a test (`packages/ui_sdk_core/test/upstream/exports_gaps_test.dart`, `packages/ui_sdk_jaspr/test/exports_gaps_browser_test.dart`, `packages/ui_sdk_jaspr/test/field_outside_gaps_browser_test.dart`).
- **N/A**: plumbing that only a JS framework adapter or custom-element build needs; the reason says why.

Totals: 103 mapped, 12 implemented, 22 N/A.

| Upstream export | Class | Dart symbol / file, or reason |
| --- | --- | --- |
| `applyAttrs` | N/A | JS adapters' live attribute channel that writes and later removes attributes on an element a framework also owns; Jaspr's DOM diff owns every attribute it renders, so there is no second writer to reconcile |
| `attachFormInternals` | N/A | ElementInternals plumbing for the form-associated custom elements of `@ui-sdk/web`; Dart has no custom-element adapter, and Jaspr submits through native hidden inputs (`formInput`/`valueInput` parts) |
| `bindElementInternals` | N/A | ElementInternals plumbing for the form-associated custom elements of `@ui-sdk/web`; Dart has no custom-element adapter, and Jaspr submits through native hidden inputs (`formInput`/`valueInput` parts) |
| `bindPersistentLayer` | MAPPED | Jaspr `bindPersistentLayer` (packages/ui_sdk_jaspr/lib/src/dialog_layer.dart); Flutter `PersistentOverlay.attach` (packages/ui_sdk_flutter/lib/src/persistent_overlay.dart) |
| `byCell` | N/A | a `selects` reader that narrows which cell slots a JS adapter re-renders; Dart primitives have no `selects` subscription API (parts re-resolve on notify and Jaspr diffs the result). Grid focus itself is `GridFocus` (packages/ui_sdk_core/lib/src/grid_focus.dart) |
| `byCellRange` | N/A | same as `byCell`: a `selects` reader for render narrowing; the range itself is `CellRangeController` (packages/ui_sdk_core/lib/src/cell_range.dart) |
| `canceledAction` | N/A | a Symbol a `@ui-sdk/web` custom element returns when a listener prevented its `action` DOM event; Dart renderers call actions directly (`ButtonAction`, packages/ui_sdk_core/lib/src/action.dart) |
| `checkFieldOutside` | N/A | development console warning from JS adapters for a field part rendered outside a field; in Dart a primitive part outside its host throws a `StateError` in every build (`SdkPrimitivePart`, packages/ui_sdk_jaspr/lib/src/primitive.dart), and `SdkLabel` (packages/ui_sdk_jaspr/lib/src/label.dart) resolves its control |
| `checkServer` | N/A | JS testing helper that mounts a primitive with no DOM, clock or randomness; Dart core primitives cannot reach a DOM at all (pure Dart package), and server rendering is tested by Jaspr `*_server_test.dart` files |
| `checkedAttrs` | IMPLEMENTED | `checkedAttrs(CheckState)` (packages/ui_sdk_core/lib/src/attrs.dart) |
| `comboboxArrow` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.arrow` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `comboboxChips` | MAPPED | the feature split is a JS bundle-size device; the parts are built in: `ComboboxParts.chips` / `chip` / `chipRemove` / `chipsOverflow` (packages/ui_sdk_core/lib/src/combobox_primitive.dart), over `ComboboxController` chip removal and navigation (packages/ui_sdk_core/lib/src/combobox.dart) |
| `comboboxClear` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.clear` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `comboboxCreate` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.create` (packages/ui_sdk_core/lib/src/combobox_primitive.dart), offered by `onCreate` / `createLabel` (packages/ui_sdk_core/lib/src/combobox.dart) |
| `comboboxEmpty` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.empty` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `comboboxItemIcons` | MAPPED | `ComboboxParts.itemIcon` / `valueIcon` (packages/ui_sdk_core/lib/src/combobox_primitive.dart), `ItemIcons` (packages/ui_sdk_core/lib/src/item_icons.dart) |
| `comboboxItemIndicator` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.itemIndicator` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `comboboxItemText` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.itemText` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `comboboxSelectAll` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.selectAll` (packages/ui_sdk_core/lib/src/combobox_primitive.dart), with rows from `selectAllLabel` / `groupSelectAllLabel` (packages/ui_sdk_core/lib/src/combobox.dart) |
| `comboboxStatus` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.status` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `comboboxTrigger` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.trigger` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `comboboxValue` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `ComboboxParts.value` (packages/ui_sdk_core/lib/src/combobox_primitive.dart) |
| `createArea` | MAPPED | `AreaController` (packages/ui_sdk_core/lib/src/area.dart) |
| `createAutoScroll` | MAPPED | `DragAutoScroller` (packages/ui_sdk_core/lib/src/auto_scroll.dart), Jaspr `SdkDragAutoScroller` (packages/ui_sdk_jaspr/lib/src/auto_scroll.dart) |
| `createCellRange` | MAPPED | `CellRangeController` (packages/ui_sdk_core/lib/src/cell_range.dart) |
| `createChange` | MAPPED | `PrimitiveContext.change` / `changeField` / `changeWithDetails` (packages/ui_sdk_core/lib/src/primitive.dart) |
| `createCommit` | MAPPED | per-controller `onCommit` callbacks, e.g. `SliderController.commit`/`onCommit` (packages/ui_sdk_core/lib/src/slider.dart), `onCommit` in packages/ui_sdk_core/lib/src/resizable.dart |
| `createConnect` | MAPPED | `ConnectController` (packages/ui_sdk_core/lib/src/connect.dart) |
| `createController` | MAPPED | typed controller classes passed as `controller:`, e.g. `DialogController` (packages/ui_sdk_core/lib/src/dialog.dart), `SdkPopoverController` (packages/ui_sdk_core/lib/src/popover_primitive.dart) |
| `createFocusRecovery` | MAPPED | `FocusRecovery` (packages/ui_sdk_core/lib/src/focus_recovery.dart) |
| `createGridFocus` | MAPPED | `GridFocus` (packages/ui_sdk_core/lib/src/grid_focus.dart) |
| `createInlineEdit` | MAPPED | `InlineEdit` (packages/ui_sdk_core/lib/src/inline_edit.dart) |
| `createInputHistory` | MAPPED | `InputHistory` (packages/ui_sdk_core/lib/src/input_history.dart) |
| `createLasso` | MAPPED | `LassoController` (packages/ui_sdk_core/lib/src/lasso.dart) |
| `createListSnapshots` | N/A | replaces Vue `reactive` / Svelte `$state` / Solid store arrays mutated in place with comparable copies; Dart options take plain lists |
| `createMove` | MAPPED | `MoveController` (packages/ui_sdk_core/lib/src/move.dart) |
| `createPopup` | MAPPED | `popupPrimitive(name, preset)` with `PopupApi` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `createPreview` | MAPPED | `OptionPreview` (packages/ui_sdk_core/lib/src/option_preview.dart) |
| `createReorder` | MAPPED | `ReorderController` (packages/ui_sdk_core/lib/src/reorder.dart) |
| `createResize` | MAPPED | `ResizeController` (packages/ui_sdk_core/lib/src/resize.dart) |
| `createRovingFocus` | MAPPED | `RovingFocus` (packages/ui_sdk_core/lib/src/roving_focus.dart) |
| `createSelection` | MAPPED | `SelectionModel` (packages/ui_sdk_core/lib/src/selection_model.dart) |
| `createSpans` | MAPPED | `SpansController` (packages/ui_sdk_core/lib/src/span_controller.dart) |
| `createStickToBottom` | MAPPED | `StickToBottom` (packages/ui_sdk_core/lib/src/stick_to_bottom.dart), Jaspr `connectStickToBottom` |
| `createSwipeActions` | MAPPED | `SwipeActionsController` (packages/ui_sdk_core/lib/src/swipe_actions.dart) |
| `createTransfer` | MAPPED | `TransferController` (packages/ui_sdk_core/lib/src/transfer.dart) |
| `createTreeCollection` | MAPPED | `TreeController` (packages/ui_sdk_core/lib/src/tree.dart): item index, `visible`, expansion |
| `createTreeReorder` | MAPPED | `TreeReorderController` (packages/ui_sdk_core/lib/src/tree_reorder.dart) |
| `createTypeahead` | MAPPED | `Typeahead` (packages/ui_sdk_core/lib/src/typeahead.dart) |
| `createUndoStack` | MAPPED | `UndoStack` (packages/ui_sdk_core/lib/src/undo_stack.dart) |
| `createViewport` | MAPPED | `CanvasViewportController` (packages/ui_sdk_core/lib/src/canvas_viewport.dart) |
| `createVirtualizer` | MAPPED | `Virtualizer` (packages/ui_sdk_core/lib/src/virtualizer.dart) |
| `definePrimitive` | MAPPED | `PrimitiveDefinition` (packages/ui_sdk_core/lib/src/primitive.dart) |
| `directNames` | N/A | names of attributes core keeps current on an element a JS framework rendered (the live channel); Jaspr renders every attribute itself |
| `elementMoved` | N/A | ElementInternals plumbing for the form-associated custom elements of `@ui-sdk/web`; Dart has no custom-element adapter, and Jaspr submits through native hidden inputs (`formInput`/`valueInput` parts) |
| `fieldControlId` | MAPPED | `FieldLabelState.controlId` (packages/ui_sdk_core/lib/src/field_primitive.dart); the Dart control takes the field id itself rather than `<id>-control` |
| `fieldOutsideAttrs` | MAPPED | `SdkPrimitivePart` with a field slot and no host, via `FieldOutsideScope` / `SdkDomPart` writing `data-slot="field-<slot>"` (packages/ui_sdk_jaspr/lib/src/primitive.dart, packages/ui_sdk_jaspr/lib/src/dom_part.dart); core `fieldOutsideAttrs` (packages/ui_sdk_core/lib/src/field_primitive.dart) |
| `fieldOutsideErrorShown` | MAPPED | `SdkPrimitivePart(slot: 'error')` outside a field renders only for a true `match` (packages/ui_sdk_jaspr/lib/src/primitive.dart); core `fieldOutsideErrorShown` (packages/ui_sdk_core/lib/src/field_primitive.dart) |
| `fieldOutsideState` | MAPPED | props `SdkPrimitivePart` hands its builder outside a field (packages/ui_sdk_jaspr/lib/src/primitive.dart); core `fieldOutsideState` (packages/ui_sdk_core/lib/src/field_primitive.dart) |
| `fileKey` | IMPLEMENTED | `fileKey(Object)` (packages/ui_sdk_core/lib/src/file_input.dart) |
| `flattenData` | MAPPED | `flattenListData` (packages/ui_sdk_core/lib/src/list_data.dart) |
| `formCallback` | N/A | ElementInternals plumbing for the form-associated custom elements of `@ui-sdk/web`; Dart has no custom-element adapter, and Jaspr submits through native hidden inputs (`formInput`/`valueInput` parts) |
| `idPart` | IMPLEMENTED | `idPart` (packages/ui_sdk_core/lib/src/attrs.dart), now used by `listboxOptionId` |
| `inDocumentOrder` | MAPPED | document-order comparison in packages/ui_sdk_jaspr/lib/src/dom_tree.dart and packages/ui_sdk_jaspr/lib/src/primitive_elements.dart (`compareDocumentPosition`) |
| `initialApple` | MAPPED | `isApple()` (packages/ui_sdk_jaspr/lib/src/env.dart): false on the server, the browser platform on the client |
| `isApple` | MAPPED | `isApple()` (packages/ui_sdk_jaspr/lib/src/env.dart; was `appleShortcuts` in packages/ui_sdk_jaspr/lib/src/shortcuts.dart, which now delegates to it) |
| `isDismissal` | IMPLEMENTED | `isDismissal(PopupReason)` (packages/ui_sdk_core/lib/src/dialog.dart) |
| `isFocusFromKeyboard` | MAPPED | `InputSource.focusFromKeyboard` (packages/ui_sdk_jaspr/lib/src/input_source.dart) |
| `isPromise` | N/A | Dart checks `is Future` in the language; `awaitsAction` (packages/ui_sdk_core/lib/src/action.dart) plays the "not a popup result" part |
| `isRTL` | IMPLEMENTED | `isRtl(Element?)` (packages/ui_sdk_jaspr/lib/src/env.dart) |
| `isTypeaheadKey` | IMPLEMENTED | `isTypeaheadKey(key, ctrl:, meta:, alt:)` (packages/ui_sdk_core/lib/src/typeahead.dart) |
| `labelOf` | MAPPED | `typeaheadLabel` (packages/ui_sdk_jaspr/lib/src/dom_tree.dart) |
| `madeLabel` | N/A | JS adapters merging an author `aria-labelledby` with ids ui-sdk made; Dart parts resolve labels from typed state (`labelledBy` fields) with no author attribute merge |
| `markAuthored` | N/A | part of the JS live attribute channel (see `applyAttrs`) |
| `menuCheckable` | MAPPED | the feature split is a JS bundle-size device; the parts are built in: `MenuParts.checkboxItem` / `radioGroup` / `radioItem` / `itemIndicator` (packages/ui_sdk_core/lib/src/menu_primitive.dart), over `MenuEntryKind.checkbox` / `radio` entries (packages/ui_sdk_core/lib/src/menu.dart) |
| `menuContextTrigger` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `MenuParts.contextTrigger` (packages/ui_sdk_core/lib/src/menu_primitive.dart), and `SdkMenu(contextTrigger: true)` (packages/ui_sdk_jaspr/lib/src/menu.dart), opening with `MenuReason.contextTrigger` (packages/ui_sdk_core/lib/src/menu.dart) |
| `menuItemIcons` | MAPPED | `MenuParts.itemIcon` (packages/ui_sdk_core/lib/src/menu_primitive.dart) |
| `noteEarlyText` | N/A | records text typed before a JS framework hydrates; Jaspr's client takes over its own server markup without that window |
| `openAttrs` | IMPLEMENTED | `openAttrs(bool)` (packages/ui_sdk_core/lib/src/attrs.dart) |
| `pageItems` | MAPPED | `CommandController.pages` / `items` page stack (packages/ui_sdk_core/lib/src/command.dart) |
| `parseRange` | IMPLEMENTED | `parseRange(String)` (packages/ui_sdk_core/lib/src/number_parse.dart) |
| `partAttrs` | MAPPED | `PrimitiveInstance.resolvePart` / `MountedPrimitivePart.update` (packages/ui_sdk_core/lib/src/primitive.dart) |
| `partPresent` | MAPPED | typed part state, e.g. `PopupBackdropState.hidden`, resolved by `PrimitiveInstance.resolvePart` (packages/ui_sdk_core/lib/src/primitive.dart) |
| `partState` | MAPPED | `PrimitiveSlot.resolve` / `PrimitivePartProps` (packages/ui_sdk_core/lib/src/primitive.dart) |
| `popupArrow` | IMPLEMENTED | `PopupParts.arrow` / `PopupArrowState` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupBackdrop` | IMPLEMENTED | `PopupParts.backdrop` / `PopupBackdropState` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupClose` | MAPPED | `PopupParts.close` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupContent` | MAPPED | `PopupParts.content` / `PopupContentState` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupDescription` | MAPPED | `PopupParts.description` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupSlots` | MAPPED | `PopupParts` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupState` | MAPPED | `PopupState` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupTitle` | MAPPED | `PopupParts.title` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `popupTrigger` | MAPPED | `PopupParts.trigger` / `PopupTriggerProps` (packages/ui_sdk_core/lib/src/popup_presets.dart) |
| `portalTarget` | MAPPED | `SdkPortal` (packages/ui_sdk_jaspr/lib/src/portal_client.dart, portal_server.dart) |
| `releaseAttrs` | N/A | part of the JS live attribute channel (see `applyAttrs`) |
| `renderStaticHtml` | MAPPED | `SdkTokenInput` renders its editor on the server itself (packages/ui_sdk_jaspr/lib/src/token_input.dart) |
| `renderVersion` | N/A | snapshot number for `useSyncExternalStore`-style JS adapters; Dart renderers rebuild on `PrimitiveContext` notifications, and `setState` already skips equal states |
| `renderedAt` | MAPPED | Jaspr `SdkPortal` (packages/ui_sdk_jaspr/lib/src/portal_client.dart) keeps a moved node's logical parent in the component tree, so a nested popup finds its parent there instead of through a recorded DOM place |
| `reorderMessage` | MAPPED | `ReorderMessage.describe` (packages/ui_sdk_core/lib/src/reorder.dart) |
| `runBindWrites` | N/A | flushes DOM writes deferred until a JS framework binds refs; Jaspr writes attributes in its own render |
| `sameSlotState` | MAPPED | `sameObservedValue` (packages/ui_sdk_core/lib/src/observed_value.dart) |
| `sameValue` | MAPPED | `TokenInputController._sameValue` (packages/ui_sdk_core/lib/src/token_input.dart) |
| `schemaOf` | MAPPED | `PrimitiveDefinition.schema` / `primitiveSchemas` (packages/ui_sdk_core/lib/src/primitive_schema.dart) |
| `selectAllKey` | MAPPED | select-all keys `__select-all__[:group]` (packages/ui_sdk_core/lib/src/select.dart) |
| `selectArrow` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.arrow` (packages/ui_sdk_core/lib/src/select_primitive.dart) |
| `selectClear` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.clear` (packages/ui_sdk_core/lib/src/select_primitive.dart) |
| `selectEmpty` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.empty` (packages/ui_sdk_core/lib/src/select_primitive.dart) |
| `selectItemIcons` | MAPPED | `SelectParts.itemIcon` / `valueIcon` (packages/ui_sdk_core/lib/src/select_primitive.dart) |
| `selectItemIndicator` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.itemIndicator` (packages/ui_sdk_core/lib/src/select_primitive.dart) |
| `selectItemText` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.itemText` (packages/ui_sdk_core/lib/src/select_primitive.dart) |
| `selectSearch` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.list` / `input` (packages/ui_sdk_core/lib/src/select_primitive.dart), searching through the `SelectController` query (packages/ui_sdk_core/lib/src/select.dart) |
| `selectSelectAll` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.selectAll` (packages/ui_sdk_core/lib/src/select_primitive.dart), with rows from `selectAllLabel` / `groupSelectAllLabel` (packages/ui_sdk_core/lib/src/select.dart) |
| `selectStatus` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `SelectParts.status` (packages/ui_sdk_core/lib/src/select_primitive.dart) |
| `selectedKeys` | N/A | the keys a JS part `selects` on for render narrowing (see `byCell`) |
| `setPlatform` | IMPLEMENTED | `setPlatform(ShortcutPlatform?)` (packages/ui_sdk_jaspr/lib/src/env.dart) |
| `settleDraft` | MAPPED | `DraftMove` (packages/ui_sdk_core/lib/src/draft_move.dart) |
| `sourceOf` | MAPPED | `InputSource.ofEvent` (packages/ui_sdk_jaspr/lib/src/input_source.dart), `currentChangeSource` (packages/ui_sdk_core/lib/src/change_source.dart) |
| `spansMessage` | MAPPED | `SpanMessage.describe` (packages/ui_sdk_core/lib/src/span_controller.dart) |
| `supportsTopLayer` | IMPLEMENTED | `supportsTopLayer()` (packages/ui_sdk_jaspr/lib/src/env.dart) |
| `tabsIndicator` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `TabsParts.indicator` (packages/ui_sdk_core/lib/src/tabs_primitive.dart) |
| `tabsItemIcons` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `TabsParts.tabIcon` (packages/ui_sdk_core/lib/src/tabs_primitive.dart) |
| `takeOwnId` | MAPPED | `MountedPrimitivePart` id resolution, where an author `id` replaces the generated one (packages/ui_sdk_core/lib/src/primitive.dart) |
| `toasterInternals` | MAPPED | `Toaster` region registration / `hasRegion` (packages/ui_sdk_core/lib/src/toast.dart) |
| `toggleTreeChecked` | MAPPED | `TreeController.toggleCheck` (packages/ui_sdk_core/lib/src/tree.dart) |
| `tooltipArrow` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `PopoverParts.arrow` of `tooltipPrimitive` (packages/ui_sdk_core/lib/src/popover_primitive.dart) |
| `tooltipShortcut` | MAPPED | the feature split is a JS bundle-size device; the part is built in: `PopoverParts.shortcut` of `tooltipPrimitive` (packages/ui_sdk_core/lib/src/popover_primitive.dart) |
| `transferMessage` | MAPPED | `TransferMessage.describe` (packages/ui_sdk_core/lib/src/transfer.dart) |
| `treeCheckedStates` | MAPPED | `TreeController.checkState`, from one pass over the tree (packages/ui_sdk_core/lib/src/tree.dart) |
| `treeDataNodes` | MAPPED | `TreeController` indexing of `TreeItem` children (packages/ui_sdk_core/lib/src/tree.dart) |
| `treeReorderMessage` | MAPPED | `TreeReorderMessage.describe` (packages/ui_sdk_core/lib/src/tree_reorder.dart) |
| `unwatched` | N/A | defers side effects for instances React StrictMode creates and throws away during render; Jaspr and Flutter states create their instance once in `initState` |
| `validityChanged` | MAPPED | `onValidityChange` / `setComponentValidity` (packages/ui_sdk_jaspr/lib/src/component_validity.dart) |
| `visibleTreeRows` | MAPPED | `TreeWindow.rows` / `TreeController.visible` (packages/ui_sdk_core/lib/src/tree.dart) |
| `warn` | N/A | central development logger with an inspector hook; Dart emits debug-only warnings inline from `assert` blocks (e.g. packages/ui_sdk_core/lib/src/command.dart, shortcuts.dart) |
| `writeFromScript` | MAPPED | value-setter interception in packages/ui_sdk_jaspr/lib/src/text_value_writes.dart |
| `writeStyle` | MAPPED | `ensure*Style` helpers (packages/ui_sdk_jaspr/lib/src/part_styles.dart) |
| `yieldToAuthor` | MAPPED | `SdkPrimitivePart` attribute merge, explicit properties over attributes (packages/ui_sdk_jaspr/lib/src/primitive.dart) |
