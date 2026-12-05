// What a field offers as someone types: a phone's keys and Return key,
// autofill, and corrections.

/// What a phone labels the Return key, through `enterkeyhint`.
enum EnterKeyHint { enter, done, go, next, previous, search, send }

/// The kinds of field [inputHints] knows.
enum InputHintKind {
  search('search'),
  email('email'),
  tel('tel'),
  url('url'),
  oneTimeCode('one-time-code'),
  numeric('numeric'),
  decimal('decimal'),
  name('name'),
  username('username'),
  currentPassword('current-password'),
  newPassword('new-password'),
  postalCode('postal-code'),
  message('message');

  const InputHintKind(this.attribute);

  /// The kind as HTML spells it.
  final String attribute;
}

/// The hints [inputHints] gives a field. [attributes] spells them as HTML
/// attributes for an `<input>` or `<textarea>`; your own attributes after
/// them win.
class InputHints {
  const InputHints({
    this.inputMode,
    this.enterKeyHint,
    this.autoComplete,
    this.autoCapitalize,
    this.autoCorrect,
    this.spellCheck,
  });

  /// `search`, `email`, `tel`, `url`, `numeric` or `decimal`.
  final String? inputMode;
  final EnterKeyHint? enterKeyHint;
  final String? autoComplete;

  /// `none`, `sentences`, `words` or `characters`.
  final String? autoCapitalize;
  final bool? autoCorrect, spellCheck;

  InputHints _withEnter(EnterKeyHint? enter) => InputHints(
    inputMode: inputMode,
    enterKeyHint: enter ?? enterKeyHint,
    autoComplete: autoComplete,
    autoCapitalize: autoCapitalize,
    autoCorrect: autoCorrect,
    spellCheck: spellCheck,
  );

  Map<String, String> get attributes => {
    'inputmode': ?inputMode,
    'enterkeyhint': ?enterKeyHint?.name,
    'autocomplete': ?autoComplete,
    'autocapitalize': ?autoCapitalize,
    if (autoCorrect case final on?) 'autocorrect': on ? 'on' : 'off',
    if (spellCheck case final on?) 'spellcheck': '$on',
  };

  @override
  bool operator ==(Object other) =>
      other is InputHints &&
      other.inputMode == inputMode &&
      other.enterKeyHint == enterKeyHint &&
      other.autoComplete == autoComplete &&
      other.autoCapitalize == autoCapitalize &&
      other.autoCorrect == autoCorrect &&
      other.spellCheck == spellCheck;

  @override
  int get hashCode => Object.hash(
    inputMode,
    enterKeyHint,
    autoComplete,
    autoCapitalize,
    autoCorrect,
    spellCheck,
  );

  @override
  String toString() => 'InputHints($attributes)';
}

// Typed exactly as it's meant, like an address or a code: no capitals,
// corrections or spelling marks.
InputHints _exact({String? inputMode, required String autoComplete}) =>
    InputHints(
      inputMode: inputMode,
      autoComplete: autoComplete,
      autoCapitalize: 'none',
      autoCorrect: false,
      spellCheck: false,
    );

final _kinds = <InputHintKind, InputHints>{
  InputHintKind.search: const InputHints(
    inputMode: 'search',
    enterKeyHint: EnterKeyHint.search,
    autoComplete: 'off',
    autoCapitalize: 'none',
    spellCheck: false,
  ),
  InputHintKind.email: _exact(inputMode: 'email', autoComplete: 'email'),
  InputHintKind.tel: const InputHints(inputMode: 'tel', autoComplete: 'tel'),
  InputHintKind.url: _exact(inputMode: 'url', autoComplete: 'url'),
  InputHintKind.oneTimeCode: _exact(
    inputMode: 'numeric',
    autoComplete: 'one-time-code',
  ),
  InputHintKind.numeric: const InputHints(
    inputMode: 'numeric',
    autoComplete: 'off',
  ),
  InputHintKind.decimal: const InputHints(
    inputMode: 'decimal',
    autoComplete: 'off',
  ),
  InputHintKind.name: const InputHints(
    autoComplete: 'name',
    autoCapitalize: 'words',
    autoCorrect: false,
    spellCheck: false,
  ),
  InputHintKind.username: _exact(autoComplete: 'username'),
  InputHintKind.currentPassword: _exact(autoComplete: 'current-password'),
  InputHintKind.newPassword: _exact(autoComplete: 'new-password'),
  InputHintKind.postalCode: const InputHints(
    autoComplete: 'postal-code',
    autoCapitalize: 'characters',
    autoCorrect: false,
    spellCheck: false,
  ),
  InputHintKind.message: const InputHints(
    enterKeyHint: EnterKeyHint.send,
    autoComplete: 'off',
    autoCapitalize: 'sentences',
    autoCorrect: true,
    spellCheck: true,
  ),
};

/// The hints that suit a field of [kind]: a phone's keys and Return key,
/// autofill, and capitals, corrections and spelling. [enter] labels the
/// Return key in place of the kind's own, like [EnterKeyHint.next] for a
/// field with more after it.
InputHints inputHints(InputHintKind kind, {EnterKeyHint? enter}) =>
    _kinds[kind]!._withEnter(enter);
