import 'primitive.dart';

enum SeparatorOrientation { horizontal, vertical }

typedef SeparatorRoot = ({SeparatorOrientation orientation, bool decorative});
typedef SeparatorParts = ({PrimitiveSlot<void, SeparatorRoot> root});
final separatorPrimitive =
    PrimitiveDefinition<SeparatorRoot, SeparatorRoot, void, SeparatorParts>(
      name: 'separator',
      initial: (options) => options,
      sync: (options, _) => options,
      api: (_) {},
      parts: (context, _) =>
          (root: PrimitiveSlot<void, SeparatorRoot>((_) => context.state)),
    );
