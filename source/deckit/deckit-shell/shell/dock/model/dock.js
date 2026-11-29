import * as TOKEN from '../../../../deckit-sdk/shell/ui/token/index.js';

// MARK: - Property
// The Dock in the host's bar: at rest its button, a capsule as tall as the bar's other controls, a floating surface's
// margin past the host's controls at the bar's left end and centred on the bar's height; out, its card, grown from the
// button, its left edge the button's and that margin below the bar.
const EDGE = TOKEN.FLOAT.margin;
const BUTTON = Object.freeze({ width: 40, height: 28 });
// The card's corners, every one: an item's corner (12) plus the card's padding (8), so the two are concentric.
const RADIUS = 20;
// The card the items stand in, in a row: its padding, the size of an item, the room between items, and between the
// items kept and those running, a hairline with that room on each side of it.
const CARD = Object.freeze({ padding: 8, item: 48, gap: 4 });
// How far the pointer goes from its press on an item kept in the Dock before it drags the item.
const SLOP = 4;
// An item's menu, under the card: how far below the card it stands, how wide it is, the padding round its entries,
// how tall an entry and a rule between entries stand, the radius of its corners, and the room it keeps from the
// camera's sides.
const MENU = Object.freeze({ beside: 8, width: 160, padding: 4, entry: 28, rule: 9, radius: 10, margin: 8 });

// MARK: - Initializer
// MARK: - Public
// The Dock's items, `{ id, pinned, running }`, of `ids`, in the list's order: those the person keeps in the Dock
// (`pinned`), as the order has them, then those running now that are not kept, in the order `running` has them.
function items(ids, { pinned, running }) {
    const kept = ids.filter((id) => pinned.has(id));
    const others = [...running].filter((id) => !pinned.has(id) && ids.includes(id));
    return [...kept, ...others].map((id) => ({ id, pinned: pinned.has(id), running: running.has(id) }));
}

// The ids of the items kept in the Dock, `ids` in their order, once the person drags the item `id` onto the place of
// the item `to`: `id` takes that place, and the items between shift by one. Answers `ids` where either is not there.
function dragged(ids, id, to) {
    const at = ids.indexOf(to);
    if (!ids.includes(id) || at < 0) return ids;
    const rest = ids.filter((one) => one !== id);
    return [...rest.slice(0, at), id, ...rest.slice(at)];
}

// Where the Dock takes the pointer in `bar`, the host's bar across the top of a camera, `{ x, y, width, height,
// controls }` with `controls` the width the host's controls take at its left end, with `items`, as items() answers
// them: its button, which brings it out and keeps it out while the pointer stays there; while it is `out` the room
// between the button and the card, in the button's column, and the card; and the `menu` of an item, as menuOf()
// answers it, while one is open.
function inputOf(bar, out, items, menu = null) {
    const button = buttonOf(bar);
    const card = cardOf(bar, items);
    const top = button.y + button.height;
    const between = { x: button.x, y: top, width: button.width, height: Math.max(0, card.y - top) };
    return [button, ...(out ? [between, card] : []), ...(menu ? [menu.frame] : [])];
}

// The id of the item of `items` that stands at `point` with the Dock out in `bar`, or null.
function itemAt(bar, items, point) {
    return items.find(({ id }) => within(tileOf(bar, items, id), point))?.id ?? null;
}

// Whether a pointer pressed on an item at `from` and now at `point` went far enough to drag it.
function drags(from, point) {
    return Math.abs(point.x - from.x) >= SLOP || Math.abs(point.y - from.y) >= SLOP;
}

// The ids of the items kept in the Dock, in the order they show while the item `id` is dragged with the pointer at
// `point`, the Dock out in `bar`: `id` at the place of the kept item the pointer is across from, the first left of
// them all and the last right of them, the others shifted by one. Let go there, it is their order. Null where `id`
// is not kept.
function orderOf(bar, items, id, point) {
    const kept = items.filter(({ pinned }) => pinned).map((item) => item.id);
    if (!kept.includes(id)) return null;
    const left = cardOf(bar, items).x + CARD.padding - CARD.gap / 2;
    const place = Math.floor((point.x - left) / (CARD.item + CARD.gap));
    return dragged(kept, id, kept[Math.min(kept.length - 1, Math.max(0, place))]);
}

// What the menu of `item` offers, top to bottom, each `{ id, label }`, null a rule between two: 'open', which opens
// its mod or shows it while it runs; 'keep', which keeps it in the Dock or takes it out; and 'quit' while it runs.
function entriesOf({ pinned, running }) {
    return [
        { id: 'open', label: running ? 'Show' : 'Open' },
        null,
        { id: 'keep', label: pinned ? 'Remove from Dock' : 'Keep in Dock' },
        ...(running ? [null, { id: 'quit', label: 'Quit' }] : []),
    ];
}

// The menu of the item `id` of `items` with the Dock out in `bar`, `{ item, frame, radius, entries, rules }`: under
// the card, its left edge the item's and MENU.margin inside the camera's sides, `entries` `[{ id, label, rect }]`
// and `rules` the rects of the rules between them, each on the desktop. Null where `id` is none of the items.
function menuOf(bar, items, id) {
    const item = items.find((one) => one.id === id);
    if (!item) return null;
    const listed = entriesOf(item);
    const height = 2 * MENU.padding + listed.reduce((sum, entry) => sum + (entry ? MENU.entry : MENU.rule), 0);
    const card = cardOf(bar, items);
    const furthest = bar.x + bar.width - MENU.margin - MENU.width;
    const x = Math.max(bar.x + MENU.margin, Math.min(tileOf(bar, items, id).x, furthest));
    const y = card.y + card.height + MENU.beside;
    const [entries, rules] = [[], []];
    let top = y + MENU.padding;
    for (const entry of listed) {
        const tall = entry ? MENU.entry : MENU.rule;
        const rect = { x: x + MENU.padding, y: top, width: MENU.width - 2 * MENU.padding, height: tall };
        if (entry) entries.push({ ...entry, rect });
        else rules.push(rect);
        top += tall;
    }
    return { item: id, frame: { x, y, width: MENU.width, height }, radius: MENU.radius, entries, rules };
}

// The id of the entry of `menu`, as menuOf() answers it, at `point` on the desktop, or null.
function entryAt(menu, point) {
    return menu.entries.find(({ rect }) => within(rect, point))?.id ?? null;
}

// Where the item `id` of `items`, as items() answers them, stands with the Dock out in `bar`, as its view lays it, or
// null where it is none of them.
function tileOf(bar, items, id) {
    const at = items.findIndex((item) => item.id === id);
    if (at < 0) return null;
    const kept = items.filter(({ pinned }) => pinned).length;
    const step = CARD.item + CARD.gap;
    const { x: left, y: top } = cardOf(bar, items);
    const start = left + CARD.padding;
    const x = at < kept ? start + at * step : start + runOf(kept) + CARD.gap + dividerOf(items) + (at - kept) * step;
    return { x: Math.round(x), y: top + CARD.padding, width: CARD.item, height: CARD.item };
}

// The Dock's button in `bar`: EDGE past the host's controls, centred on the bar's height, at its top where the bar is
// lower than the button.
function buttonOf(bar) {
    const x = bar.x + bar.controls + EDGE;
    const y = bar.y + Math.max(0, (bar.height - BUTTON.height) / 2);
    return { x: Math.round(x), y: Math.round(y), width: BUTTON.width, height: BUTTON.height };
}

// The card the Dock's `items` stand in out in `bar`, as its view lays it: its left edge the button's, EDGE below the
// bar and the button, and no wider than the room left of the camera's right side less EDGE.
function cardOf(bar, items) {
    const button = buttonOf(bar);
    const kept = items.filter(({ pinned }) => pinned).length;
    const wide = 2 * CARD.padding + runOf(kept) + CARD.gap + dividerOf(items) + runOf(items.length - kept);
    const width = Math.min(wide, Math.max(0, bar.x + bar.width - EDGE - button.x));
    const y = Math.max(bar.y + bar.height, button.y + button.height) + EDGE;
    return { x: button.x, y: Math.round(y), width: Math.round(width), height: 2 * CARD.padding + CARD.item };
}

// What the Dock covers in `bar` with `items`, `{ frame, radius }`: its card while `out`, and its button, a capsule,
// while it is not.
function coverOf(bar, out, items) {
    if (out) return { frame: cardOf(bar, items), radius: RADIUS };
    const frame = buttonOf(bar);
    return { frame, radius: frame.height / 2 };
}

// The point of the card laid at `laid` that is drawn at `point` while the card is drawn at `drawn`, as it is while it
// grows from the button or shrinks back: what the pointer is on there. Answers `point` where `drawn` has no area.
function laidAt(laid, drawn, point) {
    if (!(drawn.width > 0 && drawn.height > 0)) return point;
    return {
        x: laid.x + ((point.x - drawn.x) * laid.width) / drawn.width,
        y: laid.y + ((point.y - drawn.y) * laid.height) / drawn.height,
    };
}

// MARK: - Private
function within({ x, y, width, height }, point) {
    return point.x >= x && point.x < x + width && point.y >= y && point.y < y + height;
}

// How wide `count` items stand in a row across the card, the room between them included.
function runOf(count) {
    return count ? count * (CARD.item + CARD.gap) - CARD.gap : 0;
}

// How wide the hairline between the items kept and those running stands, with the room on each side of it, where
// there are both.
function dividerOf(items) {
    const kept = items.filter(({ pinned }) => pinned).length;
    return kept && items.length > kept ? 1 + 3 * CARD.gap : 0;
}

export {
    EDGE,
    BUTTON,
    RADIUS,
    CARD,
    SLOP,
    MENU,
    items,
    dragged,
    inputOf,
    itemAt,
    drags,
    orderOf,
    entriesOf,
    menuOf,
    entryAt,
    tileOf,
    buttonOf,
    cardOf,
    coverOf,
    laidAt,
};
