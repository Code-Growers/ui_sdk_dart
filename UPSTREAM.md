# Upstream public component catalogue

Generated from the runtime exports of the pinned @ui-sdk/core package at `4f2cdaf3f49269d88ef98f05ed3e6a10c6364e0a`. Each row lists one public primitive. Parentheses list the properties declared by a slot. Slots include those of the optional parts the renderer entry ships as features, like `tooltipArrow`. See [port coverage](COVERAGE.md) for implementation status.

| Entry point | Primitive | Options | Slots |
| --- | --- | --- | --- |
| accordion | accordion | value, defaultValue, onValueChange, multiple, collapsible, disabled, keepMounted, hiddenUntilFound, controller | root · item(value, disabled, onOpenChange, onOpenChangeComplete) · header(value) · trigger(value, disabled) · panel(value, keepMounted, hiddenUntilFound) |
| alert-dialog | alertDialog | container, open, defaultOpen, onOpenChangeComplete, dismissible, onDismissAttempt, persistentElements, pendingAnnouncement, onOpenChange, onPayloadChange, controller | trigger(id, disabled, focusableWhenDisabled, payload, shortcut) · backdrop · content(container, initialFocus, finalFocus, keepMounted, inline) · title · description · close(id, value, action) · shortcut(shortcut) |
| autocomplete | autocomplete | container, value, defaultValue, onValueChange, open, defaultOpen, onOpenChange, onOpenChangeComplete, onSubmit, items, emptyItems, filter, inlineComplete, autoHighlight, openOnFocus, submitOnSelect, status, onHighlight, onLoadMore, announcement, loop, modal, presentation, disabled, readOnly, required, name, form, controller, dismissible, onDismissAttempt | label · input · trigger · clear(keepMounted) · content(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, container, anchor, keepMounted) · viewport · header · list · item(value, label, keywords, disabled, index, group) · item-text(text, write, id) · item-icon(mirror, id, item) · group(id) · group-label(id, group) · separator · empty(stash) · status · arrow |
| avatar | avatar | onLoadingStatusChange, fallbackDelay | root · image · fallback(delay) |
| button | button | disabled, focusableWhenDisabled, type, pendingAnnouncement, action | root |
| calendar | calendar | mode, value, defaultValue, onValueChange, onMonthChange, month, defaultMonth, min, max, unavailable, disabled, readOnly, deselectable, onFocusedChange, onAnchorChange, months, pageBy, locale, weekStartsOn, weekdayFormat, monthFormat, fixedWeeks, showOutsideDays, today, timeZone, minDays, maxDays, allowUnavailable, controller | root · heading · previous · next · month-select · year-select · grid(offset) · weekdays · weekday(index) · week · day(value, offset) |
| carousel | carousel | page, defaultPage, onPageChange, onPageChangeComplete, playing, defaultPlaying, onPlayingChange, interval, orientation, align, slidesPerPage, loop, skipSnaps, dragFree, drag, disabled, controller | root · viewport · content · item(id) · previous · next · indicator-group · indicator(page, id) · play-toggle |
| checkbox | checkbox | checked, defaultChecked, onCheckedChange, disabled, readOnly, required, name, value, form, controller, parent, group, groupValue | root · input · indicator(keepMounted) |
| checkbox | checkboxGroup | value, defaultValue, onValueChange, allValues, disabled, readOnly, required, name, form, controller | group · group-input |
| collapsible | collapsible | open, defaultOpen, onOpenChange, onOpenChangeComplete, disabled, controller | root · trigger · panel(keepMounted, hiddenUntilFound) |
| color-picker | colorPicker | value, defaultValue, onValueChange, onValueCommit, space, format, gamut, disabled, readOnly, required, name, form, controller | root · area(x, y) · area-thumb(x, y) · area-canvas(x, y) · slider(id, channel, orientation) · slider-thumb(id, channel, orientation) · input · channel-input(id, channel) · swatch · eye-dropper · swatches · swatch-item(value) · hidden-input |
| combobox | combobox | container, value, defaultValue, onValueChange, query, defaultQuery, onQueryChange, open, defaultOpen, onOpenChange, onOpenChangeComplete, multiple, maxSelected, pendingAnnouncement, items, emptyItems, filter, itemToValue, itemToLabel, isItemEqualToValue, autoHighlight, keepQuery, allowCustomValue, status, onHighlight, onLoadMore, announcement, loop, modal, presentation, disabled, readOnly, required, name, form, controller, dismissible, onDismissAttempt | root · label · input · content(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, container, anchor, keepMounted) · viewport · header · list · item(label, keywords, disabled, index, value, group) · group(id) · group-label(id, group) · separator · form-input · value-input(value) · arrow · chips · chip(value) · chip-remove(value) · chips-overflow(text) · clear(keepMounted) · create(onCreate, minLength, text) · empty(stash) · item-icon(mirror, id, item) · value-icon · item-indicator(item, keepMounted, id) · item-text(text, write, id) · select-all · status · trigger · value(maxLabels, getMoreLabel) |
| command | command | value, defaultValue, onValueChange, query, defaultQuery, onQueryChange, pages, defaultPages, onPagesChange, onAction, pendingAnnouncement, items, emptyItems, filter, autoHighlight, loop, status, onLoadMore, announcement, controller | root · input · list · item(value, label, keywords, disabled, shortcut, page, index, onSelect, group, inPage, data) · item-text(text, write, id) · item-icon(mirror, id, item) · group(id) · group-label(id, group) · separator · empty(stash) · status · page(value) · shortcut(shortcut) |
| date-input | dateInput | value, defaultValue, onValueChange, granularity, hourCycle, min, max, unavailable, locale, disabled, readOnly, required, name, form, controller | root · segment(segment) · hidden-input |
| date-picker | datePicker | month, defaultMonth, min, max, unavailable, disabled, readOnly, months, pageBy, locale, weekStartsOn, weekdayFormat, monthFormat, fixedWeeks, showOutsideDays, today, timeZone, minDays, maxDays, allowUnavailable, container, mode, value, defaultValue, onValueChange, onMonthChange, open, defaultOpen, onOpenChange, onOpenChangeComplete, closeOnSelect, presentation, name, startName, endName, form, required, controller, dismissible, onDismissAttempt | root · input(end) · hidden-input(end) · trigger · content(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, container, anchor, finalFocus, keepMounted) · viewport · hint · clear · preset(value) · heading · previous · next · month-select · year-select · grid(offset) · weekdays · weekday(index) · week · day(value, offset) |
| dialog | alertDialog | container, open, defaultOpen, onOpenChangeComplete, dismissible, onDismissAttempt, persistentElements, pendingAnnouncement, onOpenChange, onPayloadChange, controller | trigger(id, disabled, focusableWhenDisabled, payload, shortcut) · backdrop · content(container, initialFocus, finalFocus, keepMounted, inline) · title · description · close(id, value, action) · shortcut(shortcut) |
| dialog | dialog | container, open, defaultOpen, onOpenChangeComplete, dismissible, onDismissAttempt, persistentElements, pendingAnnouncement, onOpenChange, onPayloadChange, modal, closeOnOutsidePress, presentation, controller | trigger(id, disabled, focusableWhenDisabled, payload, shortcut) · backdrop · content(container, initialFocus, finalFocus, keepMounted, inline) · title · description · close(id, value, action) · shortcut(shortcut) · viewport(placed, keepMounted) |
| drawer | drawer | container, open, defaultOpen, onOpenChangeComplete, dismissible, onDismissAttempt, persistentElements, pendingAnnouncement, onOpenChange, onPayloadChange, modal, closeOnOutsidePress, controller, snapPoints, snapPoint, defaultSnapPoint, onSnapPointChange, side, modalAbove, driver, expandOnScroll, physics, themeColor, preventEdgeSwipe | trigger(id, disabled, focusableWhenDisabled, payload, shortcut) · title · description · close(id, value, action) · shortcut(shortcut) · backdrop · viewport · content(container, initialFocus, finalFocus, keepMounted) · handle · outlet(id, keyframes) |
| field | field | name, disabled, invalid | root · label(id) · description(id, value) · error(id, match, value) · control(id, describedBy, label) |
| field | fieldGroup |  | group |
| field | fieldSet | disabled | set · legend(id) · description(id, value) |
| file-input | fileInput | accept, maxFiles, maxSize, minSize, validate, value, defaultValue, onValueChange, onReject, multiple, directory, capture, name, form, required, disabled, announcement, controller | root · input · trigger · dropzone(target, pasteTarget, id) · list · item(file, value) · item-remove(file, value) |
| hover-card | hoverCard | container, open, defaultOpen, onOpenChange, onOpenChangeComplete, onPayloadChange, delay, closeDelay, disabled, controller | trigger(id, payload) · content(side, align, sideOffset, alignOffset, collisionPadding, container, arrowPadding, anchor, keepMounted) · arrow |
| image-cropper | imageCropper | src, crop, defaultCrop, onCropChange, onCropCommit, mode, aspectRatio, shape, minWidth, minHeight, maxZoom, disabled, controller | root · viewport · image · selection · grid · handle(id, position) · zoom · rotate · flip(id, direction) |
| input | input | value, defaultValue, onValueChange, controller | root(disabled, readOnly, required) |
| input | inputGroup |  | group · clear |
| input | textarea | value, defaultValue, onValueChange, controller, autoResize, onSubmit, submitShortcut | root(disabled, readOnly, required) |
| label | label |  | root |
| listbox | listbox | value, defaultValue, onValueChange, multiple, activation, deselectable, orientation, loop, virtualFocus, keepInView, items, itemToValue, isItemEqualToValue, onHighlight, disabled, readOnly, required, name, form, controller | root · item(value, label, disabled, index, group) · item-indicator(item, keepMounted, id) · item-icon(mirror, id, item) · group(id) · group-label(id, group) · separator · form-input · value-input(value) |
| menu | menu | container, open, defaultOpen, onOpenChange, onOpenChangeComplete, onPayloadChange, onAction, pendingAnnouncement, onCheckedChange, onValueChange, items, itemShortcuts, loop, delay, presentation, controller, modal, dismissible, onDismissAttempt, parent, menubar | trigger(id, disabled, focusableWhenDisabled, payload, shortcut) · content(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, container, anchor, finalFocus, keepMounted) · viewport · item(id, value, label, disabled, destructive, shortcut, closeOnSelect, onSelect) · group(id) · group-label(group) · separator · shortcut · arrow · checkbox-item(value, label, disabled, checked, defaultChecked, onCheckedChange, closeOnSelect) · radio-group(name, unnamed, value, defaultValue, onValueChange) · radio-item(group, value, label, disabled, closeOnSelect) · item-indicator(id, item, itemKey, group, keepMounted) · context-trigger(id, disabled, payload) · item-icon(mirror, id, item) |
| menubar | menubar | orientation, loop, disabled, modal, controller | root |
| meter | meter | min, max, format, locale, getValueLabel, value | root · track · indicator · label · value |
| navigation-menu | navigationMenu | container, value, defaultValue, onValueChange, onOpenChangeComplete, delay, closeDelay, openOnHover, closeOnSelect, orientation, controller, parent | root · list · item(value) · trigger(value, disabled) · content(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, anchor, container, value, keepMounted, hiddenUntilFound) · link(id, current, closeOnSelect) · link-icon(mirror, id, item) · viewport(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, anchor, container) · indicator(followHover) |
| number-input | numberInput | value, defaultValue, onValueChange, onValueCommit, min, max, step, largeStep, smallStep, format, locale, wheel, disabled, readOnly, required, name, form, controller, controlId | root · group · control · increment(disabled) · decrement(disabled) · scrub-area(orientation, pixelsPerStep) · scrub-area-cursor · hidden-input |
| otp-input | otpInput | value, defaultValue, onValueChange, onValueCommit, maxLength, pattern, inputMode, textAlign, autoComplete, disabled, readOnly, required, name, form, controller | root · control · group · slot(index) · separator |
| pagination | pagination | page, defaultPage, onPageChange, pageCount, total, pageSize, siblings, boundaries, getHref, disabled, controller | root · list · item · link(page) · previous · next · first · last · ellipsis |
| password-input | passwordInput | value, defaultValue, onValueChange, visible, defaultVisible, onVisibleChange, autoComplete, name, form, required, disabled, readOnly, controller, controlId | root · control(id) · toggle |
| popover | popover | container, open, defaultOpen, onOpenChange, onOpenChangeComplete, onPayloadChange, modal, openOnHover, delay, closeDelay, presentation, controller, dismissible, onDismissAttempt | trigger(id, disabled, focusableWhenDisabled, payload, shortcut) · content(side, align, sideOffset, alignOffset, collisionPadding, container, arrowPadding, anchor, initialFocus, finalFocus, keepMounted, inline) · viewport · title · description · close · arrow · shortcut(shortcut) |
| progress | progress | min, max, format, locale, getValueLabel, value | root · track · indicator · label · value |
| radio | radioGroup | value, defaultValue, onValueChange, disabled, readOnly, required, name, form, loop, controller | group · root(value, disabled) · input(value, disabled) · indicator(value, keepMounted) |
| rating | rating | value, defaultValue, onValueChange, max, step, deselectable, disabled, readOnly, required, name, form, loop, previewOnHover, getValueLabel, controller | root · item(index) · radio(value, disabled) · input(value, disabled) |
| resizable | resizable | layout, defaultLayout, onLayoutChange, onLayoutCommit, orientation, disabled, step, largeStep, autoSaveId, storage, controller | root · panel(id, defaultSize, minSize, maxSize, collapsible, collapsedSize) · handle(disabled, id) |
| scroll-area | scrollArea | type, scrollHideDelay, stickToEnd, controller | root · viewport · content · scrollbar(orientation) · thumb(orientation) · corner · scroll-to-end |
| segmented-control | segmentedControl | value, defaultValue, onValueChange, disabled, readOnly, required, name, form, loop, orientation, controller, toolbar | root · item(value, disabled) · input(value, disabled) · indicator(followHover) |
| select | select | container, value, defaultValue, onValueChange, open, defaultOpen, onOpenChange, onOpenChangeComplete, multiple, items, emptyItems, query, defaultQuery, onQueryChange, filter, status, onLoadMore, announcement, placeholder, itemToValue, itemToLabel, isItemEqualToValue, onHighlight, loop, virtualFocus, modal, presentation, disabled, readOnly, required, name, form, autoComplete, controller, dismissible, onDismissAttempt | root · label · trigger(disabled, named) · value(placeholder, maxLabels, getMoreLabel, text) · content(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, container, anchor, alignItemWithTrigger, initialFocus, finalFocus, keepMounted) · viewport · item(label, disabled, index, value, group) · group(id) · group-label(id, group) · separator · scroll-up-arrow · scroll-down-arrow · form-input · value-input(value) · arrow · clear(keepMounted) · empty(stash) · item-icon(mirror, id, item) · value-icon · item-indicator(item, keepMounted, id) · item-text(text, write, id) · list · input · select-all · status |
| separator | separator | orientation, decorative | root |
| slider | slider | value, defaultValue, onValueChange, onValueCommit, min, max, step, largeStep, minStepsBetweenThumbs, orientation, thumbAlignment, disabled, readOnly, required, name, form, format, locale, controller, thumbInputId | root · control · track · indicator · thumb(index) · thumb-input(index) · value · input |
| stepper | stepper | value, defaultValue, onValueChange, orientation, linear, loop, controller | root · list · item(value, disabled, completed) · trigger(value) · indicator(value) · separator(value) · title(value) · description(value) · panel(value, keepMounted) · previous · next |
| switch | switchPrimitive | checked, defaultChecked, onCheckedChange, disabled, readOnly, required, name, value, form, controller | root · input · thumb |
| tabs | tabs | value, defaultValue, onValueChange, orientation, activation, loop, hiddenUntilFound, controller | root · list · tab(value, disabled) · panel(value, keepMounted, hiddenUntilFound) · indicator(followHover) · tab-icon(mirror, id, item) |
| time-input | timeInput | value, defaultValue, onValueChange, granularity, hourCycle, min, max, locale, disabled, readOnly, required, name, form, controller | root · segment(segment) · hidden-input |
| timeline | timeline | orientation, loop, feed, busy, controller | root · item(value, status) · marker(value, status) · connector(value, status) · time(value, status) · title(value, status) · description(value, status) |
| toast | toastRegion | toaster, side, align, maxVisible, expanded, shortcut, pauseOnHover, pauseOnWindowBlur, pendingAnnouncement, placed, label | region · list · root · title(id) · description(id) · action(id, toast, onAction, dismiss) · close(id, toast, action) · progress(id) |
| toggle | toggle | pressed, defaultPressed, onPressedChange, value, disabled, focusableWhenDisabled, controller, group, groupValue, toolbar | root · icon(mirror, id, item) |
| toggle | toggleGroup | value, defaultValue, onValueChange, multiple, deselectable, disabled, orientation, loop, controller, toolbar | group |
| token-input | tokenInput | value, defaultValue, onValueChange, onSubmit, submitShortcut, tokenDeletion, copy, codec, getTokenDescription, history, disabled, readOnly, required, name, form, controller | root · editor(placeholder) · token(token) · token-remove(token) · form-input |
| toolbar | toolbar | orientation, loop, disabled, controller | root · button(id, disabled, focusableWhenDisabled, groupDisabled) · link(id, groupDisabled) · input(id, disabled, focusableWhenDisabled, groupDisabled) · group(id, disabled) · separator |
| tooltip | tooltip | container, open, defaultOpen, onOpenChange, onOpenChangeComplete, onPayloadChange, delay, closeDelay, disabled, toggleable, closeOnPress, type, shortcut, controller | trigger(id, payload) · content(side, align, sideOffset, alignOffset, collisionPadding, container, arrowPadding, anchor) · arrow · shortcut(shortcut) |
| tree | tree | items, paths, mode, value, defaultValue, onValueChange, activation, expanded, defaultExpanded, onExpandedChange, expandOnPress, checkable, checked, defaultChecked, onCheckedChange, checkStrategy, onAction, pendingAnnouncement, loadChildren, current, onHighlight, disabled, focusableWhenDisabled, keepMounted, hiddenUntilFound, announcement, controller | root · item(value, parent, branch, disabled, label) · label(value) · indicator(value) · checkbox(value) · group(value, keepMounted, hiddenUntilFound) |
| trigger-menu | triggerMenu | container, triggers, editor, open, onOpenChange, onOpenChangeComplete, onQueryChange, onSelect, pendingAnnouncement, status, autoHighlight, onHighlight, loop, shortcut, controller, dismissible, onDismissAttempt | input · content(side, align, sideOffset, alignOffset, collisionPadding, arrowPadding, container, anchor, keepMounted) · list · item(value, label, keywords, disabled, index, onSelect, group) · item-icon(mirror, id, item) · group(id) · group-label(id, group) · separator · empty(stash) · status(text) · hint(text) |
| waterfall | waterfall | items, range, value, defaultValue, onValueChange, expanded, defaultExpanded, onExpandedChange, onHighlight, format, locale, getBarLabel, controller | root · header-row · column-header · axis(maxTicks) · tick(time) · mark(time) · row(value) · row-header(value) · indicator(value) · cell(id, value) · bar(value) |

## Other exported values

| Entry point | Exports |
| --- | --- |
| accordion | createAccordionController |
| alert-dialog | confirm, createAlertDialogController, createConfirm |
| autocomplete | createAutocompleteController |
| calendar | createCalendarController |
| carousel | createCarouselController |
| checkbox | createCheckboxController, createCheckboxGroupController |
| collapsible | createCollapsibleController |
| color-picker | createColorPickerController |
| combobox | createComboboxController |
| command | createCommandController |
| date-input | createDateInputController |
| date-picker | createDatePickerController |
| dialog | confirm, createAlertDialogController, createConfirm, createDialogController, dialogPreset |
| drawer | createDrawerController, sheetPhysics |
| file-input | createFileInputController, formatFileSize, relativePath |
| hover-card | createHoverCardController, hoverCardPreset |
| image-cropper | createImageCropperController |
| input | createInputController |
| listbox | createListboxController |
| menu | createMenuController |
| menubar | createMenubarController |
| navigation-menu | createNavigationMenuController |
| number-input | createNumberInputController |
| otp-input | createOTPInputController |
| pagination | createPaginationController, paginationRange |
| password-input | createPasswordInputController |
| popover | createPopoverController, popoverPreset |
| radio | createRadioGroupController |
| rating | createRatingController, ratingItemValues |
| resizable | createResizableController, resizableStorageKey |
| scroll-area | createScrollAreaController |
| segmented-control | createSegmentedControlController |
| select | createSelectController |
| slider | createSliderController |
| stepper | createStepperController |
| switch | createSwitchController |
| tabs | createTabsController |
| time-input | createTimeInputController |
| timeline | createTimelineController |
| toast | createToaster, toast |
| toggle | createToggleController, createToggleGroupController |
| token-input | createTokenInputController, defaultCodec, fromText, toLabel, toText |
| toolbar | createToolbarController |
| tooltip | createTooltipController, tooltipPreset |
| tree | createTreeCollection, createTreeController, toggleTreeChecked, treeCheckedStates, treeDataNodes, treeFromPaths, visibleTreeRows |
| trigger-menu | createTriggerMenuController, textFieldAdapter |
| waterfall | createWaterfallController, visibleWaterfallRows |
