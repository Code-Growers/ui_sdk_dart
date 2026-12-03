import 'controller.dart';

/// A list editor reports provisional text and its final IME commit separately.
class QueryChange<R> extends ValueChange<String, R> {
  QueryChange(super.value, super.reason, {this.composing = false});
  final bool composing;
}

final _hangul = RegExp(r'[\u1100-\u11ff\u3130-\u318f\uac00-\ud7af]');

/// Android keyboards compose whole words, and Hangul composes each syllable.
/// Both filter suggestions as the displayed text changes.
bool deferListComposition(String text, {required bool android}) =>
    !android && !_hangul.hasMatch(text);
