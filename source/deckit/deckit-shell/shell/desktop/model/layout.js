import * as TOKEN from '../../../../deckit-sdk/shell/ui/token/index.js';

// MARK: - Property
// A window's frame: the margin its shadow takes around it, as far as the key window's shadow reaches below it, the
// rounding of its corners, and its title bar's height where its mod gives none, the kit's title bar's, a 32 control
// with 8 above and below.
const SHADOW = 48;
const RADIUS = 16;
const TITLE_BAR = Object.freeze({ height: 48 });
// The buttons in the title bar: close, minimize and zoom, their size and the room between them; the group's width; how
// far in from the frame's left they stand where the mod gives no origin, as far as they stand down in the default bar;
// and the room a window keeps past the title bar area's start.
const BUTTONS = Object.freeze(['close', 'minimize', 'zoom']);
const BUTTON = Object.freeze({ size: 12, gap: 8 });
const GROUP = BUTTONS.length * BUTTON.size + (BUTTONS.length - 1) * BUTTON.gap;
const INSET = (TITLE_BAR.height - BUTTON.size) / 2;
const ROOM = 42;
// The title bar of a window opened with no options of its own.
const DEFAULT_BAR = barOf();
// A window is never smaller than its buttons with room past them and its title bar.
const MINIMUM = Object.freeze({ width: DEFAULT_BAR.areaX + ROOM, height: TITLE_BAR.height });
// How far a new window stands from the key window.
const CASCADE = 24;
// How much of a window's title bar stays on the desktop, so it can always be dragged back.
const KEPT = 64;
// Where panel windows stand in the host's bar: in from its right end, a floating surface's margin, and apart.
const PANEL = Object.freeze({ margin: TOKEN.FLOAT.margin, gap: 8 });
// The tiles a window takes in the tile area: its halves, its quarters and the whole of it, which stand REACH apart.
const TILES = Object.freeze(['left', 'right', 'top-left', 'top-right', 'bottom-left', 'bottom-right', 'fill']);
// Where a window dragged by its title bar is let go to take a tile: the pointer this near a side of the tile area or
// past it, a hand's slack, and a corner as far along a side as a title bar may be kept across.
const DROP = Object.freeze({ edge: 8, corner: KEPT });
// How near an edge of a window the hand moves or resizes comes to a line it can meet before it lands there: as far as
// a hand aiming at a line falls short or long of it, so it never holds a side the hand pulls on past that.
const SNAP = 8;
// How far out from a side of a window a press holds that side, a side's reach, and how wide the square about a
// corner's point is that holds the corner.
const REACH = 8;
const CORNER = 24;
// The sides and the corners a drag of which resizes a window, as partsOf names them.
const EDGES = Object.freeze(['top', 'bottom', 'left', 'right', 'top-left', 'top-right', 'bottom-left', 'bottom-right']);
// The handle a window shows where a pointer is in a reach, drawn in the window over its content: a stroke `length`
// long and `thickness` thick along the window's outline, `gap` in from it, round at both ends.
const HANDLE = Object.freeze({ length: 40, thickness: 4, gap: 4 });
// How far in from a window's outline its handles' middle line runs, and how round that line is at a corner.
const HANDLE_IN = HANDLE.gap + HANDLE.thickness / 2;
const HANDLE_RADIUS = RADIUS - HANDLE_IN;

// MARK: - Initializer
// MARK: - Public
// Where normal windows show in a rect, the desktop, or a stage of a size at 0,0, with `strip` px at its top for the
// host's bar: the rect under the bar.
function desktopOf({ x = 0, y = 0, width, height }, strip) {
    return { x, y: y + strip, width, height: Math.max(0, height - strip) };
}

// Where a zoomed window goes and what its tiles split: the desktop but a side's reach along each of its sides, so every
// edge of a window there can be held.
function tiledIn(desktop) {
    return {
        x: desktop.x + REACH,
        y: desktop.y + REACH,
        width: Math.max(0, desktop.width - 2 * REACH),
        height: Math.max(0, desktop.height - 2 * REACH),
    };
}

// A window's title bar from what it opened with: `style` 'titled', the bar the shell draws with the window's title over
// the content, or 'unified', the content under a transparent bar that is its toolbar; `height`; `origin` `{ x, y }`
// where the buttons' group stands from the frame's top left, each left out for the default, INSET in and centred on
// the height, a `y` past the bar's bottom standing it there; and `enabled`, whether each button acts. `areaX` is
// where the title bar area starts, one gap past the group.
function barOf({ style = 'titled', height = TITLE_BAR.height, origin = {}, enabled = {} } = {}) {
    const lowest = height - BUTTON.size;
    const x = Math.round(Math.max(0, origin.x ?? INSET));
    const y = Math.round(Math.min(lowest, Math.max(0, origin.y ?? lowest / 2)));
    const on = Object.fromEntries(BUTTONS.map((name) => [name, enabled[name] !== false]));
    return Object.freeze({ style, height, x, y, areaX: x + GROUP + BUTTON.gap, enabled: Object.freeze(on) });
}

// The minimum a window has: the one its mod gives, no smaller than its buttons with ROOM past them and its title bar.
function minimumOf({ width = 0, height = 0 } = {}, bar = DEFAULT_BAR) {
    return { width: Math.max(bar.areaX + ROOM, width), height: Math.max(bar.height, height) };
}

// Where a new window `size` big opens: its `restored` frame, or cascaded from the top left of `after`, the frame of the
// window it follows, or centred on the desktop; kept where its title bar can be reached.
function placed({ size, restored = null, after = null, desktop, bar = TITLE_BAR.height }) {
    if (restored) return kept(restored, desktop, bar);
    if (after) {
        const x = after.x + CASCADE;
        const y = after.y + CASCADE;
        const fits = x + size.width <= desktop.x + desktop.width && y + size.height <= desktop.y + desktop.height;
        return kept({ ...size, x: fits ? x : desktop.x + CASCADE, y: fits ? y : desktop.y + CASCADE }, desktop, bar);
    }
    const x = desktop.x + Math.max(0, (desktop.width - size.width) / 2);
    const y = desktop.y + Math.max(0, (desktop.height - size.height) / 3);
    return kept({ ...size, x, y }, desktop, bar);
}

// The frame moved so its title bar, `bar` high, stays on the desktop, at least KEPT px of it across, its top no higher
// than a side's reach under the desktop's top, where the top edge can be held.
function kept({ x, y, width, height }, desktop, bar = TITLE_BAR.height) {
    const left = desktop.x + KEPT - width;
    const right = desktop.x + desktop.width - KEPT;
    const bottom = desktop.y + desktop.height - bar;
    return rounded({
        x: Math.min(right, Math.max(left, x)),
        y: Math.min(bottom, Math.max(desktop.y + REACH, y)),
        width,
        height,
    });
}

// The frame a mod's resize sets of a window at `frame`: `size`, its top left where it was, then brought into reach of
// `desktop`, the desktop under the bar, as kept brings it; its size as it is.
function sizedIn(frame, { width, height }, desktop, bar = TITLE_BAR.height) {
    const { x, y } = kept({ ...frame, width, height }, desktop, bar);
    return { x, y, width, height };
}

// The frames of the panel windows in the bar, each `{ size }`, in the order they opened, in a stage `width` wide with
// the host's bar `bar` high across its top. They stand in the bar right to left from PANEL.margin in from its right
// end, PANEL.gap apart, each no higher than the bar and centred on its height.
function panelsIn(panels, { width, bar }) {
    let right = width - PANEL.margin;
    return panels.map(({ size }) => {
        const across = Math.round(size.width);
        const high = Math.min(Math.round(size.height), bar);
        const frame = { x: right - across, y: Math.round((bar - high) / 2), width: across, height: high };
        right = frame.x - PANEL.gap;
        return frame;
    });
}

// The room each of `panels`, `{ size }` as panelsIn takes them, has in the bar, in their order, `{ width, height }`: the
// bar's width past the host's controls, `controls` wide from its left end, less PANEL.margin at each end and what each
// other panel window in the bar takes, its width and PANEL.gap, and the bar's height.
function roomsIn(panels, { width, bar, controls }) {
    const taken = panels.reduce((sum, { size }) => sum + Math.round(size.width) + PANEL.gap, 0);
    const whole = width - controls - 2 * PANEL.margin;
    return panels.map((panel) => {
        const others = taken - Math.round(panel.size.width) - PANEL.gap;
        return { width: Math.max(0, whole - others), height: bar };
    });
}

// The rounding of the frame of a panel window in the bar: a capsule.
function panelRadius(frame) {
    return frame.height / 2;
}

// The frame as a drag leaves it while it goes, its top no higher than a side's reach under the host's bar, where the
// top edge can be held: one moved stays there, and one whose top edge is dragged stops there.
function underBar({ x, y, width, height }, desktop, { moved }) {
    const top = desktop.y + REACH;
    if (y >= top) return { x, y, width, height };
    if (moved) return { x, y: top, width, height };
    return { x, y: top, width, height: Math.max(0, height - (top - y)) };
}

// The frame `from` resized by a drag of its `edge` by `dx`, `dy`: `edge` names the sides it moves, of `top`,
// `bottom`, `left`, `right`, as `top-left`. The opposite side stays put at the minimum.
function resized(from, edge, dx, dy, minimum) {
    const sides = new Set(edge.split('-'));
    let { x, y, width, height } = from;
    if (sides.has('right')) width = Math.max(minimum.width, from.width + dx);
    if (sides.has('bottom')) height = Math.max(minimum.height, from.height + dy);
    if (sides.has('left')) {
        width = Math.max(minimum.width, from.width - dx);
        x = from.x + from.width - width;
    }
    if (sides.has('top')) {
        height = Math.max(minimum.height, from.height - dy);
        y = from.y + from.height - height;
    }
    return rounded({ x, y, width, height });
}

// The parts of a window's frame at `frame`: `rect`, the frame's own surface, grown by its shadow; `window`, the
// window in that surface; and `edges`, the reaches that resize it, each `{ edge, rect }` in the surface, the corners'
// first, as they win where they meet a side's, a corner's square partly in the window, where the content, laid over
// the frame, takes a press first.
function partsOf(frame) {
    const rect = {
        x: frame.x - SHADOW,
        y: frame.y - SHADOW,
        width: frame.width + 2 * SHADOW,
        height: frame.height + 2 * SHADOW,
    };
    const window = { x: SHADOW, y: SHADOW, width: frame.width, height: frame.height };
    const outer = SHADOW - REACH;
    const band = (edge, x, y, width, height) => ({ edge, rect: { x, y, width, height } });
    const square = (edge, x, y) => band(edge, x - CORNER / 2, y - CORNER / 2, CORNER, CORNER);
    const far = { x: SHADOW + frame.width, y: SHADOW + frame.height };
    const edges = [
        square('top-left', SHADOW, SHADOW),
        square('top-right', far.x, SHADOW),
        square('bottom-left', SHADOW, far.y),
        square('bottom-right', far.x, far.y),
        band('top', SHADOW, outer, frame.width, REACH),
        band('bottom', SHADOW, far.y, frame.width, REACH),
        band('left', outer, SHADOW, REACH, frame.height),
        band('right', far.x, SHADOW, REACH, frame.height),
    ];
    return { rect, window, edges };
}

// Each button's room in the buttons' surface, `{ name, x, y, width, height }`, in their order.
function buttonsOf(bar = DEFAULT_BAR) {
    const { size, gap } = BUTTON;
    return BUTTONS.map((name, at) => ({ name, x: bar.x + at * (size + gap), y: bar.y, width: size, height: size }));
}

// What the content of a window with the title bar `bar` is told of it, `{ height, controlsWidth }`, where the buttons
// stand over its top and the title bar area starts; or null, for content under no bar of the shell's.
function guideOf(bar) {
    return bar && bar.style !== 'titled' ? { height: bar.height, controlsWidth: bar.areaX } : null;
}

// A titled window has the shell's title bar over its content: the frame `size` big holds the content and that bar, and
// the content is laid in the frame below it.
function framedSize(size, bar = DEFAULT_BAR) {
    return bar.style === 'titled' ? { width: size.width, height: size.height + bar.height } : size;
}

function contentOf(frame, bar = DEFAULT_BAR) {
    if (bar.style !== 'titled') return frame;
    return { ...frame, y: frame.y + bar.height, height: Math.max(0, frame.height - bar.height) };
}

// The title bar the shell draws for a titled window, in the frame's surface (partsOf `rect`).
function titleBarOf(frame, bar = DEFAULT_BAR) {
    return { x: SHADOW, y: SHADOW, width: frame.width, height: bar.height };
}

// The frame of the tile `name`, one of TILES, in the tile area `area`: the tiles stand REACH apart, the left half
// takes half the width the gap leaves rounded, the right half what is left, the top quarters half the height the gap
// leaves rounded and the bottom ones what is left.
function tileOf(name, area) {
    if (name === 'fill') return rounded(area);
    const sides = new Set(name.split('-'));
    const half = { width: Math.round((area.width - REACH) / 2), height: Math.round((area.height - REACH) / 2) };
    const left = sides.has('left');
    const quarter = sides.has('top') || sides.has('bottom');
    const top = !sides.has('bottom');
    return rounded({
        x: left ? area.x : area.x + half.width + REACH,
        y: quarter && !top ? area.y + half.height + REACH : area.y,
        width: left ? half.width : area.width - half.width - REACH,
        height: quarter ? (top ? half.height : area.height - half.height - REACH) : area.height,
    });
}

// The tile a window dragged by its title bar takes let go with the pointer at `point` on the stage, or null: a half
// at the tile area's left or right side, a quarter at its corner along that side, and the whole of it at its top.
function dropAt({ x, y }, area) {
    const left = x <= area.x + DROP.edge;
    const right = x >= area.x + area.width - DROP.edge;
    if (left || right) {
        const side = left ? 'left' : 'right';
        if (y <= area.y + DROP.corner) return `top-${side}`;
        if (y >= area.y + area.height - DROP.corner) return `bottom-${side}`;
        return side;
    }
    return y <= area.y + DROP.edge ? 'fill' : null;
}

// The frame a hand moves or resizes with each of its `sides` that comes within SNAP of a line it can meet landing on
// the nearest: a side of the tile area `area`, or by a window in `others` beside it, one no further off than that, the
// line REACH out from the side facing it, as tiles stand apart, and the line of the side alike. A move names all four
// sides and moves the frame whole; a resize moves the sides it names, never below `minimum`. Between the lines it
// follows as it is.
function snapped(frame, sides, others, area, minimum = MINIMUM) {
    const off = REACH + SNAP;
    const beside = (from, length, at, size) => from < at + size + off && at < from + length + off;
    const across = others.filter((other) => beside(frame.y, frame.height, other.y, other.height));
    const along = others.filter((other) => beside(frame.x, frame.width, other.x, other.width));
    const [ends, starts] = [
        [area.x, area.x + area.width],
        [area.y, area.y + area.height],
    ];
    const lefts = [...ends, ...across.flatMap(({ x, width }) => [x, x + width + REACH])];
    const rights = [...ends, ...across.flatMap(({ x, width }) => [x + width, x - REACH])];
    const tops = [...starts, ...along.flatMap(({ y, height }) => [y, y + height + REACH])];
    const bottoms = [...starts, ...along.flatMap(({ y, height }) => [y + height, y - REACH])];
    const nearest = (at, lines) =>
        lines.reduce((best, line) => (Math.abs(line - at) <= Math.abs(best - at) ? line : best), Infinity);
    const pull = (at, lines) => {
        const line = nearest(at, lines);
        return Math.abs(line - at) <= SNAP ? line - at : null;
    };
    const has = new Set(sides);
    let { x, y, width, height } = frame;
    if (has.size === 4) {
        const dx = [pull(x, lefts), pull(x + width, rights)].filter((d) => d !== null);
        const dy = [pull(y, tops), pull(y + height, bottoms)].filter((d) => d !== null);
        const least = (ds) => ds.reduce((best, d) => (Math.abs(d) < Math.abs(best) ? d : best), ds[0] ?? 0);
        return rounded({ x: x + least(dx), y: y + least(dy), width, height });
    }
    const right = x + width;
    const bottom = y + height;
    const fits = (size, least) => size >= least;
    if (has.has('left') && pull(x, lefts) !== null && fits(right - (x + pull(x, lefts)), minimum.width)) {
        x += pull(x, lefts);
        width = right - x;
    }
    if (has.has('right') && pull(right, rights) !== null && fits(right + pull(right, rights) - x, minimum.width))
        width = right + pull(right, rights) - x;
    if (has.has('top') && pull(y, tops) !== null && fits(bottom - (y + pull(y, tops)), minimum.height)) {
        y += pull(y, tops);
        height = bottom - y;
    }
    if (has.has('bottom') && pull(bottom, bottoms) !== null && fits(bottom + pull(bottom, bottoms) - y, minimum.height))
        height = bottom + pull(bottom, bottoms) - y;
    return rounded({ x, y, width, height });
}

// The line a window's handles are drawn along, for a window `width` by `height`, from its top left: `path`, closed,
// clockwise from the left end of its top side, and `length`, how long it is.
function outlineOf({ width, height }) {
    const [r, at] = [HANDLE_RADIUS, HANDLE_IN];
    const [across, down] = sidesOf({ width, height });
    const arc = (x, y) => `a${r} ${r} 0 0 1 ${x} ${y}`;
    const path =
        `M${at + r} ${at}h${across}${arc(r, r)}v${down}${arc(-r, r)}` +
        `h${-across}${arc(-r, -r)}v${-down}${arc(r, -r)}z`;
    return { path, length: 2 * (across + down) + 2 * Math.PI * r };
}

// How far along a window's outline (outlineOf) the middle of a handle is, for a pointer at `point`, from the window's
// top left, in the reach of `edge`: abreast of the pointer on a side, and at the middle of a corner's rounding.
function alongOf({ width, height }, edge, point) {
    const [across, down] = sidesOf({ width, height });
    const quarter = (Math.PI * HANDLE_RADIUS) / 2;
    const on = (from, side) => Math.min(side, Math.max(0, from - RADIUS));
    const starts = [0, across + quarter, across + down + 2 * quarter, 2 * across + down + 3 * quarter];
    const corner = ['top-right', 'bottom-right', 'bottom-left', 'top-left'].indexOf(edge);
    if (corner >= 0) return starts[corner] + [across, down][corner % 2] + quarter / 2;
    const side = ['top', 'right', 'bottom', 'left'].indexOf(edge);
    const from = [point.x, point.y, width - point.x, height - point.y][side];
    return starts[side] + on(from, [across, down][side % 2]);
}

// MARK: - Private
// How long the straight parts of a window's outline are, across and down.
function sidesOf({ width, height }) {
    const straight = (side) => Math.max(0, side - 2 * RADIUS);
    return [straight(width), straight(height)];
}

function rounded({ x, y, width, height }) {
    return { x: Math.round(x), y: Math.round(y), width: Math.round(width), height: Math.round(height) };
}

export {
    SHADOW,
    RADIUS,
    TITLE_BAR,
    BUTTONS,
    BUTTON,
    DEFAULT_BAR,
    MINIMUM,
    PANEL,
    TILES,
    DROP,
    SNAP,
    REACH,
    CORNER,
    EDGES,
    HANDLE,
    outlineOf,
    alongOf,
    barOf,
    buttonsOf,
    guideOf,
    desktopOf,
    tiledIn,
    minimumOf,
    placed,
    kept,
    sizedIn,
    panelsIn,
    roomsIn,
    panelRadius,
    underBar,
    resized,
    partsOf,
    framedSize,
    contentOf,
    titleBarOf,
    tileOf,
    dropAt,
    snapped,
};
