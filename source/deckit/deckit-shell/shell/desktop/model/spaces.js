// MARK: - Property
// The space there is as the host app first starts.
const FIRST = Object.freeze({ id: '1', name: 'Desktop', background: null });

// MARK: - Initializer
// MARK: - Public
// The spaces of the world, each a desktop, in their order, as they are kept: `kept` is what `kept()` answered last,
// `{ made, spaces }`, or null for the one space there is at first. A space is `{ id, name, background }`: `id` the count
// of the ids made as it was made, written in digits, never made twice; `name` what a person reads it as; `background`
// a colour as CSS writes one, or null for the shell's own. There is always one space at least. Which space a window
// or a seat is in is the window manager's.
function createSpaces(kept = null) {
    // MARK: - Property
    let made = kept?.made ?? Number(FIRST.id); // how many ids were made
    let spaces = kept?.spaces?.length
        ? kept.spaces.map(({ id, name, background }) => ({ id, name, background }))
        : [FIRST];

    // MARK: - Public
    // The spaces in their order, each `{ id, name, background }`.
    function list() {
        return spaces.map((space) => ({ ...space }));
    }

    function has(id) {
        return spaces.some((space) => space.id === id);
    }

    function first() {
        return spaces[0].id;
    }

    // The id of the space `step` after `id` in the order, before it for a step below 0, or null past either end.
    function beside(id, step) {
        return spaces[spaces.findIndex((space) => space.id === id) + step]?.id ?? null;
    }

    // A space named `name`, its background the shell's own, last in the order: answers its id.
    function add(name) {
        const id = String(++made);
        spaces = [...spaces, { id, name, background: null }];
        return id;
    }

    // The space `id` is no more: answers the space its windows and seats go to, the one before it, or after it where
    // it is first. The one space there is stays.
    function remove(id) {
        const to = beside(id, -1) ?? beside(id, 1);
        if (to !== null) spaces = spaces.filter((space) => space.id !== id);
        return to;
    }

    function rename(id, name) {
        spaces = spaces.map((space) => (space.id === id ? { ...space, name } : space));
    }

    function setBackground(id, background) {
        spaces = spaces.map((space) => (space.id === id ? { ...space, background } : space));
    }

    // The spaces in the order of `ids`, each space's id once.
    function reorder(ids) {
        spaces = ids.map((id) => spaces.find((space) => space.id === id));
    }

    // What is kept as the host app quits, for `createSpaces` as it starts again.
    function keptNow() {
        return { made, spaces: list() };
    }

    return Object.freeze({ list, has, first, beside, add, remove, rename, setBackground, reorder, kept: keptNow });
}

// MARK: - Private

export { createSpaces };
