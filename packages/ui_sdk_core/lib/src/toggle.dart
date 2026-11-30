enum CheckState { unchecked, checked, mixed }

/// Binary user activation resolves an indeterminate value to checked.
CheckState toggleCheck(CheckState value) =>
    value == CheckState.checked ? CheckState.unchecked : CheckState.checked;
