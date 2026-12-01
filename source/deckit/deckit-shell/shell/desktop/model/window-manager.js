import { tileOf } from './layout.js';

// MARK: - Initializer
// MARK: - Public
// The desktop's windows as every seat shares them, each with its frame, its minimum size and the space it is in, and
// each seat's own: the space it is in, its order, back to front, every window in it, its key window and the windows it
// minimized. A seat is one user's pointer and keyboard, named by a token the caller keeps; every operation is one
// seat's. A seat's key window is its own: a window is the key window of any number of seats at once, and nothing of
// one seat changes another's. A seat sees the windows of its space alone, and its key window is in its space: one
// made key in another space takes the seat there, and as the seat changes space or its key window leaves it, the
// front window of its space it has not minimized becomes key. Spaces are named by the ids the caller keeps.
// Frames are `{ x, y, width, height }`, never below the window's `minimum` `{ width, height }`.
function createWindowManager() {
    // MARK: - Property
    // id -> { frame, minimum, zoomed, tiled, space }: `zoomed` the frame zoom left, or null; `tiled` `{ name, before
    // }`, the tile it is in and the frame it had before, or null
    const windows = new Map();
    const seats = new Map(); // seat -> { space, order, key, minimized }

    // MARK: - Public
    // A seat sits down in `space`: its order holds every window open, in the order they opened.
    function addSeat(seat, space) {
        if (!seats.has(seat)) seats.set(seat, { space, order: [...windows.keys()], key: null, minimized: new Set() });
    }

    // A seat leaves: its key window is its no more.
    function removeSeat(seat) {
        seats.delete(seat);
    }

    // A window opens in `space`, `by` a seat: right behind each seat's key window, or in front for a seat with none. A
    // seat it is brought forward for orders it front.
    function open(_by, id, { frame, minimum, space }) {
        windows.set(id, { frame: fitted(frame, minimum), minimum, zoomed: null, tiled: null, space });
        for (const seat of seats.values()) seat.order = behindKey(seat, id);
    }

    // A window closes for every seat; a seat whose key window it was makes key the next in its order.
    function close(_by, id) {
        if (!windows.delete(id)) return;
        for (const [name, seat] of seats) {
            seat.order = seat.order.filter((one) => one !== id);
            seat.minimized.delete(id);
            if (seat.key !== id) continue;
            seat.key = null;
            next(name);
        }
    }

    // In front in `by`'s order, out of what it minimized, and its key window unless `activates` is false: answers
    // whether it is its key window after.
    function orderFront(by, id, { activates = true } = {}) {
        const seat = seats.get(by);
        if (!seat || !windows.has(id)) return false;
        seat.minimized.delete(id);
        seat.order = [...seat.order.filter((one) => one !== id), id];
        return activates ? makeKey(by, id) : seat.key === id;
    }

    // Right behind `by`'s key window in its order, or in front where it has none, out of what it minimized, and not
    // key: one in front of the key window already stays there.
    function orderBehindKey(by, id) {
        const seat = seats.get(by);
        if (!seat || !windows.has(id)) return;
        seat.minimized.delete(id);
        const key = seat.order.indexOf(seat.key);
        if (key >= 0 && seat.order.indexOf(id) > key) return;
        seat.order = behindKey(seat, id);
    }

    // `by`'s key window, whichever other seats' key window it is, `by` gone to its space: answers whether it is, which
    // it is not while `by` has it minimized.
    function makeKey(by, id) {
        const seat = seats.get(by);
        if (!seat || !windows.has(id) || seat.minimized.has(id)) return false;
        seat.space = windows.get(id).space;
        seat.key = id;
        return true;
    }

    // `by` goes to `space`: the front window there it has not minimized becomes its key window.
    function go(by, space) {
        const seat = seats.get(by);
        if (!seat || seat.space === space) return;
        seat.space = space;
        seat.key = null;
        next(by);
    }

    // The window `id` goes to `space`, its frame kept: a seat elsewhere whose key window it was has the next key.
    function moveWindow(id, space) {
        const window = windows.get(id);
        if (!window) return;
        window.space = space;
        for (const [name, seat] of seats) {
            if (seat.key !== id || seat.space === space) continue;
            seat.key = null;
            next(name);
        }
    }

    // Each window and each seat in the space `from` goes to the space `to`, as `from` is removed.
    function moveSpace(from, to) {
        for (const each of [...windows.values(), ...seats.values()]) if (each.space === from) each.space = to;
    }

    // Out of `by`'s view; its key window the next in its order if it was this one.
    function minimize(by, id) {
        const seat = seats.get(by);
        if (!seat || !windows.has(id)) return;
        seat.minimized.add(id);
        if (seat.key !== id) return;
        seat.key = null;
        next(by);
    }

    // The frame every seat sees, no smaller than the window's minimum: a frame set ends a zoom and a tile.
    function setFrame(_by, id, frame) {
        const window = windows.get(id);
        if (!window) return;
        window.frame = fitted(frame, window.minimum);
        window.zoomed = null;
        window.tiled = null;
    }

    // Zoomed to `area`, or back to the frame it had before: a tiled window fills it and goes back to its tile.
    function zoom(_by, id, area) {
        const window = windows.get(id);
        if (!window) return;
        const back = window.zoomed;
        window.zoomed = back ? null : window.frame;
        window.frame = back ?? fitted(area, window.minimum);
    }

    // In the tile `name` at `frame`, not zoomed: the frame it had before it took a tile is kept for its return.
    function tile(_by, id, name, frame) {
        const window = windows.get(id);
        if (!window) return;
        const before = window.tiled?.before ?? window.zoomed ?? window.frame;
        window.tiled = { name, before };
        window.zoomed = null;
        window.frame = fitted(frame, window.minimum);
    }

    // Out of its tile, at the frame it had before it took one, or at `frame` where it is given.
    function untile(_by, id, frame = null) {
        const window = windows.get(id);
        if (!window?.tiled) return;
        window.frame = fitted(frame ?? window.tiled.before, window.minimum);
        window.tiled = null;
        window.zoomed = null;
    }

    // The desktop changed size: each window tiled or zoomed takes its tile of `area`, the tile area as it now stands,
    // or `area` itself, again, a zoomed one that is tiled going back, zoomed again, to its tile there, the frame it had
    // before kept; any other is at `reach(id, frame)`, its frame brought into reach.
    function retake(area, reach) {
        for (const [id, window] of windows) {
            if (!window.tiled && !window.zoomed) {
                window.frame = fitted(reach(id, window.frame), window.minimum);
                continue;
            }
            const tile = window.tiled && fitted(tileOf(window.tiled.name, area), window.minimum);
            if (window.zoomed && tile) window.zoomed = tile;
            window.frame = window.zoomed ? fitted(area, window.minimum) : tile;
        }
    }

    // The windows on `seat`'s screen, back to front, those of its space it did not minimize: `[{ id, frame }]`.
    function viewOf(seat) {
        const own = seats.get(seat);
        if (!own) return [];
        return orderOf(seat)
            .filter((id) => !own.minimized.has(id))
            .map((id) => ({ id, frame: windows.get(id).frame }));
    }

    function keyOf(seat) {
        return seats.get(seat)?.key ?? null;
    }

    // `seat`'s order of the windows in its space, back to front, minimized ones too; with `every`, of every window.
    function orderOf(seat, { every = false } = {}) {
        const own = seats.get(seat);
        if (!own) return [];
        return own.order.filter((id) => every || windows.get(id).space === own.space);
    }

    // The space `seat` is in, or null for no seat.
    function spaceOfSeat(seat) {
        return seats.get(seat)?.space ?? null;
    }

    // The space the window `id` is in, or null for no window.
    function spaceOf(id) {
        return windows.get(id)?.space ?? null;
    }

    // The windows in `space`, in the order they opened.
    function windowsIn(space) {
        return [...windows].filter(([, window]) => window.space === space).map(([id]) => id);
    }

    // The seats in `space`, in the order they sat.
    function seatsIn(space) {
        return [...seats].filter(([, seat]) => seat.space === space).map(([name]) => name);
    }

    function isMinimized(seat, id) {
        return !!seats.get(seat)?.minimized.has(id);
    }

    // On some seat's screen: in the space of a seat that did not minimize it.
    function isShown(id) {
        const window = windows.get(id);
        return !!window && [...seats.values()].some((seat) => seat.space === window.space && !seat.minimized.has(id));
    }

    // The seats whose key window it is, in the order they sat.
    function seatsOf(id) {
        return [...seats].filter(([, seat]) => seat.key === id).map(([name]) => name);
    }

    function frameOf(id) {
        return windows.get(id)?.frame ?? null;
    }

    function isZoomed(id) {
        return !!windows.get(id)?.zoomed;
    }

    // The tile it is in, zoomed or not, or null.
    function tileNameOf(id) {
        return windows.get(id)?.tiled?.name ?? null;
    }

    // The frame a seat set it to: the one it had before it took a tile, while tiled, the one zoom left, while zoomed,
    // or the frame.
    function standardFrameOf(id) {
        const window = windows.get(id);
        return window ? (window.tiled?.before ?? window.zoomed ?? window.frame) : null;
    }

    // MARK: - Private
    // The front-most window of `name`'s order in its space it has not minimized becomes its key window.
    function next(name) {
        const seat = seats.get(name);
        const id = orderOf(name).findLast((one) => !seat.minimized.has(one));
        if (id !== undefined) makeKey(name, id);
    }

    // The seat's order with `id` right behind its key window, or in front where it has none.
    function behindKey(seat, id) {
        const order = seat.order.filter((one) => one !== id);
        const key = order.indexOf(seat.key);
        return key < 0 ? [...order, id] : [...order.slice(0, key), id, ...order.slice(key)];
    }

    function fitted({ x, y, width, height }, minimum) {
        return { x, y, width: Math.max(width, minimum.width), height: Math.max(height, minimum.height) };
    }

    return {
        addSeat,
        removeSeat,
        open,
        close,
        orderFront,
        orderBehindKey,
        makeKey,
        go,
        moveWindow,
        moveSpace,
        minimize,
        setFrame,
        zoom,
        tile,
        untile,
        retake,
        viewOf,
        keyOf,
        orderOf,
        spaceOfSeat,
        spaceOf,
        windowsIn,
        seatsIn,
        isMinimized,
        isShown,
        seatsOf,
        isZoomed,
        frameOf,
        tileNameOf,
        standardFrameOf,
    };
}

export { createWindowManager };
