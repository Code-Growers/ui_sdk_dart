import 'package:flutter/widgets.dart';

/// Shows placeholder text over an empty text editor.
class EditorPlaceholder extends StatelessWidget {
  const EditorPlaceholder({
    super.key,
    required this.placeholder,
    required this.child,
  });

  final String? placeholder;
  final EditableText child;

  @override
  Widget build(BuildContext context) {
    final text = placeholder;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: child.controller,
      child: child,
      builder: (context, value, editor) {
        final visible = value.text.isEmpty && text != null && text.isNotEmpty;
        return Semantics(
          hint: visible ? text : null,
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              if (visible)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              editor!,
            ],
          ),
        );
      },
    );
  }
}
