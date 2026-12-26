import 'controller.dart';
import 'observation.dart';
import 'primitive.dart';
import 'primitive_schema.dart';
import 'token_input.dart';

class SdkTokenInputOptions {
  /// Renders [controller]'s text and tokens.
  const SdkTokenInputOptions({
    required this.id,
    required TokenInputController this.controller,
    this.label = 'Message',
    this.placeholder,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
    this.onSubmit,
    this.submitShortcut = 'mod+enter',
  }) : value = null,
       defaultValue = const [],
       onValueChange = null,
       codec = const TokenCodec(),
       deletion = TokenDeletion.whole,
       copyAsLabel = false,
       historyLimit = 100;

  /// A non-null [value] gives ownership of the content to the caller.
  const SdkTokenInputOptions.declarative({
    required this.id,
    this.label = 'Message',
    this.placeholder,
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.onSubmit,
    this.submitShortcut = 'mod+enter',
    this.codec = const TokenCodec(),
    this.deletion = TokenDeletion.whole,
    this.copyAsLabel = false,
    this.historyLimit = 100,
    this.disabled = false,
    this.readOnly = false,
    this.required = false,
    this.name,
    this.form,
  }) : controller = null;

  /// Prefixes the editor and form input ids.
  final String id;
  final TokenInputController? controller;
  final String label, submitShortcut;
  final String? placeholder, name, form;
  final List<TokenInputSegment>? value;
  final List<TokenInputSegment> defaultValue;
  final void Function(
    ValueChange<List<TokenInputSegment>, TokenChangeReason> change,
  )?
  onValueChange;
  final void Function()? onSubmit;
  final TokenCodec codec;
  final TokenDeletion deletion;
  final bool copyAsLabel;
  final int historyLimit;
  final bool disabled, readOnly, required;
}

typedef TokenInputParts = ({
  PrimitiveSlot<
    void,
    ({String id, String label, bool disabled, bool readOnly, bool empty})
  >
  root,
  PrimitiveSlot<
    void,
    ({
      String id,
      String text,
      String? placeholder,
      int start,
      int end,
      bool disabled,
      bool readOnly,
      bool canUndo,
      bool canRedo,
      bool Function(String text) paste,
      bool Function({bool redo}) history,
      void Function(int start, int end) select,
    })
  >
  editor,
  PrimitiveSlot<
    String,
    ({String id, InputToken? token, String label, bool selected, bool disabled})
  >
  token,
  PrimitiveSlot<String, ({String label, bool disabled, bool Function() press})>
  tokenRemove,
  PrimitiveSlot<
    void,
    ({
      String id,
      String? name,
      String? form,
      String value,
      bool required,
      bool disabled,
    })
  >
  formInput,
});

class TokenInputApi {
  TokenInputApi._(this._context) {
    SdkTokenInputOptions? previous;
    void bind(SdkTokenInputOptions options) {
      final old = previous;
      previous = options;
      if (options.controller case final supplied?) {
        _use(supplied);
      } else if (old == null ||
          old.controller != null ||
          (old.value == null) != (options.value == null) ||
          old.codec != options.codec ||
          old.deletion != options.deletion ||
          old.copyAsLabel != options.copyAsLabel ||
          old.historyLimit != options.historyLimit) {
        _use(_build(keep: old != null));
      } else if (options.value case final value?) {
        _controller.syncValue(value);
      }
      _context.notifyListeners();
    }

    bind(_context.options);
    _context.onOptions(bind);
    _context.onDispose(() {
      _detach?.call();
      _unlock?.call();
    });
  }

  final PrimitiveContext<SdkTokenInputOptions, List<Object?>> _context;
  late TokenInputController _controller;
  void Function()? _detach, _unlock;

  TokenInputController get controller => _controller;
  SdkTokenInputOptions get options => _context.options;
  String get id => options.id;
  bool get disabled => options.disabled || _context.formDisabled;
  bool get _locked => !_context.mounted || disabled || options.readOnly;

  /// Restores the default content when the owning form resets.
  void reset() {
    if (_context.mounted) _controller.reset();
  }

  TokenInputController _build({required bool keep}) {
    final o = options;
    return TokenInputController(
      initial: keep ? _controller.value : o.defaultValue,
      controlledValue: o.value,
      codec: o.codec,
      deletion: o.deletion,
      copyAsLabel: o.copyAsLabel,
      historyLimit: o.historyLimit,
      onChange: (change) => _context.options.onValueChange?.call(change),
    );
  }

  void _use(TokenInputController next) {
    if (_detach != null && identical(next, _controller)) return;
    _detach?.call();
    _unlock?.call();
    _controller = next;
    _unlock = next.bindLocked(() => _locked);
    _detach = _context.listenTo(next, () {
      if (!_context.setState(next.agentValue)) _context.notifyListeners();
    });
    _context.setState(next.agentValue);
  }

  InputToken? _token(String tokenId) => _controller.value
      .whereType<InputToken>()
      .where((t) => t.id == tokenId)
      .firstOrNull;
}

final tokenInputPrimitive =
    PrimitiveDefinition<
      SdkTokenInputOptions,
      List<Object?>,
      TokenInputApi,
      TokenInputParts
    >(
      name: 'tokenInput',
      schema: primitiveSchemas['tokenInput']!,
      initial: (_) => const [],
      api: TokenInputApi._,
      observedKey: 'value',
      restore: (api, value) =>
          api._context.mounted &&
          !api.options.disabled &&
          !api.options.readOnly &&
          api.controller.writeAgentValue(value),
      agentActions: (_, api) => api._locked
          ? const <String, AgentMethod>{}
          : api.controller.agentActions(),
      parts: (_, api) => (
        root: PrimitiveSlot(
          (_) => (
            id: api.id,
            label: api.options.label,
            disabled: api.disabled,
            readOnly: api.options.readOnly,
            empty: api.controller.length == 0,
          ),
        ),
        editor: PrimitiveSlot(
          (_) => (
            id: '${api.id}-editor',
            text: api.controller.text,
            placeholder: api.options.placeholder,
            start: api.controller.start,
            end: api.controller.end,
            disabled: api.disabled,
            readOnly: api.options.readOnly,
            canUndo: api.controller.canUndo,
            canRedo: api.controller.canRedo,
            paste: (text) => !api._locked && api.controller.paste(text),
            history: ({redo = false}) =>
                !api._locked && api.controller.history(redo: redo),
            select: (start, end) {
              if (api._context.mounted) api.controller.select(start, end);
            },
          ),
        ),
        token: PrimitiveSlot((tokenId) {
          final token = api._token(tokenId);
          return (
            id: '${api.id}-token-$tokenId',
            token: token,
            label: token?.label ?? '',
            selected: api.controller.selectedTokenIds.contains(tokenId),
            disabled: api.disabled,
          );
        }),
        tokenRemove: PrimitiveSlot(
          (tokenId) => (
            label: 'Remove ${api._token(tokenId)?.label ?? ''}',
            disabled: api.disabled || api.options.readOnly,
            press: () =>
                !api._locked &&
                api._token(tokenId) != null &&
                api.controller.removeToken(tokenId, pointer: true),
          ),
        ),
        formInput: PrimitiveSlot(
          (_) => (
            id: '${api.id}-value',
            name: api.options.name,
            form: api.options.form,
            value: api.controller.text,
            required: api.options.required,
            disabled: api.disabled,
          ),
        ),
      ),
    );
