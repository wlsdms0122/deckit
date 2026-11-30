# Spaces

The places of the world every seat shares, in the status bar: its item names the space you are in, and under it the map shows every space, small, with its windows and who is in it. It runs in the background from the start, and is the app's own chrome, not an app.

What it knows of the spaces, the seats and the apps is the shell's to tell (`shell.spaces`, `shell.seats` and `shell.mods`, MOD.md). It reads them again each time the spaces or the seats tell a change.

## The item in the status bar

Spaces declares an item to the status bar (the Status Bar mod's README), one of those it keeps fixed: the `columns` glyph and, while a screen stands, the name of the space the seat the app's window shows is in, cut to the 24 characters a label holds. That seat is the one the window follows, or the first that sat. A press on it runs `toggle`.

```toml
[[contributes."status-bar/items"]]
name = "Spaces"
icon = "columns"
command = "toggle"
```

## The map

A view under the item, shown for the one who asked, that holds that one's keyboard while it stands. It lays the spaces in their order, three to a row, each a cell:

- the miniature: the desktop drawn small in the space's background, or the shell's own where it has none. Each window in the space is an outline at its frame, scaled by one factor so the desktop fits, named by its app and holding its app's icon where the outline has room for it. The desktop is taken to be the box from its origin that holds every window of every space, 1280 by 800 at least;
- a dot in the colour of each seat in the space, in the order they sat, at its bottom right;
- its name under it.

The space the shown seat is in has its miniature ringed in `accent` and its name in 600. After the last space a cell adds one, named "Space n", n the first from one past the count that no space is named.

| Press | What it does |
|---|---|
| A miniature | goes there (`go`) and puts the map away |
| The last cell | adds a space |
| A window's outline, dragged onto another miniature | moves the window there (`moveWindow`), its frame kept. Dropped on its own space's, it stays |
| A context press on a space | opens its menu |

The menu of a space:

| Item | What it does |
|---|---|
| Rename… | edits the name in place, under the miniature: Return or leaving the field keeps it, Escape or an emptied field gives up |
| Background | None, the shell's own, or one of the kit's seat colours (Blue, Green, Orange, Purple, Pink, Teal) laid at 32% over its background, the one it has checked |
| Move Left, Move Right | swaps the space with the one before or after it in the order; off at that end |
| Remove | removes the space, its windows and seats going to the space before it, or after it where it is first. Not offered for the only space |

| Key | What it does |
|---|---|
| Left, Right | the cell before, the cell after |
| Up, Down | the cell a row above, a row below |
| Return | presses the cell the keys are on |
| Shift-F10, the menu key | opens the menu of the space the keys are on, under its cell |
| Escape | puts the map away, as for any view under an item |

## Commands

Declared in the manifest to `deckit/commands` (see the Commands mod), and run from `runCommand(id, args)` in the exports Spaces opens for its id in `start`. The map is made in `attach`, so a command run before `attach` has run, or on a host with no shell, fails, saying so.

| Command | Title | What it does |
|---|---|---|
| `toggle` | Show or Hide Spaces | shows the map for the one who asked, or puts it away where it is shown |

## Permissions

| Permission | Why |
|---|---|
| `deckit.spaces` | shows every space with its windows and who is in it, goes to one, adds, names, colours, orders and removes them, and moves a window between them |
| `deckit.seats` | shows each seat in the space it is in, in its colour |
| `deckit.mods` | shows each window by its app's icon and name |
| `deckit.panel-windows` | shows the map under its item in the status bar |
