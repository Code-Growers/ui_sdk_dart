/// Constraint-validation flags shared by native HTML controls and Flutter validators.
enum FieldValidity {
  valueMissing,
  typeMismatch,
  patternMismatch,
  tooLong,
  tooShort,
  rangeUnderflow,
  rangeOverflow,
  stepMismatch,
  badInput,
  customError,
}

class FieldText {
  const FieldText(this.id, this.text);
  final String id, text;
}

class FieldErrorMessage extends FieldText {
  const FieldErrorMessage(super.id, super.text, {this.match, this.visible});
  final FieldValidity? match;
  final bool? visible;

  bool shows({
    required bool invalid,
    required bool disabled,
    required bool external,
    required Set<FieldValidity> flags,
  }) =>
      visible ??
      (!disabled &&
          invalid &&
          (match == null || !external && flags.contains(match)));
}
