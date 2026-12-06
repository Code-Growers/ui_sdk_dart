# Forms and inputs: parity audit

Upstream: packages/core/test/*.test.ts (pinned checkout). Dart: packages/ui_sdk_core. Test paths are relative to packages/ (or to packages/ui_sdk_core/ when they start with test/).

## Counts

Total 697 upstream cases: PORTED 581, COVERED 102, N/A 14, GAP 0, GAP-RENDERER 0.

| file | PORTED | COVERED | N/A | GAP | GAP-RENDERER | total |
|---|---|---|---|---|---|---|
| input | 2 | 2 | 1 | 0 | 0 | 5 |
| text-field-default | 2 | 0 | 0 | 0 | 0 | 2 |
| text-field-stopped-input | 1 | 0 | 0 | 0 | 0 | 1 |
| text-fields | 5 | 0 | 0 | 0 | 0 | 5 |
| textarea | 10 | 4 | 0 | 0 | 0 | 14 |
| password-input | 9 | 0 | 1 | 0 | 0 | 10 |
| number | 37 | 0 | 0 | 0 | 0 | 37 |
| number-input | 19 | 0 | 0 | 0 | 0 | 19 |
| number-input-press | 3 | 0 | 0 | 0 | 0 | 3 |
| number-input-wheel | 0 | 1 | 0 | 0 | 0 | 1 |
| otp-input | 29 | 0 | 0 | 0 | 0 | 29 |
| token-input | 7 | 1 | 1 | 0 | 0 | 9 |
| token-input-model | 23 | 1 | 0 | 0 | 0 | 24 |
| token-input-insert-announce | 2 | 0 | 0 | 0 | 0 | 2 |
| field | 11 | 1 | 0 | 0 | 0 | 12 |
| field-control-name | 3 | 0 | 0 | 0 | 0 | 3 |
| fieldset | 1 | 0 | 0 | 0 | 0 | 1 |
| fieldset-live | 2 | 2 | 0 | 0 | 0 | 4 |
| form-read-only | 2 | 0 | 0 | 0 | 0 | 2 |
| forms | 27 | 0 | 0 | 0 | 0 | 27 |
| forms-template-document | 0 | 2 | 0 | 0 | 0 | 2 |
| label | 3 | 1 | 0 | 0 | 0 | 4 |
| labels-locale | 1 | 0 | 0 | 0 | 0 | 1 |
| checkbox | 7 | 2 | 0 | 0 | 0 | 9 |
| check-pattern | 62 | 0 | 0 | 0 | 0 | 62 |
| radio | 1 | 0 | 0 | 0 | 0 | 1 |
| switch | 4 | 0 | 0 | 0 | 0 | 4 |
| toggle | 1 | 25 | 2 | 0 | 0 | 28 |
| segmented-control | 3 | 0 | 0 | 0 | 0 | 3 |
| slider | 12 | 3 | 2 | 0 | 0 | 17 |
| slider-selects | 0 | 0 | 1 | 0 | 0 | 1 |
| rating | 8 | 1 | 0 | 0 | 0 | 9 |
| color | 30 | 0 | 0 | 0 | 0 | 30 |
| color-picker | 20 | 2 | 1 | 0 | 0 | 23 |
| file-input | 17 | 1 | 0 | 0 | 0 | 18 |
| files | 20 | 0 | 0 | 0 | 0 | 20 |
| date | 27 | 20 | 2 | 0 | 0 | 49 |
| date-input | 27 | 10 | 0 | 0 | 0 | 37 |
| date-picker | 24 | 7 | 0 | 0 | 0 | 31 |
| parse-date-eras | 0 | 2 | 0 | 0 | 0 | 2 |
| calendar | 40 | 12 | 1 | 0 | 0 | 53 |
| scroll-picker | 16 | 0 | 0 | 0 | 0 | 16 |
| reset-disabled | 3 | 0 | 0 | 0 | 0 | 3 |
| controlled-reset | 12 | 0 | 0 | 0 | 0 | 12 |
| component-validity | 6 | 0 | 0 | 0 | 0 | 6 |
| is-composing | 2 | 0 | 1 | 0 | 0 | 3 |
| caret-composition | 1 | 0 | 0 | 0 | 0 | 1 |
| input-history | 13 | 0 | 0 | 0 | 0 | 13 |
| history | 14 | 0 | 1 | 0 | 0 | 15 |
| history-live | 1 | 0 | 0 | 0 | 0 | 1 |
| value-label-locale | 3 | 0 | 0 | 0 | 0 | 3 |
| value-wrappers | 3 | 0 | 0 | 0 | 0 | 3 |
| locale | 5 | 2 | 0 | 0 | 0 | 7 |

Verification: `dart test` in ui_sdk_core passes (1932 passed, 21 skipped; the skips are the recorded GAPs). `dart analyze` in ui_sdk_core reports one warning, in image_cropper.dart, which is not a forms file. `dart analyze` in ui_sdk_jaspr reports no issues. `flutter test` in ui_sdk_flutter: 499 passed, 1 failed. The failure is button_test.dart 'a scoped agent awaits button actions and cannot press a pending button', which passes on 3 reruns of the file or the test alone. It is a full-run flake in a button/agent test, not a forms file.

## Lib changes (owned files only)

- `lib/src/radio_group_primitive.dart`: `setValue` refuses while read-only (it already refused when disabled). Required radios without a name share one generated group name, so they validate as one group (forms: 'a required group validates through one unnamed input').
- `lib/src/css_color.dart`: hsl, hsv and hwb now convert within the sRGB family as upstream does (`_familyConvert` plus the hsv, hwb and hsl helpers), not through XYZ. Pure red now writes `hsl(0 100% 50%)`, not `hsl(360 …)`. The number token regex is now linear-time, so the 'long number with a bad suffix' case passes.
- `lib/src/checkbox_group_primitive.dart`: `defaultValue` is nullable, so a controlled group with no default keeps its value on reset. Values follow the order of all values (members order). reset and restore reasons apply even when disabled or read-only. There is also a `submitted` getter for required validation. One existing test, test/checkbox_group_primitive_test.dart, changed its order expectations to match upstream.
- `lib/src/slider_primitive.dart`: format locale falls back to the page locale. `lib/src/slider.dart`: a change in the sign of zero reaches the value text.
- `lib/src/text_input_primitive.dart`: adds `clear()`, which empties the value with the imperative reason.
- Earlier fork edits to owned files, kept and verified by the green suite:
  - calendar.dart: turns the month only as far as the date needs.
- `lib/src/calendar.dart` / `calendar_primitive.dart` (calendar ports): `DateMatcher`, `matchesDate` and `dateMatchers` name dates by data. Page Up and Down move focus a month (Shift a year) and stop at min and max, instead of paging. A month change that leaves the focused day off screen gives the tab stop to the preferred day (selection, else today, else the first pickable day) rather than shifting it by the months turned. A range's own start no longer reads as unpickable while its end is picked, and a press on an end the range rules refuse keeps the start. `CalendarApi.setValue` refuses a disabled or read-only calendar and dates people can't pick. A `months` below 1 shows one month instead of throwing. Root state adds `focused` and `anchor`; day state adds `unavailable`. Three existing tests in test/calendar_test.dart changed their tab-stop expectations after a month turn to match upstream.
  - calendar_primitive.dart: heading state, and a form-disabled resolver.
  - check_primitive.dart: switch thumb state, and group child callback order.
  - date_input.dart / date_input_primitive.dart: segment typing, paste and locale order; PageUp/PageDown steps.
  - date_picker.dart / date_picker_primitive.dart: restore, presetSelected, and the input, trigger and hint slots.
  - field_primitive.dart: external `invalid` and `match` handling.
  - number_input.dart: the default small step has no floating-point noise.
  - number_scale.dart: `wrap`.
  - token_input.dart: `updateToken`, which also patches undo and redo history.

## GAP list

GAP: needs a change outside the owned files, a missing feature, or a case not ported. GAP-RENDERER: renderer or DOM behavior with no Jaspr or Flutter test.

## Per-file tables

### input

| case | class | citation / reason |
|---|---|---|
| finds its field a microtask after binding, and shows the clear button while it has text | COVERED | ui_sdk_jaspr/test/input_group_browser_test.dart 'a composed group follows the first native editor through writes, reset and replacement' |
| an unbind before the first find leaves nothing watching the field | N/A | React strict-mode bind/unbind/bind against a faked MutationObserver; Jaspr mounts once |
| the clear button hides while the field is disabled or read-only | COVERED | ui_sdk_jaspr/test/input_group_browser_test.dart 'a composed group follows the first native editor...' (readOnly and disabled hide input-clear) |
| the controller reports its changes with a reason, and a cancel keeps the value | PORTED | test/upstream/input_test.dart (after adding TextInputApi.clear) |
| a controlled input keeps its value until the new one arrives | PORTED | test/upstream/input_test.dart |

### text-field-default

| case | class | citation / reason |
|---|---|---|
| the default of a number input reads back as the browser keeps it | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart (same name; Jaspr `readBackDefault` on bind, for the input primitive and SdkInput) |
| the default of a text input reads back as the browser keeps it | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart (same name; Jaspr `readBackDefault` on bind, for the input primitive and SdkInput) |

### text-field-stopped-input

| case | class | citation / reason |
|---|---|---|
| an edit whose input event a listener stops is read later, still as a program's | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart (new Jaspr `TextFieldAdapter`, a port of textFieldAdapter; `trusted:` stands in for trustSent) |

### text-fields

| case | class | citation / reason |
|---|---|---|
| field set: renders disabled natively and marks every part | PORTED | test/upstream/text_fields_test.dart |
| marks whether it holds text, and the native states it's given | PORTED | test/upstream/text_fields_test.dart |
| reports changes with their reason, and cancel keeps the value | PORTED | test/upstream/text_fields_test.dart |
| a controlled input waits for its new value | PORTED | test/upstream/text_fields_test.dart |
| a clear button shows only while there's text it can clear | PORTED | test/upstream/text_fields_test.dart |

### textarea

| case | class | citation / reason |
|---|---|---|
| marks its state with data attributes | PORTED | test/upstream/textarea_test.dart |
| without autoResize, it leaves its height alone | COVERED | ui_sdk_jaspr/test/input_group_browser_test.dart 'textarea height follows value, reset, width and a live opt-out (fallback=$forceFallback)' |
| with autoResize, it fits its text after typing, writes from code and controller changes | COVERED | same Jaspr test (fallback=true) |
| with autoResize, browsers with field-sizing size it with CSS | COVERED | same Jaspr test (fallback=false) |
| turning autoResize on or off after binding starts or stops fitting | COVERED | same Jaspr test (live opt-out) |
| submitShortcut: without it, Enter starts a new line and nothing submits | PORTED | test/upstream/textarea_test.dart |
| submitShortcut: with enter, Enter submits the form and Shift+Enter starts a new line | PORTED | test/upstream/textarea_test.dart; Jaspr 'textarea ignores IME and Shift+Enter and submits its owner form' |
| submitShortcut: with mod+enter, Ctrl+Enter submits and Enter starts a new line | PORTED | test/upstream/textarea_test.dart |
| submitShortcut: with mod+enter on Apple platforms, Command+Enter submits | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart (navigator.platform stubbed to MacIntel) |
| submitShortcut: onSubmit gets the value and the key press instead of the form submitting | PORTED | test/upstream/textarea_test.dart (Dart onSubmit gets the value only, no event) |
| submitShortcut: outside a form and without onSubmit, the shortcut leaves Enter to add a line | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart |
| submitShortcut: outside a form, onSubmit still runs on the shortcut | PORTED | test/upstream/textarea_test.dart |
| submitShortcut: nothing submits while an input method composes | PORTED | test/upstream/textarea_test.dart (isComposing). Safari's keyCode 229 Enter: Jaspr isComposingKey, ui_sdk_jaspr/test/text_gaps_browser_test.dart |
| submitShortcut: setting it after binding takes effect on the next key press | PORTED | test/upstream/textarea_test.dart |

### password-input

| case | class | citation / reason |
|---|---|---|
| starts hidden, as a password field that password managers fill | PORTED | test/upstream/password_input_test.dart (type/visible; autocomplete/spellcheck attrs are renderer-written) |
| defaultVisible starts shown, as a text field | PORTED | test/upstream/password_input_test.dart |
| the controller shows and hides it, with the reason | PORTED | test/upstream/password_input_test.dart (via PasswordController; Dart API has no toggleVisible) |
| a canceled change keeps it as it was | PORTED | test/upstream/password_input_test.dart |
| a controlled visible waits for the owner | PORTED | test/upstream/password_input_test.dart |
| form attributes reach the field, and disabled reaches the toggle | PORTED | test/upstream/password_input_test.dart (no autoComplete option in Dart core; renderer concern) |
| read-only still lets the toggle show the password | PORTED | test/upstream/password_input_test.dart |
| the value is a text field's, controlled or not | PORTED | test/upstream/password_input_test.dart |
| a toggle press without an event shows the password | PORTED | test/upstream/password_input_test.dart |
| a field removed while it has focus blurs without its element | N/A | Tests upstream's password control focusout handler called with no element (caps-lock reset, selection memory). Dart's password input has no focusout handler or caps-lock state, so there is no handler to call without its element. |

### number

| case | class | citation / reason |
|---|---|---|
| counts decimals, exponents included | PORTED | test/upstream/number_test.dart |
| snaps to the grid from min, without floating point noise | PORTED | test/upstream/number_test.dart |
| never goes past the last step at or below max | PORTED | test/upstream/number_test.dart |
| starts the grid at 0 without a min | PORTED | test/upstream/number_test.dart |
| steps off-grid values onto the grid first, like stepUp() | PORTED | test/upstream/number_test.dart |
| adds tiny steps exactly | PORTED | test/upstream/number_test.dart |
| keeps cents on values in the tens of billions | PORTED | test/upstream/number_test.dart |
| formats in the locale, or with a function | PORTED | test/upstream/number_test.dart |
| shows at least as many decimals as the step | PORTED | test/upstream/number_test.dart |
| shows a currency's own decimals unless the step needs more | PORTED | test/upstream/number_test.dart |
| reads plain and grouped numbers | PORTED | test/upstream/number_test.dart |
| rejects a group separator after the decimal one | PORTED | test/upstream/number_test.dart |
| reads the locale's separators | PORTED | test/upstream/number_test.dart |
| reads the locale's decimal separator in formats that show no decimals | PORTED | test/upstream/number_test.dart |
| reads the full-width digits East Asian input methods commit | PORTED | test/upstream/number_test.dart |
| reads accounting negatives in parentheses | PORTED | test/upstream/number_test.dart |
| reads a point as the decimal where it doesn't group | PORTED | test/upstream/number_test.dart |
| reads the locale's digits and minus signs | PORTED | test/upstream/number_test.dart |
| reads currency, percent and unit text | PORTED | test/upstream/number_test.dart |
| accepts what could still become a number | PORTED | test/upstream/number_test.dart |
| round-trips start/end | PORTED | test/upstream/number_test.dart |
| wrap keeps a value in a loop, like an angle or a carousel index | PORTED | test/upstream/number_test.dart |
| stepBy moves by the step, the large step and the small step, and to the bounds | PORTED | test/upstream/number_test.dart |
| fractionOf and valueAt map between values and positions, evenly or along a scale | PORTED | test/upstream/number_test.dart |
| formatNumberRange writes what both ends share once, and a format function joins its texts | PORTED | test/upstream/number_test.dart |
| a long unit or currency name reads back in every plural form | PORTED | test/upstream/number_test.dart |
| a value a locale writes as a word alone reads back, with its sign | PORTED | test/upstream/number_test.dart |
| formatNumberRange writes both ends whole when both are negative | PORTED | test/upstream/number_test.dart |
| formatNumberToParts splits a value into its digits and symbols | PORTED | test/upstream/number_test.dart |
| stepFromKey leaves keys an input method is composing with alone, Safari's last one too | PORTED | test/upstream/number_test.dart |
| stepFromKey reads the APG keys into a move | PORTED | test/upstream/number_test.dart |
| right to left flips Left and Right only on a horizontal control, and a field leaves them to the caret | PORTED | test/upstream/number_test.dart |
| a key's move applied with stepBy is what a slider does | PORTED | test/upstream/number_test.dart |
| arrows: horizontal leaves Up and Down to the page | PORTED | test/upstream/number_test.dart |
| scrubTo lands on the nearest point within the threshold, or else on the step grid | PORTED | test/upstream/number_test.dart |
| eases toward a point: unchanged at the threshold, faster as it closes in, and onto the point | PORTED | test/upstream/number_test.dart |
| a step stops at the first point it reaches ahead, and leaves the point it's on | PORTED | test/upstream/number_test.dart |

### number-input

| case | class | citation / reason |
|---|---|---|
| a disabled button is disabled on its own, even in a read-only field | PORTED | test/upstream/number_input_test.dart (state; the native disabled attribute for read-only is Jaspr number_input.dart stepButton, untested) |
| shows its value formatted, and submits the number as is | PORTED | test/upstream/number_input_test.dart |
| a button's state tells a value at its bound from a disabled field | PORTED | test/upstream/number_input_test.dart |
| End and the increment button stop at the highest value on the step grid | PORTED | test/upstream/number_input_test.dart |
| the default small step has no floating point noise | PORTED | test/upstream/number_input_test.dart |
| a new format shows the value again | PORTED | test/upstream/number_input_test.dart |
| typing follows the value only while it's a number within the bounds | PORTED | test/upstream/number_input_test.dart |
| text shown with the step's decimals reads back, like a currency by name | PORTED | test/upstream/number_input_test.dart |
| a percent without a step keeps a typed percent and steps by one percent | PORTED | test/upstream/number_input_test.dart |
| a percent with fraction digits keeps a typed percent | PORTED | test/upstream/number_input_test.dart |
| steps from empty start at 0, within the bounds | PORTED | test/upstream/number_input_test.dart |
| a commit after a value set from outside reports the user's change back to an earlier value | PORTED | test/upstream/number_input_test.dart |
| a controlled value commits what Enter clamped it to, before its owner passes it back | PORTED | test/upstream/number_input_test.dart |
| an uncontrolled value commits what onValueChange replaced it with | PORTED | test/upstream/number_input_test.dart |
| a step keeps its value when onValueChange blurs the field and the text %s | PORTED | test/upstream/number_input_test.dart |
| a controller step leaves nothing for the next blur to commit | PORTED | test/upstream/number_input_test.dart |
| asks for the keyboard each platform needs | PORTED | test/upstream/number_input_test.dart |
| Alt+ArrowUp keeps adding small steps in a percent or yen field, and shows them | PORTED | test/upstream/number_input_test.dart |
| a large or small step from an empty field moves by that step | PORTED | test/upstream/number_input_test.dart |

### number-input-wheel

| case | class | citation / reason |
|---|---|---|
| the wheel steps a focused number input, unless the page canceled the event | COVERED | ui_sdk_core/test/number_input_primitive_test.dart 'wheel steps only when enabled and a controlled value waits' (stepping); the page-cancelled half is GAP-RENDERER: Jaspr number_input.dart checks defaultPrevented but no browser test |

### number-input-press

| case | class | citation / reason |
|---|---|---|
| a controlled value commits a key's press on a step button before its owner passes it back | PORTED | test/upstream/number_input_press_test.dart, after a fix in number_input.dart (a step button press ended with the controlled value its owner hadn't passed back yet; presses now end with the new `endPress`); Jaspr number_input_gaps_browser_test 'a controlled field commits a key's press on a step button its owner passes back later'; Flutter number_input_test 'a controlled field commits a tap on a step button its owner passes back later' |
| a controlled value commits a tap on a step button before its owner passes it back | PORTED | test/upstream/number_input_press_test.dart |
| a press whose step is refused, at a bound or canceled, commits nothing | PORTED | test/upstream/number_input_press_test.dart |

### otp-input

| case | class | citation / reason |
|---|---|---|
| a caret inside the code selects the character after it | PORTED | test/upstream/otp_input_test.dart (`otpSlotSelection`, `OtpController.selectNative`); ui_sdk_jaspr/test/otp_gaps_browser_test.dart (Jaspr maps the native caret on selectionchange) |
| ArrowLeft from a selected slot selects the one before it | PORTED | test/upstream/otp_input_test.dart (through OtpController.key) |
| ArrowLeft from the empty slot at the end selects the last character | PORTED | test/upstream/otp_input_test.dart (through OtpController.key) |
| a caret at the end of a full code selects its last character | PORTED | test/upstream/otp_input_test.dart; ui_sdk_jaspr/test/otp_gaps_browser_test.dart |
| a controller hands its event to onValueChange | PORTED | up/otp_input_test: `ValueChange.event` carries the event a caller hands to `setValue(..., event:)` (`withChangeEvent`) |
| accepts characters by preset | PORTED | test/upstream/otp_input_test.dart |
| tests each character against a custom expression, whatever its flags | PORTED | test/upstream/otp_input_test.dart |
| drops spaces and dashes from a paste, and ignores one with anything else | PORTED | test/upstream/otp_input_test.dart |
| reads another script's digits as plain ones | PORTED | test/upstream/otp_input_test.dart |
| inserts over the selection, cut to the length | PORTED | test/upstream/otp_input_test.dart |
| a whole code replaces the value, wherever the caret is | PORTED | test/upstream/otp_input_test.dart |
| a caret after the code, while it isn't full, stays to take the next character | PORTED | test/upstream/otp_input_test.dart |
| a real selection stays | PORTED | test/upstream/otp_input_test.dart |
| focus goes after the code, or onto its last character when full | PORTED | test/upstream/otp_input_test.dart |
| a press selects that slot's character, or the slot after the code | PORTED | test/upstream/otp_input_test.dart |
| arrows move a slot at a time, and past the code to the empty slot after it | PORTED | test/upstream/otp_input_test.dart |
| right to left, the arrows swap | PORTED | test/upstream/otp_input_test.dart |
| Home selects the first character and End the slot after the code | PORTED | test/upstream/otp_input_test.dart |
| other keys are left to the browser | PORTED | test/upstream/otp_input_test.dart |
| render characters, and the active slot with a caret while empty | PORTED | test/upstream/otp_input_test.dart |
| a selected character is active without a caret | PORTED | test/upstream/otp_input_test.dart |
| nothing is active without focus | PORTED | test/upstream/otp_input_test.dart |
| keeps a default value to what fits the pattern and the length | PORTED | test/upstream/otp_input_test.dart |
| renders the input's attributes from its options | PORTED | test/upstream/otp_input_test.dart |
| a controller sets the code, reports the reason and completes it | PORTED | test/upstream/otp_input_test.dart |
| a code echoed back from onValueChange completes once, and a cancel after it still holds | PORTED | test/upstream/otp_input_test.dart |
| a canceled change keeps the code | PORTED | test/upstream/otp_input_test.dart |
| the pattern attribute asks for a whole code, so a partial one is invalid wherever it came from | PORTED | test/upstream/otp_input_test.dart |
| the pattern leaves the length out while the browser flags a typed code as too short | PORTED | test/upstream/otp_input_test.dart |

### token-input

| case | class | citation / reason |
|---|---|---|
| a token removed while it loads comes back settled on undo | COVERED | ui_sdk_core/test/token_input_test.dart 'settlement rewrites undo entries and rejects only the original token' |
| text that reads like the sentinel attribute stays text | N/A | upstream renderStaticHtml sentinel serialization; Dart renderers build DOM/widgets, no static HTML string helper |
| a repeated id names one token, so updating or removing it touches only that one | PORTED | test/upstream/token_input_test.dart |
| a token that fails to load leaves a supplied token with the id it would have generated | PORTED | test/upstream/token_input_test.dart |
| a loading token inserted with an id the value has settles itself, not the other token | PORTED | test/upstream/token_input_test.dart |
| a loading token settles itself when onValueChange replaces the value as it's inserted | PORTED | test/upstream/token_input_test.dart |
| writing the value the editor holds leaves the caret where it is | PORTED | test/upstream/token_input_test.dart (after a fix: `TokenInputController.setValue` of the held value changes nothing and no longer moves the caret to the end) |
| writing back an edit the owner canceled keeps the edit's caret | PORTED | test/upstream/token_input_test.dart (after a fix: `setValue` of the value an owner canceled takes that edit's caret, as `syncValue` already did; also ui_sdk_core/test/token_input_test.dart 'an owner can restore a vetoed edit with its intended caret' for a controlled owner) |
| %s with %j throws before the value changes | PORTED | test/upstream/token_input_test.dart (5 cases; Dart's controller takes typed segments, so these values don't compile there; the untyped agent `setValue` and `insert` take the same values and refuse them before the value changes or `onChange` runs) |

### token-input-model

| case | class | citation / reason |
|---|---|---|
| typing within the delay joins one entry | PORTED | test/upstream/token_input_model_test.dart (createUndoStack behavior through TokenInputController's history) |
| a pause starts a new entry | PORTED | test/upstream/token_input_model_test.dart |
| redo walks forward, and a new edit drops what was undone | PORTED | test/upstream/token_input_model_test.dart |
| options given as a getter apply when they change after creation | PORTED | test/upstream/token_input_model_na_test.dart :: options given as a getter apply when they change after creation (UndoStack reads its options function on every edit) |
| map rewrites every entry without adding one | COVERED | ui_sdk_core/test/token_input_test.dart 'settlement rewrites undo entries and rejects only the original token' (settlement rewrites stored entries) |
| normalizing merges strings, drops empty ones and gives tokens ids | PORTED | test/upstream/token_input_model_test.dart |
| a repeated id stays with the first token, and the next gets a new one | PORTED | test/upstream/token_input_model_test.dart |
| a generated id skips one a token supplies | PORTED | test/upstream/token_input_model_test.dart |
| a supplied id too large to count past leaves generated ids unique | PORTED | test/upstream/token_input_model_test.dart |
| a token counts as one offset | PORTED | test/upstream/token_input_model_test.dart |
| slicing keeps whole tokens | PORTED | test/upstream/token_input_model_test.dart |
| an edit over a token removes all of it, and edits before it shift it | PORTED | test/upstream/token_input_model_test.dart |
| word deletion stops at tokens, and removes just the token when it's next | PORTED | test/upstream/token_input_model_test.dart |
| line deletion goes to the start of the line | PORTED | test/upstream/token_input_model_test.dart |
| tokens are written as links and labels as text | PORTED | test/upstream/token_input_model_test.dart |
| labels and values with brackets and parentheses round-trip | PORTED | test/upstream/token_input_model_test.dart |
| text that looks like a token stays text | PORTED | test/upstream/token_input_model_test.dart |
| malformed links are text | PORTED | test/upstream/token_input_model_test.dart |
| any value round-trips through the codec | PORTED | test/upstream/token_input_model_test.dart |
| a long run of backslashes round-trips without stalling | PORTED | test/upstream/token_input_model_test.dart |
| a custom codec writes and reads its own format | PORTED | test/upstream/token_input_model_test.dart |
| another kind of edit starts a new entry, and an edit without a group is its own | PORTED | test/upstream/token_input_model_test.dart |
| sealing ends the group | PORTED | test/upstream/token_input_model_test.dart |
| the limit drops the oldest entries | PORTED | test/upstream/token_input_model_test.dart |

### token-input-insert-announce

| case | class | citation / reason |
|---|---|---|
| inserting a token announces the token | PORTED | test/upstream/token_input_insert_announce_test.dart (through `TokenAnnouncements`, which both renderers use) |
| inserting a value holding a token announces the token | PORTED | test/upstream/token_input_insert_announce_test.dart |

### field

| case | class | citation / reason |
|---|---|---|
| an error that appears or changes later is announced, one from the first render or a submit isn't | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart (SdkField announces an error element's later text through the shared announcer; quiet during the first render and after an invalid event) |
| an error that was showing stays quiet when the field binds again, a new one is announced | COVERED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart 'an error that was showing stays quiet when the field shows again, a new one is announced' (a Jaspr field that comes back is a new mount, quiet like a first render) |
| the browser's validation shows once a submit finds the control invalid | PORTED | test/upstream/field_test.dart |
| edits refresh what shows, and a reset hides it again | PORTED | test/upstream/field_test.dart |
| an error in the page replaces the browser's message, and the control takes focus | PORTED | test/upstream/field_test.dart |
| an error part nothing holds doesn't replace the browser's message | PORTED | test/upstream/field_test.dart |
| an error that stops showing, or leaves the page, gives the message back to the browser | PORTED | test/upstream/field_test.dart |
| `invalid` shows the field as invalid right away, with no element | PORTED | test/upstream/field_test.dart |
| `invalid={false}` hides the browser's validation, and `match` still decides for itself | PORTED | test/upstream/field_test.dart |
| passing `invalid`, then leaving it out, starts the browser's validation over | PORTED | test/upstream/field_test.dart |
| `valid` never shows while `invalid` is passed, even as false | PORTED | test/upstream/field_test.dart |
| the control's own description comes before the field's | PORTED | test/upstream/field_test.dart |

### field-control-name

| case | class | citation / reason |
|---|---|---|
| the control the field named follows the field's new name | PORTED | test/upstream/field_control_name_test.dart (control slot's name follows updateOptions) |
| a new control that names itself what the field named the old one keeps its own name | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: field control name (the primitive field without a control part names the control it finds, tracking the name it gave) |
| a new control without a name takes the field's | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: field control name |

### fieldset

| case | class | citation / reason |
|---|---|---|
| a disabled fieldset disables Checkbox / Checkbox Group / Radio Group / Number Input / Slider, and enabling it enables it again (5 cases) | PORTED | test/upstream/fieldset_test.dart |

### fieldset-live

| case | class | citation / reason |
|---|---|---|
| a button rendered as a span runs no action while its fieldset is disabled, and runs it once enabled | COVERED | ui_sdk_jaspr/test/avatar_button_primitive_browser_test.dart 'an authored button holds its action and follows its field set'; button_browser_test 'fieldset inherits except its first legend...' |
| a button moved out of a disabled fieldset is enabled without binding again | PORTED | ui_sdk_jaspr/test/fieldset_gaps_browser_test.dart (SdkButton rendered as a span) |
| an agent can't change a toggle group inside a disabled fieldset | COVERED | ui_sdk_flutter/test/toggle_group_test.dart 'fieldset blocks Toggle Group controller and observed presses until release' (registry snapshot has no actions) |
| an agent can't change a toggle group inside a disabled toolbar | PORTED | test/upstream/fieldset_test.dart (`ToolbarController.disables`: a disabled toolbar disables the toggle groups it lays out) |

### form-read-only

| case | class | citation / reason |
|---|---|---|
| makes its checkboxes read-only, so a press changes nothing | PORTED | test/upstream/form_read_only_test.dart |
| keeps its value through keys and adjustments, and says so | PORTED | test/upstream/form_read_only_test.dart (Dart slider exposes required on its input slot, not its root) |

### forms

| case | class | citation / reason |
|---|---|---|
| required radios without a name still validate as one group | PORTED | test/upstream/forms_test.dart, after a fix in radio_group_primitive.dart (required unnamed radios share a generated name) |
| children follow the group's value, and a parent follows the children | PORTED | test/upstream/forms_test.dart |
| a parent checks every value, then none | PORTED | test/upstream/forms_test.dart |
| two checkboxes that share a value, like two without one, warn in development | PORTED | test/upstream/checkbox_na_test.dart :: two checkboxes that share a value, like two without one, warn in development (debug-build print from CheckboxGroupApi._join) |
| renders its state as ARIA and data attributes | PORTED | test/upstream/forms_test.dart |
| an indeterminate checkbox becomes checked, then toggles | PORTED | test/upstream/forms_test.dart |
| disabled and read-only checkboxes don't change | PORTED | test/upstream/forms_test.dart |
| controlled checkboxes report changes and wait for the new value | PORTED | test/upstream/forms_test.dart |
| a change can be cancelled | PORTED | test/upstream/forms_test.dart |
| the hidden input renders the default checkedness for the server and resets | PORTED | test/upstream/forms_test.dart |
| a reset returns to the current default, like the native attribute | PORTED | test/upstream/forms_test.dart |
| the indicator shows while checked or indeterminate, or when kept mounted | PORTED | test/upstream/forms_test.dart |
| a controller toggles it from anywhere | PORTED | test/upstream/forms_test.dart |
| a parent checkbox reflects its group | PORTED | test/upstream/forms_test.dart |
| is a switch with a thumb that follows it | PORTED | test/upstream/forms_test.dart |
| arrow keys go forward and back on both axes, mirrored right to left | PORTED | test/upstream/forms_test.dart |
| the checked item holds the tab stop | PORTED | test/upstream/forms_test.dart |
| with nothing checked, the server renders one tab stop on the first enabled item | PORTED | test/upstream/forms_test.dart |
| disabled items and groups never select | PORTED | test/upstream/forms_test.dart |
| a reset returns to the default value | PORTED | test/upstream/forms_test.dart |
| ties the label and control together by id | PORTED | test/upstream/forms_test.dart |
| errors stay hidden until the field is invalid and shown | PORTED | test/upstream/forms_test.dart |
| a disabled field disables its control | PORTED | test/upstream/forms_test.dart |
| values keep the order of all values | PORTED | test/upstream/forms_test.dart |
| a disabled group changes nothing | PORTED | test/upstream/forms_test.dart |
| a required group validates through one unnamed input | PORTED | test/upstream/forms_test.dart |
| a reset returns to the default value | PORTED | test/upstream/forms_test.dart |

### forms-template-document

| case | class | citation / reason |
|---|---|---|
| a text control bound in a template hears a reset of its form once it's in the page | COVERED | ui_sdk_jaspr/test/check_browser_test.dart 'controls bound in a template follow the form that adopts their nodes' (an SdkInput bound inside a template's inert document resets with the form that adopts it, and hears nothing once unmounted) |
| a hidden input bound in a template hears a reset of its form once it's in the page | COVERED | ui_sdk_jaspr/test/check_browser_test.dart 'controls bound in a template follow the form that adopts their nodes' (the SdkCheckbox's hidden proxy input resets once with the adopting form, and not after unmounting) |

### label

| case | class | citation / reason |
|---|---|---|
| a label renders an id, which a control it names points at | PORTED | test/upstream/label_test.dart |
| a native label around a group names it, and leaves a native control to the browser | PORTED | ui_sdk_jaspr/test/label_gaps_browser_test.dart |
| a label stops naming a control its author names, or that stops being the one it's for | COVERED | ui_sdk_jaspr/test/label_browser_test.dart 'external labels follow a replaced control, respect explicit names and activate once' |
| a label names its control again once the control's id or role comes back | PORTED | ui_sdk_jaspr/test/label_gaps_browser_test.dart |

### labels-locale

| case | class | citation / reason |
|---|---|---|
| the default count, which is English, joins in English on a page in another language | PORTED | test/upstream/label_test.dart: `selectValueLabel(locale:)` and `joinConjunction` join in English by default and in the given language |

### checkbox

| case | class | citation / reason |
|---|---|---|
| focus goes to the first enabled checkbox in the document, not the first to join | PORTED | ui_sdk_jaspr/test/checkbox_gaps_browser_test.dart (core `CheckboxGroupApi.bindMemberOrder`; Jaspr orders the bound checkboxes by document position) |
| logs under its own name, not a checkbox's | PORTED | test/upstream/checkbox_na_test.dart :: logs under its own name, not a checkbox's (new SdkCheckboxGroupOptions id/debug) |
| a child's press reaches its own callback after the group's | PORTED | test/upstream/checkbox_test.dart |
| a required group counts only the checked checkboxes that submit, not disabled or missing ones | PORTED | test/upstream/checkbox_test.dart |
| a checkbox whose value changes counts under its new value | PORTED | test/upstream/checkbox_test.dart |
| a parent's restored state leaves the group's value alone | PORTED | test/upstream/checkbox_test.dart (`restoreFormState` on a parent checkbox changes nothing) |
| a parent's check-all drops values outside allValues, as uncheck-all does, but keeps disabled ones | PORTED | test/upstream/checkbox_test.dart, after a fix in checkbox_group_primitive.dart and check_control.dart (`setAll` kept values outside `allValues`) |
| a checkbox writes a tabindex only on an element that takes no focus | COVERED | ui_sdk_jaspr/test/check_browser_test.dart 'a checkbox and a switch are native buttons, a tab stop without a tabindex' (Dart renders its checkbox and switch only as a native button and writes no tabindex; there is no other element to render them as) |
| a switch writes a tabindex only on an element that takes no focus | COVERED | ui_sdk_jaspr/test/check_browser_test.dart 'a checkbox and a switch are native buttons, a tab stop without a tabindex' |

### check-pattern

| case | class | citation / reason |
|---|---|---|
| tabs | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'tabs' |
| tabs right to left | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'tabs right to left' |
| vertical tabs with manual activation | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'vertical tabs with manual activation' |
| listbox | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'listbox' |
| multi-select listbox | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'multi-select listbox' |
| the open list of a select, which its trigger owns | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'the open list of a select, which its trigger owns' |
| menu | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'menu' |
| menu opened from the keyboard | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'menu opened from the keyboard' |
| radio group | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'radio group' |
| radio group with the hidden native radios a form needs | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart (our radios are themselves the named native inputs a form submits) |
| toolbar | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'toolbar' |
| tree | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'tree' |
| accordion | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'accordion' |
| disclosure | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'disclosure' |
| switch | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'switch' |
| checkbox | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'checkbox' |
| an indeterminate checkbox, which Space never makes indeterminate again | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'an indeterminate checkbox, which Space never makes indeterminate again' |
| slider | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'slider' |
| read-only controls, which take focus and keep their state | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'read-only controls, which take focus and keep their state' |
| a non-modal popover passes as a dialog without aria-modal | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart; the SdkPopover trigger names its panel in aria-controls only while it is mounted, as upstream |
| a %s that only traps focus passes as a dialog without aria-modal | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a popover/dialog that only traps focus passes as a dialog without aria-modal' (SdkPopover and SdkDialog with trapFocus) |
| dialog | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'dialog' |
| alert dialog | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'alert dialog' |
| combobox, open | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'combobox, open' |
| combobox, closed | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'combobox, closed' |
| a hand-made menubar passes | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart (hand-made markup, as upstream) |
| a hand-made vertical menubar passes, its menus opening with ArrowRight | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made vertical menubar passes, its menus opening with ArrowRight' |
| a hand-made slider with a range past a hundred steps gets its value back | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made slider with a range past a hundred steps gets its value back' |
| a hand-made slider with fractional steps gets its value back | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made slider with fractional steps gets its value back' |
| a hand-made combobox with a grid popup passes with aria-haspopup naming it | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made combobox with a grid popup passes with aria-haspopup naming it' |
| id references inside a shadow root resolve in that shadow root | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'id references inside a shadow root resolve in that shadow root' |
| a hand-made listbox passes when its styles hide an option, which arrows skip | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made listbox passes when its styles hide an option, which arrows skip' |
| a hand-made listbox passes when a stylesheet hides the group around options, which arrows skip | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made listbox passes when a stylesheet hides the group around options, which arrows skip' |
| a hand-made toolbar passes when a stylesheet hides a control, which arrows skip | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made toolbar passes when a stylesheet hides a control, which arrows skip' |
| a native radio group passes when styles hide its first radio, which Tab skips | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a native radio group passes when styles hide its first radio, which Tab skips' |
| a native range input passes as a slider, right to left too | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a native range input passes as a slider, right to left too' |
| a native radio group passes, its arrows moving and checking the next radio | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a native radio group passes, its arrows moving and checking the next radio' |
| arrows on a native range input stay on its steps, and step any moves a hundredth | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'arrows on a native range input stay on its steps, and step any moves a hundredth' |
| arrows on a native radio click the next one it can see, so the click can be cancelled | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'arrows on a native radio click the next one it can see, so the click can be cancelled' |
| a hand-made listbox passes when the slot it renders an option in is hidden | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made listbox passes when the slot it renders an option in is hidden' |
| a hand-made dialog that keeps Tab inside and leaves the page usable passes without aria-modal | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made dialog that keeps Tab inside and leaves the page usable passes without aria-modal' |
| a dialog with no trigger that leaves the page beside it usable passes without aria-modal | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart (Escape also focuses the page's next button: a real browser drops focus to the body when the focused element is hidden) |
| a listbox whose arrows don't move past an option its styles hide | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a listbox whose arrows don't move past an option its styles hide' |
| a tree branch whose group its styles hide, without aria-expanded | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a tree branch whose group its styles hide, without aria-expanded' |
| a dialog that makes the page behind it inert, %s, without aria-modal | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart (3 cases: with its trigger, with what sits beside it, behind a backdrop beside it) |
| a modal dialog whose Tab keeps focus where it is | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart (Escape also focuses a button after the dialog: a real browser drops focus to the body when the focused element is hidden) |
| a combobox with a grid popup and no aria-haspopup | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a combobox with a grid popup and no aria-haspopup' |
| an accordion header button with no name | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'an accordion header button with no name' |
| a tablist with two tab stops | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a tablist with two tab stops' |
| a listbox option without aria-selected | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a listbox option without aria-selected' |
| an aria-controls that points nowhere | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'an aria-controls that points nowhere' |
| a read-only switch that Space still toggles | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a read-only switch that Space still toggles' |
| a read-only slider whose arrows still move it | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a read-only slider whose arrows still move it' |
| a read-only radio group whose arrows still check | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a read-only radio group whose arrows still check' |
| a read-only radio group whose arrows clear its radio | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a read-only radio group whose arrows clear its radio' |
| a disclosure button with no name | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a disclosure button with no name' |
| arrows that don't move | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'arrows that don't move' |
| arrows that don't swap right to left | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'arrows that don't swap right to left' |
| a key that drops focus to the body | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a key that drops focus to the body' |
| one error lists every problem | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'one error lists every problem' |
| a pattern it doesn't support yet says which it does | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a pattern it doesn't support yet says which it does' |
| a hand-made checkbox group passes with a hidden native input beside its checkboxes | PORTED | ui_sdk_jaspr/test/check_pattern_browser_test.dart 'a hand-made checkbox group passes with a hidden native input beside its checkboxes' |

### radio

| case | class | citation / reason |
|---|---|---|
| a controller can't check a disabled radio before any element binds | PORTED | test/upstream/radio_test.dart "a controller can't check a disabled radio" |

### switch

| case | class | citation / reason |
|---|---|---|
| the thumb carries the switch's state attributes, and never indeterminate | PORTED | test/upstream/switch_test.dart |
| read-only and disabled switches ignore changes | PORTED | test/upstream/switch_test.dart |
| a canceled press keeps the state, and the controller's change applies it later | PORTED | test/upstream/switch_test.dart |
| a form reset returns it to defaultChecked, with the reset reason | PORTED | test/upstream/switch_test.dart |

### toggle

| case | class | citation / reason |
|---|---|---|
| button attributes: a native button keeps its type and is natively disabled | COVERED | ui_sdk_jaspr/test/button_browser_test.dart 'agent activation uses the accessible name and the native submit path' and 'fieldset inherits except its first legend...' |
| button attributes: a focusable disabled button uses aria-disabled and stays in the tab order | COVERED | ui_sdk_core/test/upstream/toolbar_test.dart 'a disabled button stays focusable with aria-disabled' |
| button attributes: a link stays a link, and leaves the tab order when disabled | COVERED | ui_sdk_jaspr/test/button_browser_test.dart 'custom roots synthesize Enter and Space once, and disabled links retain their href' |
| button attributes: any other element becomes a focusable button | COVERED | same Jaspr test (custom roots) |
| button attributes: before it binds, a disabled part is disabled as a button and as a link | COVERED | ui_sdk_core/test/upstream/roving_test.dart 'a disabled item that can't take focus is disabled as a button and a link, and never claims it' |
| button attributes: a disabled button renders its pre-bind attributes until it binds | N/A | upstream guesses attributes before it knows the bound element's tag; Dart renderers render with the element known |
| button attributes: a roving tab stop overrides the default | COVERED | ui_sdk_jaspr/test/toolbar_browser_test.dart 'custom toolbar buttons rove and activate once and disabled anchors retain link semantics' |
| actions: a Promise is pending until it settles, then done | COVERED | ui_sdk_core/test/action_test.dart 'pending actions suppress repeats and recover from failure' |
| actions: a throw or a rejection fails with the reason | COVERED | same action_test |
| button: a returned Promise makes it pending, and presses wait for it | COVERED | ui_sdk_core/test/avatar_button_primitive_test.dart 'a button holds a pending action and announces it' |
| button: a rejection is its error until the next press | COVERED | ui_sdk_core/test/action_test.dart 'pending actions suppress repeats and recover from failure' |
| button: a disabled button refuses presses and cancels the click | COVERED | ui_sdk_jaspr/test/avatar_button_primitive_browser_test.dart / ui_sdk_flutter avatar_button_primitive_test 'an authored button holds its action and follows its field set' |
| toggle: a press flips it and reports the reason | COVERED | ui_sdk_core/test/toggle_group_test.dart 'standalone toggle reports the event and source before the owner can veto' |
| toggle: a canceled change keeps it as it was | COVERED | same toggle_group_test |
| toggle: a disabled toggle ignores presses | COVERED | ui_sdk_core/test/toggle_group_test.dart 'imperative controller follows options, transfers mounts and detaches' |
| toggle group: single mode presses one toggle at a time | COVERED | ui_sdk_core/test/toggle_group_test.dart 'group controller toggles known values and single selection uses the first requested key' |
| toggle group: the toggle hears first, then the group, and either can cancel | COVERED | ui_sdk_core/test/toggle_group_test.dart 'item hears first and either participant can veto' |
| toggle group: deselectable={false} keeps the pressed toggle pressed | COVERED | toggle_group_test 'group controller toggles known values...' (deselectable: false) |
| toggle group: a disabled group refuses presses | COVERED | same test (disabled controller) |
| toggle group: the first eligible toggle claims the tab stop before anything binds | COVERED | ui_sdk_jaspr/test/toggle_primitive_server_test.dart 'a composed group renders the selected tab stop...'; core 'initial pressed focus, disabled navigation...' |
| toggle group: in a disabled group, the first toggle claims the tab stop before anything binds | PORTED | ui_sdk_core/test/toggle_group_test.dart (same name) |
| toggle group: disabled toggles in a group stay focusable with aria-disabled | COVERED | ui_sdk_flutter/test/toggle_group_test.dart 'arrow moves to disabled toggles without activating them'; core 'initial pressed focus...' (roves onto disabled b) |
| toggle group: the tab stop starts on the first pressed enabled toggle, else the first enabled one | COVERED | ui_sdk_core/test/toggle_group_test.dart 'initial pressed focus, disabled navigation, ordered selection and unmounted values' |
| toggle group: values keep document order with multiple | COVERED | same test (ordered selection); Jaspr toolbar_browser 'Toggle Group uses moved buttons for selection...' |
| toggle group: values without a toggle keep their place at the end | COVERED | same core test (['a', 'c', 'missing']) |
| separator: is a separator with its orientation, or hidden when decorative | COVERED | ui_sdk_jaspr/test/separator_test.dart 'custom separator element follows updated orientation and decorative semantics'; ui_sdk_flutter/test/separator_test.dart |
| separator: an unknown orientation is horizontal | N/A | Dart orientation is an enum; an unknown string cannot be passed |
| separator: a new orientation or decorative option reaches its attributes | COVERED | same Jaspr and Flutter separator tests |

### segmented-control

| case | class | citation / reason |
|---|---|---|
| the root is the radio group, horizontal unless it says otherwise | PORTED | test/upstream/segmented_control_test.dart |
| items are radios, checked by the value | PORTED | test/upstream/segmented_control_test.dart |
| a change to orientation reaches the root and the indicator | PORTED | test/upstream/segmented_control_test.dart |

### slider

| case | class | citation / reason |
|---|---|---|
| keeps thumbs between their neighbours, apart by the minimum distance | PORTED | test/upstream/slider_test.dart (SliderController.bounds/move) |
| keeps thumbs within the bounds when they're too close for the minimum distance | PORTED | test/upstream/slider_test.dart |
| returns the same array when a thumb doesn't move | PORTED | test/upstream/slider_test.dart (move reports no change and the values stay) |
| maps keys the APG way, with Left and Right flipped right to left | PORTED | test/upstream/slider_test.dart (SliderController.key; Tab is not a SliderKey) |
| a press picks the nearest thumb, and the side of a stack | PORTED | test/upstream/slider_test.dart (SliderDrag picks the thumb; the stack side is decided on first movement) |
| positions are percentages of the range | PORTED | test/upstream/slider_test.dart (fraction; upstream's 4-decimal rounding of its style string is renderer formatting) |
| renders a thumb's value and its neighbour bounds on its input | PORTED | test/upstream/slider_test.dart (thumb inset style string is Jaspr's; covered by slider_browser_test '$direction slider with ${alignment.name} thumb alignment') |
| edge alignment keeps the thumb inside the track at both ends | COVERED | ui_sdk_jaspr/test/slider_browser_test.dart '$direction slider with ${alignment.name} thumb alignment' (the thumb's inline style is Jaspr's; the test measures the edge thumb at both ends, vertical and right to left, and a press landing under the pointer); Flutter slider_test.dart the same name |
| formats the value text in the locale | COVERED | ui_sdk_core/test/slider_test.dart 'slider number formats honor currency, locale and explicit precision'; Jaspr 'currency range formats its output and each thumb' |
| shows as many decimals as the step, so small steps never read as 0 | COVERED | ui_sdk_core/test/number_input_test.dart 'default number and slider readouts show fine steps and preserve incoming fractions' |
| submits a range as start/end | PORTED | test/upstream/slider_test.dart |
| a controller sets the value clamped, snapped and sorted | PORTED | test/upstream/slider_test.dart (also slider_test.dart 'setValues snaps and spaces the proposed range in one change') |
| a controller can't change a disabled or read-only slider | PORTED | test/upstream/slider_test.dart |
| keeps an uncontrolled value inside its range when the bounds change | PORTED | test/upstream/slider_test.dart (the NaN max step has no Dart counterpart: SliderController rejects a non-finite range) |
| a preview it drops leaves the same value handed over unchanged: $value (2 cases) | N/A | upstream instance.preview() has no Dart counterpart (typed options are applied with updateOptions) |
| a thumb's value text follows a change of zero's sign: $from to $to (4 cases) | PORTED | test/upstream/slider_test.dart, after a fix in slider.dart (syncValues treated -0 and 0 as the same value) |
| keeps a single value a number | N/A | Dart slider values are always a List<double>; upstream's number-or-array union has no counterpart |

### slider-selects

| case | class | citation / reason |
|---|---|---|
| no part misses a change | N/A | Guards upstream's per-part `selects` subscriptions (a wrong selector hides a change from one part). Dart has no per-part subscriptions: one instance notification reaches every part, so no part can be skipped. |

### rating

| case | class | citation / reason |
|---|---|---|
| each star holds a radio per step | PORTED | test/upstream/rating_test.dart |
| stars fill up to the score, with a partial star for a fraction | PORTED | test/upstream/rating_test.dart |
| radios are named by their score and split their star | PORTED | test/upstream/rating_test.dart (the inset/width style is renderer work) |
| the controller reads and writes numbers | PORTED | test/upstream/rating_test.dart |
| with a step of %s, setValue refuses %s, which no star has | PORTED | test/upstream/rating_test.dart (5 cases: 4.5, -1, 4.3 at 0.5, 6, NaN) |
| setValue takes a third of a star with a step of 1/3 | PORTED | test/upstream/rating_test.dart |
| setValue takes a half star with a step of 0.5 | PORTED | test/upstream/rating_test.dart |
| pressing the checked star clears a deselectable rating | PORTED | test/upstream/rating_test.dart (also rating_primitive_test 'half-star scores press, preview, rove and deselect') |
| a read-only rating is an image named by its score | COVERED | ui_sdk_core/test/rating_primitive_test.dart 'a read-only rating shows an average between scores' (label '3.7 stars'); role=img and inert are renderer attributes |

### color

| case | class | citation / reason |
|---|---|---|
| reads hex in every length | PORTED | test/upstream/color_test.dart |
| reads named colors and transparent, in any case | PORTED | test/upstream/color_test.dart |
| reads modern and legacy rgb() and hsl() | PORTED | test/upstream/color_test.dart |
| keeps the space a color is written in | PORTED | test/upstream/color_test.dart |
| reads none as a missing channel | PORTED | test/upstream/color_test.dart |
| clamps where CSS clamps | PORTED | test/upstream/color_test.dart |
| returns null for text that isn't a color | PORTED | test/upstream/color_test.dart |
| rejects a long number with a bad suffix in linear time | PORTED | test/upstream/color_test.dart |
| matches CSS Color 4 for sRGB red | PORTED | test/upstream/color_test.dart |
| goes through HSL, HSV and HWB | PORTED | test/upstream/color_test.dart |
| round-trips through every space | PORTED | test/upstream/color_test.dart |
| keeps an out-of-gamut color through HSL | PORTED | test/upstream/color_test.dart |
| marks the hue of a grey as missing | PORTED | test/upstream/color_test.dart |
| counts a missing channel as 0 | PORTED | test/upstream/color_test.dart |
| returns the color itself in its own space, and keeps its alpha | PORTED | test/upstream/color_test.dart |
| writes each space in its CSS syntax | PORTED | test/upstream/color_test.dart |
| writes alpha after a slash, and in hex as a fourth byte | PORTED | test/upstream/color_test.dart |
| rounds to the precision | PORTED | test/upstream/color_test.dart |
| writes HSV as HSL | PORTED | test/upstream/color_test.dart |
| writes a hue lost in conversion as 0 | PORTED | test/upstream/color_test.dart |
| clips a wide color to fit an sRGB format | PORTED | test/upstream/color_test.dart |
| says which screens can show a color | PORTED | test/upstream/color_test.dart |
| maps a color into the gamut, keeping its lightness and hue | PORTED | test/upstream/color_test.dart |
| leaves a color that fits as it is | PORTED | test/upstream/color_test.dart |
| maps colors past white and black to them | PORTED | test/upstream/color_test.dart |
| gives the WCAG 2 contrast ratio | PORTED | test/upstream/color_test.dart |
| measures how different two colors look in Oklab | PORTED | test/upstream/color_test.dart |
| mixes halfway in Oklab by default, like color-mix() | PORTED | test/upstream/color_test.dart |
| takes the shorter way around the hue wheel, or the one asked for | PORTED | test/upstream/color_test.dart |
| mixes premultiplied by alpha, and a missing channel takes the other's | PORTED | test/upstream/color_test.dart |

### color-picker

| case | class | citation / reason |
|---|---|---|
| starts black, written as hex in HSV, and shows its color as a variable | PORTED | test/upstream/color_picker_test.dart |
| reads any CSS color and writes the format, fitting sRGB first | PORTED | test/upstream/color_picker_test.dart |
| the area's thumb names both channels, and a hue survives a trip to gray | PORTED | up/color_picker_test: the area takes Home/End on its x channel and PageUp/PageDown on its y channel; the hue survives (the thumb's aria text is renderer work) |
| a controlled value that comes back as the parts wrote it keeps their color | COVERED | ui_sdk_core/test/color_picker_test.dart 'an echoed color can be vetoed without changing color or committing' (partial: area Home/End not available) |
| a controlled value the parent keeps holds the thumbs and the color, as a slider does | PORTED | up/color_picker_test: sliders take PageUp/PageDown by a tenth of the range |
| a controlled value previewed before it arrives keeps the hue the parts moved to | N/A | upstream preview() render-phase API has no Dart counterpart |
| an owner that passes back another value at once shows that value | PORTED | up/color_picker_test |
| a controlled key step fits the gamut and commits its color before the owner renders | PORTED | up/color_picker_test: `commit` fits a color outside the gamut and commits the fitted color |
| a controlled picker commits a key, a swatch and typed text before its owner renders | PORTED | up/color_picker_test |
| sliders step by one, by ten with Shift, and jump to their ends | PORTED | test/upstream/color_picker_test.dart |
| a slider's track draws its channel, and alpha keeps its transparency | PORTED | test/upstream/color_picker_test.dart (`ColorPickerController.channelGradient`); ui_sdk_jaspr/test/color_picker_gaps_browser_test.dart (`--color-slider-background` on each channel slider) |
| in OKLCH, the value stays inside the gamut and the color moves there once a key commits | PORTED | up/color_picker_test |
| in OKLCH, the hue slider edits the hue | PORTED | test/upstream/color_picker_test.dart: `gamut: null`; the swatch slot's `label` is `describeColor` of the shown color, as its aria-label |
| with no gamut, the value is any color | PORTED | test/upstream/color_picker_test.dart: `gamut: null` maps nothing, so the area's End reaches chroma 0.4 |
| the input reads a color on commit, and text that isn't one goes back | PORTED | test/upstream/color_picker_test.dart |
| a channel input edits one channel in its own units | COVERED | ui_sdk_core/test/color_picker_primitive_test.dart 'a color picker drags, steps, types and picks swatches' |
| a swatch is selected by the color it shows, whatever it's written in | PORTED | test/upstream/color_picker_test.dart |
| a swatch writes its color variable only when the value is a color | PORTED | ui_sdk_jaspr/test/color_picker_gaps_browser_test.dart |
| a swatch outside the gamut is selected once chosen | PORTED | up/color_picker_test: swatches compare in the gamut, as upstream |
| a canceled change leaves the value and the parts as they were | PORTED | test/upstream/color_picker_test.dart |
| disabled and read-only pickers don't change | PORTED | test/upstream/color_picker_test.dart |
| a held key on a thumb commits once, when it comes up or focus leaves | PORTED | test/upstream/color_picker_test.dart, after a fix in color_picker.dart and color_picker_primitive.dart (each keydown committed; key steps now commit on the new `keyUp`, through `ColorPickerController.holdKey`/`releaseKey`); Jaspr color_picker_browser_test 'a held key on the area or a slider commits once, when it comes up or focus leaves' (area keys and native range repeats). Flutter's channel sliders already commit on key up through SdkSlider |
| a drag on the area or a slider stops once the picker turns read-only | PORTED | ui_sdk_jaspr/test/color_picker_gaps_browser_test.dart (a Dart controller's readOnly is fixed, so the picker turns read-only by taking a read-only controller; the drag ends and commits once with the old one) |

### file-input

| case | class | citation / reason |
|---|---|---|
| starts empty, with no drag state | PORTED | test/upstream/file_input_test.dart (drag state flags are tracked by the renderers) |
| addFiles checks files and reports what it added and rejected | PORTED | test/upstream/file_input_test.dart |
| with multiple, new files join the value | PORTED | test/upstream/file_input_test.dart |
| without multiple, a new file replaces the value | PORTED | test/upstream/file_input_test.dart |
| maxFiles counts the files it already holds | PORTED | test/upstream/file_input_test.dart |
| without multiple, a rejected file keeps the one it has | PORTED | test/upstream/file_input_test.dart |
| a full list's rules leave no room, so its drags are rejected | PORTED | test/upstream/file_input_test.dart |
| a batch that's all rejected reaches onReject and changes nothing | PORTED | test/upstream/file_input_test.dart |
| a canceled change keeps the value | COVERED | ui_sdk_core/test/file_input_test.dart 'single replacement, cancellation, reset and rejected-only batches preserve old selection' |
| a controlled value follows its prop | PORTED | test/upstream/file_input_test.dart |
| removeFile, clear and reset | PORTED | test/upstream/file_input_test.dart (Dart's remove reason is FileInputReason.remove; no per-call reason override like 'remove-press') |
| a disabled file input takes nothing and can't open | PORTED | test/upstream/file_input_test.dart |
| the input carries the rules, and a folder picker allows several files | PORTED | test/upstream/file_input_test.dart (accept is a string in Dart, not a list; aria-hidden/tabindex are renderer attributes) |
| one item takes Tab into the list: the first, until another is focused | PORTED | test/upstream/file_input_test.dart |
| a remove button is named after its file | PORTED | test/upstream/file_input_test.dart |
| file keys stay the same for a file and differ between files | PORTED | test/upstream/file_input_na_test.dart :: file keys stay the same for a file and differ between files |
| describes what changed | PORTED | test/upstream/file_input_test.dart (through FileInputController.message) |
| a disabled fieldset disables the trigger, wherever the trigger sits | PORTED | test/upstream/file_input_test.dart |

### files

| case | class | citation / reason |
|---|---|---|
| parses a comma-separated string or a list, trimmed and lowercased | PORTED | test/upstream/files_test.dart (string form; Dart accept takes no list) |
| matches MIME types, wildcards and extensions | PORTED | test/upstream/files_test.dart |
| extensions match the name, whatever MIME type the platform reports | PORTED | test/upstream/files_test.dart |
| ignores MIME parameters and case | PORTED | test/upstream/files_test.dart |
| during a drag, extensions match the types they usually arrive with, and anything else is undecided | PORTED | test/upstream/files_test.dart (Dart acceptsDrag is two-valued: undecided types are accepted, which matches upstream's dragStatus outcome) |
| rejects with every reason, in order | PORTED | test/upstream/files_test.dart |
| accepts the first files up to maxFiles and rejects the rest | PORTED | test/upstream/files_test.dart |
| files rejected for other reasons don't use up maxFiles | PORTED | test/upstream/files_test.dart |
| without multiple, only the first file is accepted | PORTED | test/upstream/files_test.dart |
| validate sees the files of the same batch accepted before, so it catches a duplicate | PORTED | test/upstream/files_test.dart |
| runs validate only on files that passed, and its reason rejects them | PORTED | test/upstream/files_test.dart |
| maxFiles of 0 rejects every file, for a list that's full | PORTED | test/upstream/files_test.dart |
| maxFiles of 0 rejects every file without multiple too | PORTED | test/upstream/files_test.dart |
| drag status: rejects a type accept rules out, or too many items | PORTED | test/upstream/files_test.dart |
| reads every batch of a folder, not just the first | PORTED | ui_sdk_jaspr/test/files_gaps_browser_test.dart (`readDroppedEntries`) |
| walks nested folders and remembers each file's path | PORTED | ui_sdk_jaspr/test/files_gaps_browser_test.dart |
| stops at the limit and skips system files | PORTED | ui_sdk_jaspr/test/files_gaps_browser_test.dart |
| a folder that fails to read keeps what was read | PORTED | ui_sdk_jaspr/test/files_gaps_browser_test.dart (each entry's failure is caught, as upstream; `onError` hears it) |
| formats file sizes in the locale | PORTED | test/upstream/files_test.dart |
| a size that rounds up to 1000 of a unit reads as the next unit | PORTED | test/upstream/files_test.dart |

### date

| case | class | citation / reason |
|---|---|---|
| a real date is an ISO date, and an impossible one isn't | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| dates split into their parts and back | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| a Date gives the year, month and day its user saw, in any time zone | N/A | Tests upstream's internal toISODate coercion of a JS Date in the local time zone; Dart date APIs take ISO date strings only (isoDate(year, month, day) builds one), with no Date/DateTime coercion path. |
| anything with a year, month and day converts, like a Temporal.PlainDate | N/A | Structural duck typing of a Temporal.PlainDate-like object in toISODate; Dart date values are typed ISO strings, so an arbitrary object can't be passed. |
| months have their lengths, with February 29 in leap years only | COVERED | ui_sdk_core/test/calendar_test.dart 'month navigation clamps leap years and respects the first weekday' |
| adding days crosses months, years and daylight saving changes | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| adding months keeps the day where it can | COVERED | ui_sdk_core/test/calendar_test.dart 'month navigation clamps leap years and respects the first weekday' |
| adding years moves February 29 to February 28 in a common year | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| arithmetic stays within the years an ISO date can hold | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| days between counts whole days, whatever the time zone | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| weekdays count from Sunday, like Date#getDay | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| weeks start on the day asked for | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| the end of the month is its last day | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| a date is clamped between optional bounds | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| a date that isn't real throws, so a bad value fails loudly | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| six weeks starting on Sunday, with the months around it filling in | COVERED | ui_sdk_core/test/calendar_primitive_test.dart 'slots describe the grid and days, and keys restore focus' |
| weeks start on the locale's day | COVERED | ui_sdk_core/test/calendar_test.dart 'week starts follow the region, likely script region and explicit overrides' |
| without fixed weeks, a grid has only the weeks the month touches | PORTED | test/upstream/date_test.dart (`iso_date.dart`: string ISO date helpers) |
| follows the locale's region | COVERED | ui_sdk_core/test/calendar_test.dart 'week starts follow the region, likely script region and explicit overrides' |
| a tag's -u-fw- extension wins | COVERED | ui_sdk_core/test/calendar_test.dart 'week starts follow the region, likely script region and explicit overrides' |
| engines without week info fall back to CLDR's regions | PORTED | test/upstream/date_na_test.dart :: engines without week info fall back to CLDR's regions (Dart always uses the CLDR table) |
| a tag Intl rejects starts weeks on Monday | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| a date's label is its long form in the locale | COVERED | ui_sdk_core/test/date_text_test.dart 'accessible dates use contextual month names, eras and locale digits' |
| labels never move a day, whatever the runtime's time zone | COVERED | ui_sdk_core/test/calendar_test.dart 'day labels retain language, calendar era and digit overrides' (Dart dates are civil, no TZ shift) |
| a locale on another calendar labels the Gregorian grid it shows | COVERED | ui_sdk_core/test/calendar_test.dart 'day labels retain language, calendar era and digit overrides' |
| ranges read as one phrase, with the same spaces on every ICU | COVERED | ui_sdk_core/test/calendar_test.dart 'interval headings share fields and preserve distinct era and year names' |
| month names stand alone, as a heading or a select shows them | COVERED | ui_sdk_core/test/calendar_test.dart 'period choices use standalone months and the era on January 1' |
| weekday names start on the day asked for | COVERED | ui_sdk_core/test/calendar_test.dart 'two-letter weekdays preserve whole characters and distinct headings' |
| two-letter weekday names fall back to short ones where they'd repeat | PORTED | test/upstream/date_test.dart (`DateTextFormat.weekdayNames(CalendarWeekdayFormat.twoLetter)`; the list starts on Sunday) |
| two-letter weekday names cut between whole characters | PORTED | test/upstream/date_test.dart |
| today is the date in the time zone asked for | COVERED | ui_sdk_core/test/calendar_test.dart 'today uses the requested zone across midnight and DST' |
| each locale's numeric order and separator | COVERED | ui_sdk_core/test/date_text_test.dart 'numeric display and field hints use the same local grammar' |
| placeholders use the locale's own letters where its script has capitals | COVERED | ui_sdk_core/test/date_text_test.dart 'numeric display and field hints use the same local grammar' |
| right-to-left locales have no invisible marks in their hint | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads the locale's order with any separator | COVERED | ui_sdk_core/test/date_text_test.dart 'typed dates follow local field order, digits, names and calendar years' |
| reads the full-width digits East Asian input methods commit | PORTED | test/upstream/number_test.dart (full-width digits) |
| reads ISO dates in any locale | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads digits alone, as a phone's number pad types them | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| two-digit years land near the reference year | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| a missing year is the reference year | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads month names, short or long, in the locale | COVERED | ui_sdk_core/test/date_text_test.dart 'typed dates follow local field order, digits, names and calendar years' |
| reads a pasted label with its weekday | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads the words some locales write between numbers | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads the long date each locale shows, with its month name as written there | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads a month name date in the numeric order when the long one doesn't fit, and numbers as numbers | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads a locale's own order before the ISO shape, and the short date's order when typed with its separator | PORTED | test/upstream/date_test.dart (`parseDate` / `DateTextFormat`) |
| reads years in the calendar the locale writes them in | COVERED | ui_sdk_core/test/date_text_test.dart 'typed dates follow local field order, digits, names and calendar years' |
| reads the locale's own digits | COVERED | ui_sdk_core/test/date_text_test.dart 'typed dates follow local field order, digits, names and calendar years' |
| text that isn't a real date gives undefined | COVERED | ui_sdk_core/test/date_text_test.dart 'invalid calendar dates, era boundaries and ambiguous month names stay invalid' |

### date-input

| case | class | citation / reason |
|---|---|---|
| follow the locale's order, separators and clock | PORTED | test/upstream/date_input_test.dart |
| a digit that leaves no room for another finishes its segment | COVERED | ui_sdk_core/test/date_input_primitive_test.dart 'a date input edits, steps and moves between segments' |
| a digit that doesn't fit starts the segment over | PORTED | test/upstream/date_input_test.dart |
| a zero waits for the digit after it | PORTED | test/upstream/date_input_test.dart |
| arrow keys wrap within a segment and leave the others alone | PORTED | test/upstream/date_input_test.dart |
| a day past its month's end becomes the month's last day | PORTED | test/upstream/date_input_test.dart |
| a 12 hour clock keeps AM and PM apart from the hour | PORTED | test/upstream/date_input_test.dart |
| values take the input's shape | PORTED | test/upstream/date_input_test.dart |
| a bound with a date alone takes the whole day | PORTED | test/upstream/date_input_test.dart |
| shows its value in the locale's segments and submits the ISO date | PORTED | test/upstream/date_input_test.dart |
| each segment is a spin button named by its unit | COVERED | ui_sdk_core/test/date_input_primitive_test.dart 'a date input edits, steps and moves between segments' |
| typing fills a segment and moves on once it's done | COVERED | ui_sdk_core/test/date_input_primitive_test.dart 'a date input edits, steps and moves between segments' |
| a separator moves on from a segment with a digit in it | PORTED | test/upstream/date_input_test.dart (`DateInputController.separatorTyped` through the primitive); ui_sdk_flutter/test/date_input_test.dart; the Jaspr segment input uses it too |
| arrow keys step the segment, and left and right move between segments | COVERED | ui_sdk_core/test/date_input_primitive_test.dart 'a date input edits, steps and moves between segments' |
| left and right follow the page's direction | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart (Jaspr SdkDateInput reads the segment's computed direction) |
| Backspace empties a segment, then moves back, and the value goes | COVERED | ui_sdk_core/test/date_input_test.dart 'month edits clamp leap days and empty segments clear the ISO value' |
| Backspace works from the key alone, as WebKit sends no beforeinput on an empty segment | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart (SdkDateInput handles Backspace/Delete on keydown: empties the segment, then moves back) |
| a partly filled date is a bad input until it's whole | PORTED | test/upstream/date_input_test.dart |
| a value outside the bounds or on an unavailable date is invalid | PORTED | test/upstream/date_input_test.dart |
| a controlled value that's turned down puts the segments back | COVERED | ui_sdk_core/test/date_input_test.dart 'edits can be vetoed without changing the segment buffer' |
| a canceled change keeps the value | COVERED | ui_sdk_core/test/date_input_test.dart 'edits can be vetoed without changing the segment buffer' |
| a date and time adds hour, minute and AM/PM | PORTED | test/upstream/date_input_test.dart |
| the page's language orders the segments | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart (new `DateInputApi.inheritLocale`, called by the Jaspr primitive binding with the page language); Flutter covered by date_picker_test 'inherited language updates the editor and keeps unfinished typing' |
| pasting a whole date sets it | PORTED | test/upstream/date_input_test.dart |
| pasting a date in the locale's order sets it | PORTED | test/upstream/date_input_test.dart |
| February 29 stays while its leap year is typed | PORTED | test/upstream/date_input_test.dart |
| an input outside its form still stops that form submitting | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |
| a form reset goes back to the default value | COVERED | ui_sdk_core/test/upstream/controlled_reset_test.dart / reset_disabled_test.dart (date input reset) |
| shows hours and minutes on the locale's clock | PORTED | test/upstream/date_input_test.dart |
| P chooses PM and A chooses AM where both local names start with P | PORTED | test/upstream/date_input_test.dart |
| typing a time on a 24 hour clock | COVERED | ui_sdk_core/test/date_input_primitive_test.dart 'a time input edits hours and minutes; agents set and clear' |
| Enter keeps a digit still waiting for the next, before the form submits | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart 'Enter keeps a digit still waiting for the next, before the form submits' |
| arrow keys wrap minutes without moving the hour | COVERED | ui_sdk_core/test/date_input_test.dart 'time and date-time support independent stepping and date-only bounds' |
| an empty segment starts at its first value on ArrowUp and its last on ArrowDown | PORTED | test/upstream/date_input_test.dart |
| a time after max is invalid | PORTED | test/upstream/date_input_test.dart |
| submits a form inside a shadow root | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart (new ui_sdk_jaspr lib/src/segment_submit.dart `bindSegmentSubmit`, bound to SdkDateInput's segments) |
| leaves a form with an image button to the browser | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |

### date-picker

| case | class | citation / reason |
|---|---|---|
| a typed date in the locale's order becomes the value on blur, and shows in that format | PORTED | test/upstream/date-picker_test.dart |
| German reads day first | PORTED | test/upstream/date-picker_test.dart |
| text that isn't a pickable date stays as typed and marks the input invalid until it's fixed | PORTED | test/upstream/date-picker_test.dart |
| a new value from elsewhere replaces text being typed | PORTED | test/upstream/date-picker_test.dart |
| a value set from code turns the calendar to it | PORTED | test/upstream/date-picker_test.dart |
| a controlled value set from code turns the calendar once its owner passes it back | COVERED | ui_sdk_core/test/date_picker_test.dart 'a controlled date reveals the accepted value on owner writeback' |
| a controlled value its owner turns down or replaces takes the calendar with it | COVERED | ui_sdk_core/test/date_picker_test.dart 'a value callback may echo, replace or put back the requested date' |
| a value onValueChange replaced turns the calendar to what it kept | COVERED | ui_sdk_core/test/date_picker_test.dart 'a value callback may echo, replace or put back the requested date' |
| a value onValueChange put back leaves the calendar on it | COVERED | ui_sdk_core/test/date_picker_test.dart 'a value callback may echo, replace or put back the requested date' |
| a value onValueChange echoes still turns the calendar to it | COVERED | ui_sdk_core/test/date_picker_test.dart 'a value callback may echo, replace or put back the requested date' |
| the calendar follows the value a binding writes, whatever onValueChange asked for | PORTED | test/upstream/date-picker_test.dart |
| clearing the text clears the value | PORTED | test/upstream/date-picker_test.dart |
| picking a day sets the value and closes the popup, unless closeOnSelect is false | PORTED | test/upstream/date-picker_test.dart |
| the trigger opens and closes the popup, and names the date chosen | PORTED | test/upstream/date-picker_test.dart |
| Alt+ArrowDown in the input opens the popup, and Enter commits | COVERED | ui_sdk_flutter/test/date_picker_test.dart 'Alt+Down in a date field focuses the calendar day for keyboard selection' |
| a range takes each end from its own input, and waits for both | PORTED | test/upstream/date-picker_test.dart |
| a range end before its start, or one that breaks the range rules, is invalid | PORTED | test/upstream/date-picker_test.dart |
| picking a range in the calendar shows its start in the start input while the end is picked | COVERED | ui_sdk_core/test/date_picker_test.dart 'a typed range start can finish in the calendar and a picked start in the editor' |
| presets select their value and Clear clears it | PORTED | test/upstream/date-picker_test.dart |
| a preset with a date people can't pick is disabled and selects nothing | PORTED | test/upstream/date-picker_test.dart |
| a range preset the range rules don't allow is disabled and selects nothing | PORTED | test/upstream/date-picker_test.dart |
| a controller can't set a date people can't pick | PORTED | test/upstream/date-picker_test.dart |
| a controller can't set text that isn't a date, and the value stays | PORTED | test/upstream/date-picker_test.dart |
| a controller can't change a disabled or read-only picker, but the browser's restore can | PORTED | test/upstream/date-picker_test.dart |
| a form reset puts the default value back | PORTED | test/upstream/date-picker_test.dart |
| a disabled fieldset disables it | PORTED | test/upstream/date-picker_test.dart |
| a field a framework rendered before its root read the page's language keeps its date | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |
| with nothing selected, an open after $bound moves shows today's month within the bounds (2 cases) | PORTED | test/upstream/date_picker_test.dart, after a fix in date_picker.dart and date_picker_primitive.dart (an empty open went back to the month a rebuilt picker was browsing, not `defaultMonth` or today's month within the new bounds) |
| a date it holds that people can't pick is invalid and blocks its form | PORTED | test/upstream/date_picker_test.dart, after a fix in date_picker.dart (`invalid(index)` only reported rejected text; `validDraft` already blocked the form); Jaspr date_gaps_browser_test 'a date it holds $name is invalid and blocks its form' |
| a range marks the end it holds that people can't pick | PORTED | test/upstream/date_picker_test.dart |

### parse-date-eras

| case | class | citation / reason |
|---|---|---|
| reads a year in its era or a month in letters: %s %s | COVERED | ui_sdk_core/test/date_text_test.dart 'typed dates follow local field order, digits, names and calendar years' (all 10 upstream rows: Japanese era years, ROC, Buddhist, Arabic ROC, Hawaiian month letters) |
| refuses a date outside its era: %s %s | COVERED | ui_sdk_core/test/date_text_test.dart 'invalid calendar dates, era boundaries and ambiguous month names stay invalid' (平成31年5月1日 and 民國前1/10/16) |

### calendar

| case | class | citation / reason |
|---|---|---|
| matchers name dates by data or by function | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| keys move by day, week, month and year, and stop at min and max | COVERED | ui_sdk_core/test/calendar_primitive_test.dart 'slots describe the grid and days, and keys restore focus' |
| the months turn only as far as a date needs | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a range starts, ends on either side of its start, and keeps its start through an end the rules refuse | COVERED | ui_sdk_core/test/calendar_test.dart 'range preserves anchor across forbidden dates and vetoes' |
| outside days show only at the outer edges of the months shown | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| renders a month with its weekdays, heading and labels | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| monthFormat writes the heading's month names, while the grid keeps the full name | COVERED | ui_sdk_core/test/calendar_test.dart 'month headings name the era on the first day and grids use full month names' |
| the heading's state has the first month shown, to format it yourself | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| the page's language sets the names and the first day of the week | COVERED | ui_sdk_flutter/test/calendar_test.dart 'standalone calendar adopts the locale of its widget tree' |
| the tab stop starts on the selection, else today, else the first date that can be picked | COVERED | ui_sdk_core/test/date_picker_test.dart 'reopening returns to the selection, today or the first available default-month day' |
| server markup has one tab stop and no today, which waits for the client | PORTED | ui_sdk_jaspr/test/calendar_gaps_server_test.dart (new `CalendarController.todayFromClock` / `serverTabStop`; SdkCalendar server markup leaves a clock today to the client) |
| arrow keys move by day and week, into the next month as it renders | COVERED | ui_sdk_flutter/test/calendar_test.dart 'keyboard focus follows a day across month boundaries' |
| Page Up and Down turn months, with Shift years, and Home and End go to the week's ends | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| Left and Right swap in a right-to-left page | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |
| keys stop at min and max, and so do Previous and Next | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| Previous and Next turn the month and keep the tab stop in the grid | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a press or Enter selects one date | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| multiple mode toggles dates and keeps them sorted | COVERED | ui_sdk_core/test/calendar_test.dart 'multiple toggles once per civil day and keeps values sorted' |
| a range previews as the end moves, changes once both ends are picked, and Escape drops its start | COVERED | ui_sdk_core/test/calendar_primitive_test.dart 'range days preview, cancel and report their range position' |
| a range previews to the focused day once the pointer leaves the days | PORTED | test/upstream/calendar_test.dart (new `CalendarGridState.leave` and `CalendarController.previewFocused`); Jaspr calendar_browser_test and Flutter calendar_test 'a range previews to the focused day once the pointer leaves the days' |
| a range keeps to minDays, maxDays and unavailable dates, keeping its start through an end they refuse | COVERED | ui_sdk_core/test/calendar_test.dart 'range preserves anchor across forbidden dates and vetoes' |
| while a range is picked, the days that can't end it read as disabled | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a range ends before its start, which then becomes its end, and previews that way | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| the root state and its events follow the tab stop and a range's start | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| canceling a focus change keeps focus on the day it was on | COVERED | ui_sdk_core/test/calendar_test.dart 'vetoing echoed month and range changes preserves focus and anchor' |
| pressing another month's day before min keeps the month and focus where they were | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| pressing another month's day after max keeps the month | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| pressing another month's day before a min in the middle of that month keeps the month | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| pressing another month's unavailable day within min and max still shows its month, picking nothing | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a press whose focus change is canceled asks once, as a press | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a Safari press focuses the day it clicks | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |
| a Safari press on a day a refused press left focuses it once focus is allowed | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |
| a refused press released off its day doesn't keep a later click from focusing it | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |
| a refused press that never clicks, like a right-button one, doesn't keep a later click from focusing its day | PORTED | ui_sdk_jaspr/test/date_gaps_browser_test.dart |
| a %s press on a day before min or after max leaves focus where it was | COVERED | ui_sdk_flutter/test/calendar_test.dart 'a tap on an out-of-bounds date leaves arrow navigation on the active day' |
| an unavailable day still takes focus from a press | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| canceling an anchor change keeps a range's start as it was | COVERED | ui_sdk_core/test/calendar_test.dart 'vetoing echoed month and range changes preserves focus and anchor' |
| deselectable clears the selected date when it's pressed again | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| unavailable dates are focusable but can't be picked | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| two months show side by side, with outside days only at the edges | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| pressing a day of the next month selects it and turns to it | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a controlled month changes only when the app passes it, and focus follows | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a controller selects, turns months and focuses dates | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a controller can't select a date people can't pick | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a controller can't select text that isn't a date, and the value stays | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a controller can't select on a disabled or read-only calendar | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| disabled leaves no tab stop and picks nothing; read only focuses but picks nothing | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| a value of the wrong shape for its mode reads as nothing selected | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| days hear only the changes that can affect them | N/A | Checks that upstream's per-part `selects` narrow which days are notified (a render optimization); Dart has no per-part subscriptions, every part re-resolves on the instance notification. |
| the month and year selects offer the months and years, with those past min and max disabled | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| the year select labels a year below 100 as that year | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| picking a month or a year turns the calendar there, kept between min and max | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |
| months that aren't a finite number show one month | PORTED | ui_sdk_core/test/upstream/calendar_test.dart |

### scroll-picker

| case | class | citation / reason |
|---|---|---|
| is the index of the option whose center it is | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| is fractional between two centers | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| carries on at the spacing of the last two past either end | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| follows options of different sizes | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| is 0 with fewer than two options | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| rounds to the nearest option | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| stays within the options | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| skips a disabled option for the closer neighbor | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| skips several disabled options | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| is -1 when every option is disabled | PORTED | ui_sdk_core/test/upstream/scroll_picker_test.dart |
| writes each option's offset from the center, and removes it on cleanup | PORTED | ui_sdk_jaspr/test/scroll_picker_browser_test.dart (browser, real CSS layout) |
| centers the selected option under a transform that scales the list | PORTED | ui_sdk_jaspr/test/scroll_picker_browser_test.dart (browser, real CSS layout) |
| a list with a fractional height isn't taken for a scaled one | PORTED | ui_sdk_jaspr/test/scroll_picker_browser_test.dart (browser, real CSS layout) |
| bound while hidden, a scroll as the list shows centers the selected option and selects nothing | PORTED | ui_sdk_jaspr/test/scroll_picker_browser_test.dart (browser, real CSS layout) |
| a value set from outside moves focus from the old option to the new one | PORTED | ui_sdk_jaspr/test/scroll_picker_browser_test.dart (browser, real CSS layout) |
| a Page Down reports the option it moves to | PORTED | ui_sdk_jaspr/test/scroll_picker_browser_test.dart (browser, real CSS layout) |

### reset-disabled

| case | class | citation / reason |
|---|---|---|
| a disabled select returns to its default on a form reset | PORTED | test/upstream/reset_disabled_test.dart |
| a disabled combobox returns to its default on a form reset | PORTED | test/upstream/reset_disabled_test.dart |
| a disabled listbox returns to its default on a form reset | PORTED | test/upstream/reset_disabled_test.dart |

### controlled-reset

| case | class | citation / reason |
|---|---|---|
| a controlled select with no default keeps its value on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled select with a default returns to it on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled combobox with no default keeps its value on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled combobox with a default returns to it on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled listbox with no default keeps its value on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled listbox with a default returns to it on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled radioGroup with no default keeps its value on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled radioGroup with a default returns to it on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled slider with no default keeps its value on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled slider with a default returns to it on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled checkboxGroup with no default keeps its value on a form reset | PORTED | test/upstream/controlled_reset_test.dart |
| a controlled checkboxGroup with a default returns to it on a form reset | PORTED | test/upstream/controlled_reset_test.dart |

### component-validity

| case | class | citation / reason |
|---|---|---|
| a component's message blocks the input until it clears it | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: component validity (new lib/src/component_validity.dart setComponentValidity, used by date_input and date_picker) |
| clearing puts back the message the app had set | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: component validity |
| a message the app sets while the component holds one stays when the component clears | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: component validity |
| fields hear each change, and nothing when the message stays the same | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: component validity (onValidityChange; SdkField re-reads its control on it) |
| clearing while the input is disabled leaves it valid once enabled | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: component validity |
| a message the app had set comes back when the component clears while disabled | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: component validity |

### is-composing

| case | class | citation / reason |
|---|---|---|
| an Enter during composition, and Safari's last one, belong to the input method | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart (`isComposingKey`; the textarea submit shortcut now uses it, so Safari's keyCode 229 Enter submits nothing) |
| reads React's events through nativeEvent | N/A | React synthetic events |
| reads an input event for a half-typed word, from the DOM or React's onChange | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart (`isComposingInput`; the React onChange half has no Dart counterpart) |

### caret-composition

| case | class | citation / reason |
|---|---|---|
| a committed composition reports the whole commit, as Chrome fires no input after it | PORTED | ui_sdk_jaspr/test/text_gaps_browser_test.dart (`TextFieldAdapter`) |

### input-history

| case | class | citation / reason |
|---|---|---|
| ArrowUp steps back, ArrowDown forward, and past the newest brings back the draft | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| puts the caret at the end of the recalled value | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| keeps edits to a recalled value while browsing | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| starts over from the newest when the entries change | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| notices entries added to the same array | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| a canceled change keeps the value and the key | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| leaves the keys alone with a modifier, while read-only, with a popup open, or on a number or email field | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| does nothing without entries | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| reaches the entries only from the first line going up and the last going down | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| leaves the keys alone while text is selected | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| leaves the keys to a menu open on the textarea, which marks it with data-open | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| steps through lists of tokens where its own edge says so | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |
| values made again from the same messages keep their place, and a new one doesn't move it | PORTED | ui_sdk_core/test/upstream/input_history_test.dart (`InputHistory`, `HistoryKey`, `HistoryField`); DOM adapter `inputHistoryKeydown` in ui_sdk_jaspr/test/input_history_browser_test.dart; Flutter `inputHistoryKeyEvent` in ui_sdk_flutter/test/input_history_test.dart |

### history

| case | class | citation / reason |
|---|---|---|
| undo puts back what the agent changed | PORTED | test/upstream/history_test.dart (also observation_test.dart 'source undo preserves a later human edit...') |
| an undo a change callback refuses is reported, and its entry stays applied | PORTED | test/upstream/history_test.dart |
| a seek a change callback refuses is reported, and the position stays | PORTED | test/upstream/history_test.dart (Dart seek returns false instead of the refused entries) |
| an undo a controlled owner doesn't take is reported, and its entry stays applied | PORTED | test/upstream/history_test.dart |
| a replaced act method is rejected before restoring can bypass its guard | N/A | Dart SdkHistory takes an ObservationRegistry, not an agent object whose act method can be spread and replaced |
| undo preserves a human edit to same control while permission is pending | PORTED | test/upstream/history_pending_test.dart :: history (same name; SdkHistory(allow:) with `undoSourceAsync`/`seekAsync`, which return the entries they couldn't restore; a human edit to the same control while allow decides wins and fails that restore) |
| undo preserves a human edit to another control while permission is pending | PORTED | test/upstream/history_pending_test.dart :: history (same name; SdkHistory(allow:) with `undoSourceAsync`/`seekAsync`, which return the entries they couldn't restore; a human edit to the same control while allow decides wins and fails that restore) |
| undo preserves a human edit to no edit while permission is pending | PORTED | test/upstream/history_pending_test.dart :: history (same name; SdkHistory(allow:) with `undoSourceAsync`/`seekAsync`, which return the entries they couldn't restore; a human edit to the same control while allow decides wins and fails that restore) |
| seek preserves a human edit to same control while permission is pending | PORTED | test/upstream/history_pending_test.dart :: history (same name; SdkHistory(allow:) with `undoSourceAsync`/`seekAsync`, which return the entries they couldn't restore; a human edit to the same control while allow decides wins and fails that restore) |
| seek preserves a human edit to another control while permission is pending | PORTED | test/upstream/history_pending_test.dart :: history (same name; SdkHistory(allow:) with `undoSourceAsync`/`seekAsync`, which return the entries they couldn't restore; a human edit to the same control while allow decides wins and fails that restore) |
| seek preserves a human edit to no edit while permission is pending | PORTED | test/upstream/history_pending_test.dart :: history (same name; SdkHistory(allow:) with `undoSourceAsync`/`seekAsync`, which return the entries they couldn't restore; a human edit to the same control while allow decides wins and fails that restore) |
| undo acknowledges decimal restoration with refusal false | PORTED | test/upstream/history_test.dart (same name) |
| undo acknowledges decimal restoration with refusal true | PORTED | test/upstream/history_test.dart (same name) |
| seek acknowledges decimal restoration with refusal false | PORTED | test/upstream/history_test.dart (same name) |
| seek acknowledges decimal restoration with refusal true | PORTED | test/upstream/history_test.dart (same name) |

### history-live

| case | class | citation / reason |
|---|---|---|
| undo/seek preserves an unfinished human edit with default coalescing: false/true (4 cases) | PORTED | test/upstream/history_pending_test.dart :: history-live (Dart's number input settles every change, so the unfinished edit is a staged `change(step: true)` on an attached control, as a renderer stages one) |

### value-label-locale

| case | class | citation / reason |
|---|---|---|
| a Select's value joins its labels like the server's until the trigger binds, then in Spanish | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: on a Spanish page (SdkSelect joins in the page language after its first frame); server half in ui_sdk_jaspr/test/forms_gaps_server_test.dart |
| a Combobox's value joins its labels like the server's until the input binds, then in Spanish | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: on a Spanish page (ComboboxController.setValueLocale, set by Jaspr once the input binds) |
| a Combobox whose input is in its popup joins them in Spanish once its trigger binds | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: on a Spanish page |

### value-wrappers

| case | class | citation / reason |
|---|---|---|
| a value wrapper added after binding stays through unbinding and binding again | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: value wrappers (watchTextWrites) |
| binding again wraps anew once a later layer took its wrapper off with ours | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: value wrappers |
| unbinding with nothing wrapped after puts the element's own value back | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: value wrappers |

### locale

| case | class | citation / reason |
|---|---|---|
| keeps a tag Intl accepts, canonicalized | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: locale tags (toLocale extracted in dom_tree.dart) |
| reads POSIX tags, with their encoding and modifier dropped | COVERED | ui_sdk_jaspr/test/number_stepper_browser_test.dart 'the nearest page language controls display and parsing...' (lang de_DE.UTF-8); also calendar/date_picker/gauge browser tests |
| gives undefined for a tag Intl rejects, or none | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: locale tags |
| a page with a POSIX lang formats numbers without throwing | COVERED | ui_sdk_jaspr/test/number_stepper_browser_test.dart (same test) |
| falls back to the user's language when the page's is unusable | PORTED | ui_sdk_jaspr/test/forms_gaps_browser_test.dart :: locale tags (pageLocale and userLocale) |
| is undefined on the server | PORTED | ui_sdk_jaspr/test/forms_gaps_server_test.dart (userLocale and toLocale are null off the web) |
| Slider and Number Input render the same on a German server as on an American one | PORTED | test/upstream/locale_test.dart (two tests: number input, slider) after the slider 'en' fallback fix |
