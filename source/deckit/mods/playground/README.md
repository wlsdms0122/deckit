# UI Playground

A showcase of the basic UI parts, every one of them, found by a search. The mod has two sides, as the Switcher has: the web side (`src/`) shows the parts of the kit's web side, `deckit-sdk/shell/ui`, and the native side shows the native kit's.

## The web side

One window: on the left a search field over the parts, grouped by role (basics, input, lists, overlays, drag and drop, layout, motion, tokens); on the right the part picked, its name, what it is in a line, where it comes from (its folder in `deckit-sdk/shell/ui` and the calls on `shell.ui` that reach it), and the part live in each of its kinds, sizes and states, each one usable. A part that shows nothing alone, such as the gesture or the pointer, is shown at work in a small demo. What opens over the page (a modal, a dialog, the colour picker, a quick pick) opens only on a press.

The search finds a part by its name, its group and its kinds, a part whose name holds the words first (`src/catalogue`).

## The native side

The same window over the native kit, `DeckitKit` (`Sources/PlaygroundMod`): the parts of `Part/` and `Present/`, the
icons, the motion, the tone, glass and seat tokens, and the press, wheel, drag and drop modifiers, each shown at work
in a small demo. The catalogue and its search are `PlaygroundCatalogue` and `PlaygroundBoard`, tested in
`Tests/PlaygroundModTests`.

## Permissions

None: every part draws in the mod's own window. The native side asks only `system.main-process`, to run as a native
mod.
