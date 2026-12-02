# DECKIT-45: Spaces

Status: draft
Area: shell

## Summary

The desktop is as large as the host app's window, as [windows](../DECKIT-31/SPEC.md) fixes it, and the world holds several: the **spaces**. This DECKIT fixes what a space is, which of it is shared and which is each seat's, that a seat sees and reaches the space it is in alone, the space a window opens in and the one a seat goes to as a window becomes its key window, a window a seat drags carried with it to another space, and the member `spaces` of the handle `shell` with its permission `deckit.spaces`, by which a mod lists the spaces with what is in each, makes, removes, names and orders them, and moves a seat and a window between them. The shell's keys that go between spaces are [the shell's keys](../DECKIT-34/SPEC.md)'s, and what the host app's window shows while it follows a seat is [seats at the desktop](../DECKIT-39/SPEC.md)'s.

## Motivation

A desktop as large as the host app's window holds as many windows as fit in it. Two tasks, or two users at two tasks, put their windows on one another, and the live set has nowhere else to put them. Each of these is something two implementations could answer differently without a rule:

- A user works in a second space while another stays in the first. One implementation gives each seat spaces of its own, another one set every seat shares, and a window one seat moves away is gone from the other seat's screen on one and not on the other.
- A mod opens a window while the person is in a second space. One implementation opens it in the first space, another in the space the person is in, and the person sees it or does not.
- A mod draws a map of the spaces. Only the shell knows which window is in which space and which seat is where, so with the live set alone a mod could draw none.

## Rules

### A space

A **space** is a desktop, as [windows](../DECKIT-31/SPEC.md) fixes the desktop: as large as the host app's window, with its bar, its zoom area and its tile area. A space is a table:

| key | value |
|---|---|
| `id` | a string the shell gives the space as it makes it: the count of the spaces it has made, from 1, written in decimal digits. No id is given twice, and an id says nothing of what it names. |
| `name` | a string that is not empty: what a person reads the space as |
| `background` | a string, a colour as CSS writes one: what the space shows where no window lies; or null, where it shows the shell's own |

The spaces stand in an **order**, and there is always one at least. As the host app first starts there is one, `{ id = "1", name = "Desktop", background = null }`. The spaces, their order, their names, their backgrounds and the count of the ids are kept as the host app quits and starts. A space is made and removed by hand alone, under *The member spaces*.

### What is in a space

Each normal window is in one space, and each seat is in one space. Which space a window is in is the shared state's, as [users and seats](../DECKIT-38/SPEC.md) parts every state, and so are the spaces themselves; which space a seat is in is that seat's own, beside its order and its key window, as [seats at the desktop](../DECKIT-39/SPEC.md) keeps them. A window keeps its frame as it goes from one space to another.

As the host app starts, the local seat is in the first space. A seat that opens is in the space the local seat is in then.

A seat sees and reaches the normal windows of the space it is in, and the pointers of the seats in it, and nothing of another space: every rule that speaks of the windows on a seat's screen, of what its input reaches, or of what it reads and is shown of the desktop, as [seats at the desktop](../DECKIT-39/SPEC.md) and [what a seat reads](../DECKIT-40/SPEC.md) fix them, speaks of the space it is in. The bar, the panel windows in it and the views are each seat's, as those DECKITs fix them, and stand in whatever space it is in. An overlay window is in no space.

A seat's order holds every window, and its key window is in the space it is in: as the seat goes to another space, and as its key window goes out of its space, the front window of its space in its order, on screen, becomes its key window, as where the key window closes, and none where there is none.

A normal window opens in the space of the seat its mod acts for, under *The seat a mod acts for* of [seats at the desktop](../DECKIT-39/SPEC.md), and in the local seat's where it acts for none. A window that becomes a seat's key window while it is in another space takes that seat to its space.

### A window carried to another space

A seat that drags a window by its title bar, as *The person's hand* of [windows](../DECKIT-31/SPEC.md) fixes the drag, goes to the space beside its own in the order:

1. by a key of spaces, as [the shell's keys](../DECKIT-34/SPEC.md) fix them;
2. where the drag has the pointer at the place where, let go, a window that is resizable takes the half at the tile area's left or right side, as *Tiles* of [windows](../DECKIT-31/SPEC.md) says, and the pointer is there still 500 ms after it came there: the space before its own at the left side, the one after it at the right; once each time the pointer comes there.

It goes there where there is one, and takes the window with it: the window is in that space, its frame kept, under the pointer still, the seat's key window, and the drag goes on. A drag let go sooner ends as [windows](../DECKIT-31/SPEC.md) says.

### The member spaces

`shell.spaces` reads the spaces and acts on them. Each member is a request, as [the shell](../DECKIT-29/SPEC.md) fixes one, guarded by `deckit.spaces`, but `onChange`, which answers at once.

| member | takes | does |
|---|---|---|
| `spaces.list()` | nothing | nothing |
| `spaces.size()` | nothing | nothing |
| `spaces.add(name)` | a name | makes a space of that name, its background null, last in the order |
| `spaces.remove(space)` | a space's `id` | removes the space; its windows and seats go to the space before it in the order, or after it where it is the first |
| `spaces.rename(space, name)` | a space's `id`, and a name | names the space |
| `spaces.setBackground(space, background)` | a space's `id`, and a background | sets the space's background |
| `spaces.reorder(spaces)` | an array of the spaces' ids, each once | puts the spaces in that order |
| `spaces.go(space)` | a space's `id` | takes the seat the mod acts for to the space, the local seat where it acts for none |
| `spaces.moveWindow(window, space)` | a window's id, and a space's `id` | puts the window in the space |
| `spaces.onChange(listener)` | a function | answers a function that ends the registration; `listener` is called with nothing as what `list()` or `size()` answers changes |

`spaces.size()` answers `{ width, height }`, the size of the desktop, which every space is. Each other but `onChange` answers what `list()` answers once what it does is done: an array, the spaces in their order, each `{ id, name, background, seats, windows }`. `seats` is the seats in the space, in the order they opened, each by the id `seats.list()` gives it under [seats at the desktop](../DECKIT-39/SPEC.md). `windows` is the normal windows in the space, in the order they opened, each `{ id, mod, frame }`: `id` the window's id, a number, as a seat's pointer event answers one under `over`; `mod` its mod's id; and `frame` its frame. That is enough to draw a map of the spaces, and no picture of a window is in it.

`spaces.go` does the same whichever seat's press made the mod call it: no member is handed the seat that acts.

A request is refused at `call` with the first of these that is so:

1. kind `NOT_PERMITTED`, for a mod not granted `deckit.spaces`;
2. kind `INVALID_ARGUMENT`, where a space's `id` is no string, a name is no string or is empty, a background is neither null nor a string CSS reads as a colour, `spaces` is no array of strings or holds an id twice, or a window's id is no integer;
3. kind `NOT_FOUND`, where a space's `id` is no space's, `spaces` does not hold every space's id, or a window's id is that of no normal window open;
4. kind `REFUSED`, where `spaces.remove` would remove the one space there is.

`onChange` throws at `call` with kind `NOT_PERMITTED` for such a mod, then with kind `INVALID_ARGUMENT` handed what is no function. Through a cut handle each is refused with kind `ENDED`, as [the shell](../DECKIT-29/SPEC.md) refuses a member of one.

### The permission

| id | name | description | privileged |
|---|---|---|---|
| `deckit.spaces` | Spaces | It can see the spaces, every window in each and who is where, and make, remove, name and order them, and move you and a window between them. | yes |

It guards every member of `shell.spaces`.

## Interactions

- The desktop, its size, its bar, zoom area and tile area, a frame, a window's level, the overlay windows, a drag of a title bar and the tile it takes let go: [windows](../DECKIT-31/SPEC.md).
- A seat's order, key window, minimized windows and screen, the seat a mod acts for, the ids of `seats.list()`, a pointer event's `over`, and the host app's window following a seat, which shows the space that seat is in: [seats at the desktop](../DECKIT-39/SPEC.md).
- Whose a state is: [users and seats](../DECKIT-38/SPEC.md).
- What a seat reads and the picture it is shown: [what a seat reads](../DECKIT-40/SPEC.md).
- The keys that go to the next and the previous space: [the shell's keys](../DECKIT-34/SPEC.md).
- The handle `shell`, a request, a registration, `ENDED` and how the shell defines a permission: [the shell](../DECKIT-29/SPEC.md). A privileged permission and `NOT_PERMITTED`: [the permissions](../DECKIT-3/SPEC.md).
- `INVALID_ARGUMENT`, `NOT_FOUND` and `REFUSED` of `shell.spaces`: here.

## Alternatives considered

- Spaces of its own for each seat. A window is one for every seat and its frame one too, so where it is is one; two users at one task would each have to move to where the other put a window, and a window would be in a space for one seat and in another for the next.
- A desktop larger than the host app's window, seen through a camera each seat moves. Moving the camera and a drag in a window are told apart by what lies under the pointer alone, and a window outside the camera is out of reach until the camera goes to it; a space is a whole desktop, which a seat goes to by a key or a request.
- A space the shell makes as a desktop fills, and removes as it empties. A window would land in a space the person did not ask for; a space is made and removed by hand, and there is one at first.
- A window in several spaces at once. It would stand in several places with one frame, and moving it in one would move it in every other.
- A key window kept for each space, given back as a seat comes to it. Each seat's order already holds the window it was in last in each space, so the front window of the space is that one.
- A space's own size, or a seat's. The desktop is the host app's window's, as [windows](../DECKIT-31/SPEC.md) fixes it, and a seat whose screen is of another size is shown it scaled.
- Keys that carry the key window to the space beside, apart from those that take the seat there. A window goes where the hand takes it, as on a desktop a person knows: the seat that drags it takes it along by the keys of spaces or by a drag held at a side, and a second pair of keys would do what those do.
- A map of the spaces drawn with a picture of each window. A mod granted `deckit.spaces` would see what every other mod shows; the frames and the mods are enough to draw where each window stands.

## Notes

**Note.** What this costs an implementation: it keeps the spaces with their order, names and backgrounds as the host app quits and starts, the space each window and each seat is in, and lays out for each seat only the windows and the pointers of its space; it gives a seat a key window again as it changes space or its key window leaves it.

**Note.** No case holds these, each for its reason. A background shown, and a seat's pointer drawn in its space alone: no look reads what is drawn. What the host app's window shows while it follows a seat that changes space: no look reads what that window shows while it follows. A window that opens in the space of a seat other than the local one: a mod acts for a seat by that seat's input, a press on one of its windows, which is in that seat's space already. A removal of the first space, whose windows and seats go to the space after it: the cases remove one after the first, the same sentence. `ENDED` of a cut handle: no `call` of a case reaches one, as [the shell](../DECKIT-29/SPEC.md) notes. A registration of `spaces.onChange` ended: a `call` of a case calls a member of what a call answered, never the answer itself. A background null set by `setBackground`: a case writes no null. Each refusal of `INVALID_ARGUMENT` past one: the cases read an id twice in `reorder`, the same sentence. A window carried to another space: [the case format](../DECKIT-1/SPEC.md) moves a window by a whole drag, let go, with no key pressed and no time passing in it.
