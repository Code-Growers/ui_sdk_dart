import 'devtools.dart';

/// Writes one `debug: true` line about a state change, as upstream's debug
/// option does: `[ui-sdk] button#save pending: true (action)`.
void debugLog(
  String component,
  String? id,
  String key,
  Object? value,
  String reason,
) {
  final shown = value is Iterable ? value.join(',') : value;
  // Nothing in a release build, like upstream's production builds.
  SdkDevtools.debug(
    '[ui-sdk] $component${id == null ? '' : '#$id'} $key: $shown ($reason)',
  );
}
