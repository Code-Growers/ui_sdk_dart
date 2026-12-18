enum SuggestionReason {
  input,
  choose,
  navigate,
  dismiss,
  anchorHidden,
  imperative,
  triggerPress,
  clearPress,
  escapeKey,
  focusOut,
  outsidePress,
  swipe,

  /// Android's back gesture.
  back,

  /// Enter committed the editor text with no suggestion highlighted.
  inputCommit,

  /// The control left the page while its list was open.
  unmount,
}
