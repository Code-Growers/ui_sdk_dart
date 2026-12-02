# Renderer differences

Jaspr is the primary renderer. Both renderers use the same Dart controllers and agent registry. An agent can discover controls, read state, reveal destinations, confirm actions, and invoke named operations in either renderer. Give important destinations and controls stable labels in your app.

| Area | Jaspr | Flutter |
| --- | --- | --- |
| Rendered accessibility | Semantic HTML, ARIA, and browser-managed keyboard and focus behavior | Flutter widgets, focus nodes, and platform semantics |
| Existing app controls | `SdkDomObservation` can expose opted-in native HTML controls, including controls outside the SDK components | Use SDK widgets or register app-owned controls with `ObservationRegistry` |
| Forms and styling | Browser forms, DOM attributes, and application CSS | Flutter form fields, widget composition, and application themes |
| Overlay placement | Browser geometry and optional CSS-selector containers | Flutter overlay entries and widget layout |
| Platform checks | Validate hydration, DOM focus, browser announcements, and touch input on supported browsers | Validate semantics, focus, and gestures on the target device, including Flutter Web when applicable |

Call `matchesSheet()` as a popup opens to follow `PopupPresentation.auto` on the web. It returns true when the viewport is at most 640 CSS pixels wide and the primary pointer is coarse. It returns false on the server. Native Flutter popups use the local layout width and target platform.

See the [agent integration guide](connect-an-agent.md) for registry wiring. The [coverage table](https://github.com/Code-Growers/ui_sdk_dart/blob/main/COVERAGE.md) lists the component families and open parity work.
