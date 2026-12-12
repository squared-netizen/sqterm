# Left drawer

The drawer is already built from Squared SDK GUI widgets; this is not a
replacement of custom-drawn controls. `TerminalView` owns a `sq::gui::Drawer`
and `fill_drawers()` supplies a `Table` containing SDK `Label`, `Button` and
`Space` widgets. Session menus use SDK popups, buttons and a `TextField`.
Squared owns the drawer's animation, tag, panel, skin drawing and input
routing. The terminal itself remains a custom widget because it paints the
terminal grid.

The app-specific work is composing the drawer and connecting its controls to
sqterm. `DrawerButton` carries app-provided actions (Settings, for example),
and session actions are sent through the Stage's telegraph. Session rows are
rebuilt when the session snapshot changes; that rebuild is deferred to
`TerminalView::act()`, rather than replacing widgets from inside a button
callback.

## Proposed improvement

Keep the SDK `Drawer` and standard controls, but organize its content so a
growing session list does not compete with the footer:

- Keep the title and app-provided buttons at the top.
- Put the dynamic session rows in an SDK `ScrollPane`; keep each row's
  selection button and overflow menu as SDK buttons.
- Keep New session, Keyboard and Exit in a fixed footer outside the scroll
  region, within easy reach.

Use the existing session model and deferred rebuild. Preserve the selected
session marker, ended-session label, per-session menu, and the Keyboard button's
dynamic label. Taps should continue to close the drawer before performing
their action. Renaming must retain its popup, focus, commit and keyboard
behavior.

An SDK `List` could be considered if session counts later justify row
virtualization. For the current drawer, a `ScrollPane` around the session
region is simpler and supports rows of the existing shape. A generated layout
is also possible, but sqterm has no `names.json` and these actions are tied to
app callbacks and session state; composing the SDK widgets in C++ remains the
direct fit.

As an optional adaptive enhancement, evaluate pinning the drawer at expanded
window widths with `Drawer::set_pin_from()`. Keep that separate from the
scrolling/layout change so the phone interaction remains easy to verify.

## Verification

After implementation, build with `sqmake` and exercise the drawer with enough
sessions to scroll. Verify session selection and menus, session-list updates
while open, the fixed footer, keyboard visibility and focus, rename commit and
cancel, and drawer close behavior on a phone. Check the expanded-width pinned
behavior separately if it is included.
