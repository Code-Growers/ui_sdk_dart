import 'package:jaspr/jaspr.dart';

/// Whether [context] belongs to a client render.
///
/// A server request renders its tree once and never disposes it. Components
/// subscribe to controllers only on the client, so a controller shared
/// between requests does not keep every request's tree alive.
bool rendersOnClient(BuildContext context) => context.binding.isClient;
