// The Spaces mod's item and its map as plain data: the space the shown seat is in, what the item says, each space's
// cell drawn small, the room the map takes, and the order a space is moved to.
// The item as the manifest declares it.
const ITEM = Object.freeze({ name: 'Spaces', icon: 'columns', command: 'toggle' });
// The most characters a label of the status bar holds.
const LETTERS = 24;
// A cell of the map: the miniature, then the name under it. The map lays COLUMNS cells in a row at most, GAP apart and
// PADDING in from its edges: a row of COLUMNS is no wider than the widest a view under an item is, 480.
const MINI = Object.freeze({ width: 144, height: 90 });
const NAME = 24;
const COLUMNS = 3;
const GAP = 8;
const PADDING = 8;
// The least a desktop is taken to be: the windows are laid on a desktop as large as the app's window, which the mod
// does not read, so the miniature holds every window of every space and is no smaller than this.
const DESKTOP = Object.freeze({ width: 1280, height: 800 });
// The least an outline is, so a small window can still be held.
const LEAST = 12;
// What a space's background can be: the kit's seat colours, laid over its background, or the shell's own.
const COLOURS = Object.freeze(['blue', 'green', 'orange', 'purple', 'pink', 'teal']);
const ADD = 'add';

// The seat the app's window shows: the one it follows, or the first that sat.
function shownOf(seats) {
    return seats.find(({ following }) => following) ?? seats[0] ?? null;
}

// The id of the space the shown seat is in, the first space where no seat is known.
function hereOf(spaces, seats) {
    const seat = shownOf(seats);
    return (seat && spaces.find((space) => space.seats.includes(seat.id))?.id) ?? spaces[0]?.id ?? null;
}

// What the mod sets of its item: the name of the space the shown seat is in, cut to what a label holds.
function itemOf(spaces, seats) {
    const name = spaces.find(({ id }) => id === hereOf(spaces, seats))?.name ?? '';
    return { label: cut(name, LETTERS), count: null, tone: 'plain' };
}

function cut(text, most) {
    return text.length > most ? text.slice(0, most - 1) + '…' : text;
}

// The size every miniature stands for: the box from the desktop's origin that holds every window of every space.
function desktopOf(spaces) {
    let { width, height } = DESKTOP;
    for (const { frame } of spaces.flatMap((space) => space.windows)) {
        width = Math.max(width, frame.x + frame.width);
        height = Math.max(height, frame.y + frame.height);
    }
    return { width, height };
}

// Each window of `space` as an outline in its miniature, `{ id, mod, x, y, width, height }` in px, scaled by one
// factor so the desktop fits MINI and centred in it, at least LEAST on a side.
function outlinesOf(space, desktop) {
    const scale = Math.min(MINI.width / desktop.width, MINI.height / desktop.height);
    const left = (MINI.width - desktop.width * scale) / 2;
    const top = (MINI.height - desktop.height * scale) / 2;
    return space.windows.map(({ id, mod, frame }) => ({
        id,
        mod,
        x: Math.round(left + frame.x * scale),
        y: Math.round(top + frame.y * scale),
        width: Math.max(LEAST, Math.round(frame.width * scale)),
        height: Math.max(LEAST, Math.round(frame.height * scale)),
    }));
}

// The cells of the map in order: each space's, `{ key, id, name, background, here, seats, outlines }`, `seats` the
// colours of the seats in it in the order they sat, then the cell that adds one, `{ key: ADD }`.
function cellsOf(spaces, seats) {
    const here = hereOf(spaces, seats);
    const desktop = desktopOf(spaces);
    const colours = new Map(seats.map(({ id, colour }) => [id, colour]));
    const cells = spaces.map((space) => ({
        key: `space ${space.id}`,
        id: space.id,
        name: space.name,
        background: space.background,
        here: space.id === here,
        seats: space.seats.filter((id) => colours.has(id)).map((id) => colours.get(id)),
        outlines: outlinesOf(space, desktop),
    }));
    return [...cells, { key: ADD }];
}

// The map's view as large as `count` cells laid in rows of COLUMNS: `{ width, height }`.
function sizeOf(count) {
    const columns = Math.min(COLUMNS, count);
    const rows = Math.ceil(count / COLUMNS);
    return {
        width: 2 * PADDING + columns * MINI.width + (columns - 1) * GAP,
        height: 2 * PADDING + rows * (MINI.height + NAME) + (rows - 1) * GAP,
    };
}

// The name a new space takes: "Space n", n the first from one past the count that no space is named.
function nameOf(spaces) {
    const names = new Set(spaces.map(({ name }) => name));
    let n = spaces.length + 1;
    while (names.has(`Space ${n}`)) n += 1;
    return `Space ${n}`;
}

// The order of the spaces with `id` moved one step, -1 to the left and 1 to the right, or null where it is at that end.
function movedOf(spaces, id, step) {
    const ids = spaces.map((space) => space.id);
    const at = ids.indexOf(id);
    const to = at + step;
    if (at < 0 || to < 0 || to >= ids.length) return null;
    [ids[at], ids[to]] = [ids[to], ids[at]];
    return ids;
}

// A background the menu offers: the seat colour `name` laid at a third over the kit's background, as CSS writes it.
function backgroundOf(name) {
    return `color-mix(in srgb, var(--deckit-seat-${name}) 32%, var(--deckit-background))`;
}

// The index of the cell the keys go to from `at` among `count` by `key`: the arrows along a row and across rows, where
// there is a cell. Null for another key.
function steppedOf(at, count, key) {
    const step = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -COLUMNS, ArrowDown: COLUMNS }[key];
    if (step === undefined) return null;
    const to = at + step;
    return to >= 0 && to < count ? to : at;
}

module.exports = {
    ITEM,
    LETTERS,
    MINI,
    NAME,
    COLUMNS,
    GAP,
    PADDING,
    DESKTOP,
    LEAST,
    COLOURS,
    ADD,
    shownOf,
    hereOf,
    itemOf,
    desktopOf,
    outlinesOf,
    cellsOf,
    sizeOf,
    nameOf,
    movedOf,
    backgroundOf,
    steppedOf,
};
