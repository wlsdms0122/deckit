import * as LIST from '../../../deckit-sdk/shell/ui/list/index.js';
import * as TOKEN from '../../../deckit-sdk/shell/ui/token/index.js';
import * as MOTION from '../../../deckit-sdk/shell/ui/motion/index.js';
import * as DOCK from './model/dock.js';

// MARK: - Property
const { RADIUS, CARD } = DOCK;
// How long the Dock stays out once the pointer has left it.
const HIDE_DELAY = 400;
// An item: square, as tall as the card inside its padding, the icon 4px in from its edges; its mark in the card's
// padding under it, its centre `dot` px in from the card's edge, `running` across, or `asking` where its mod asks for
// attention. The button's glyph, and its mark while any app asks for attention, `asking` across, centred `mark` px
// in from the button's right edge.
const ITEM = Object.freeze({ size: CARD.item, inset: 4, dot: 4 });
const DOT = Object.freeze({ running: 4, asking: 6 });
const GLYPH = Object.freeze({ size: 16, mark: 7 });
// The card's padding around its items.
const CARD_PADDING = CARD.padding;
// How far below the card, out, the name label stands.
const BESIDE = DOCK.MENU.beside;
const STYLE = `
    .deckit-dock { position: fixed; pointer-events: none; }
    .deckit-dock-reach, .deckit-dock-card { pointer-events: auto; --app-region: no-drag; }
    .deckit-dock-reach { position: absolute; }
    .deckit-dock-glyph {
        position: absolute;
        display: flex;
        align-items: center;
        justify-content: center;
        color: var(--deckit-text);
        pointer-events: none;
        transition: opacity var(--deckit-enter-fade) var(--deckit-enter-curve);
    }
    .deckit-dock[data-out] .deckit-dock-glyph {
        opacity: 0;
        transition: opacity var(--deckit-exit-fade) var(--deckit-exit-curve);
    }
    .deckit-dock-glyph[data-attention]::after {
        content: '';
        position: absolute;
        top: calc(50% - ${DOT.asking / 2}px);
        right: ${GLYPH.mark - DOT.asking / 2}px;
        width: ${DOT.asking}px;
        height: ${DOT.asking}px;
        border-radius: var(--deckit-radius-round);
        background: var(--deckit-accent);
    }
    .deckit-dock-card {
        position: absolute;
        inset: 0;
        display: flex;
        align-items: center;
        gap: ${CARD.gap}px;
        box-sizing: border-box;
        padding: ${CARD_PADDING}px;
        overflow: hidden;
        transform-origin: top left;
        transform: var(--deckit-dock-rest);
        border-radius: var(--deckit-dock-rest-radius);
        background-color: var(--deckit-elevated);
        box-shadow: var(--deckit-rim), var(--deckit-shadow-float);
        transition:
            transform var(--deckit-exit) var(--deckit-exit-curve),
            border-radius var(--deckit-exit) var(--deckit-exit-curve),
            background-color var(--deckit-press-fade) var(--deckit-press-curve);
    }
    .deckit-dock[data-out] .deckit-dock-card {
        overflow-x: auto;
        transform: none;
        border-radius: ${RADIUS}px;
        transition:
            transform var(--deckit-enter) var(--deckit-enter-curve),
            border-radius var(--deckit-enter) var(--deckit-enter-curve),
            background-color var(--deckit-press-fade) var(--deckit-press-curve);
    }
    .deckit-dock-items {
        display: flex;
        align-items: center;
        gap: ${CARD.gap}px;
        opacity: 0;
        transition: opacity var(--deckit-exit-fade) var(--deckit-exit-curve);
    }
    .deckit-dock[data-out] .deckit-dock-items {
        opacity: 1;
        transition: opacity var(--deckit-enter-fade) var(--deckit-enter-curve) calc(var(--deckit-enter) / 2);
    }
    @media (prefers-reduced-motion: reduce) {
        .deckit-dock[data-out] .deckit-dock-card {
            animation: deckit-dock-in var(--deckit-enter-fade) var(--deckit-enter-curve);
        }
    }
    @keyframes deckit-dock-in { from { opacity: 0; } }
    .deckit-dock-card[data-material], .deckit-dock-label[data-material], .deckit-dock-menu[data-material] {
        background-color: color-mix(in srgb, var(--deckit-elevated) var(--deckit-glass), transparent);
    }
    .deckit-dock-list { display: flex; gap: ${CARD.gap}px; }
    .deckit-dock-divider {
        flex: 0 0 auto;
        height: 32px;
        margin: 0 ${CARD.gap}px;
        border-left: 1px solid var(--deckit-divider);
    }
    .deckit-dock-divider[hidden] { display: none; }
    .deckit-dock-item {
        position: relative;
        flex: 0 0 auto;
        display: flex;
        align-items: center;
        justify-content: center;
        width: ${ITEM.size}px;
        height: ${ITEM.size}px;
        box-sizing: border-box;
        padding: ${ITEM.inset}px;
        border: 0;
        border-radius: var(--deckit-radius-card);
        background: transparent;
        cursor: pointer;
        transition: background-color var(--deckit-press-fade) var(--deckit-press-curve);
    }
    .deckit-dock-item:hover { background: var(--deckit-hover); }
    .deckit-dock-item:active { background: var(--deckit-pressed); }
    .deckit-dock-item[data-held] {
        z-index: 1;
        scale: 1.02;
        box-shadow: inset 0 0 0 100vmax var(--deckit-lifted), var(--deckit-shadow-lifted);
    }
    .deckit-dock-item[data-running]::after {
        content: '';
        position: absolute;
        left: calc(50% - ${DOT.running / 2}px);
        top: calc(100% + ${CARD_PADDING - ITEM.dot - DOT.running / 2}px);
        width: ${DOT.running}px;
        height: ${DOT.running}px;
        border-radius: var(--deckit-radius-round);
        background: var(--deckit-tertiary);
        transition: background-color var(--deckit-press-fade) var(--deckit-press-curve);
    }
    .deckit-dock-item[data-active]::after { background: var(--deckit-text); }
    .deckit-dock-item[data-attention]::after {
        left: calc(50% - ${DOT.asking / 2}px);
        top: calc(100% + ${CARD_PADDING - ITEM.dot - DOT.asking / 2}px);
        width: ${DOT.asking}px;
        height: ${DOT.asking}px;
        background: var(--deckit-accent);
    }
    .deckit-dock-label {
        position: fixed;
        transform: translateX(-50%);
        padding: 4px 10px;
        border-radius: var(--deckit-radius-round);
        background: var(--deckit-elevated);
        box-shadow: var(--deckit-rim), var(--deckit-shadow-float);
        color: var(--deckit-text);
        font: var(--deckit-type-body);
        white-space: nowrap;
        pointer-events: none;
        animation: deckit-dock-label-in var(--deckit-press-fade) var(--deckit-press-curve);
    }
    @keyframes deckit-dock-label-in { from { opacity: 0; } }
    .deckit-dock-menu {
        position: fixed;
        box-sizing: border-box;
        background: var(--deckit-elevated);
        box-shadow: var(--deckit-rim), var(--deckit-shadow-float);
        color: var(--deckit-text);
        font: var(--deckit-type-body);
        animation: deckit-dock-label-in var(--deckit-press-fade) var(--deckit-press-curve);
    }
    .deckit-dock-menu[hidden] { display: none; }
    .deckit-dock-menu-entry {
        position: absolute;
        box-sizing: border-box;
        padding: 0 12px 0 8px;
        border: 0;
        border-radius: var(--deckit-radius-control);
        background: transparent;
        color: inherit;
        font: inherit;
        text-align: start;
        white-space: nowrap;
        overflow: hidden;
        cursor: pointer;
    }
    .deckit-dock-menu-entry:hover, .deckit-dock-menu-entry:focus-visible {
        outline: 0;
        background: var(--deckit-selected);
    }
    .deckit-dock-menu-rule { position: absolute; }
    .deckit-dock-menu-rule::after {
        content: '';
        position: absolute;
        inset: 4px 6px;
        background: var(--deckit-divider);
    }
`;

// MARK: - Initializer
// MARK: - Public
// The Dock, drawn where main tells in the document its element is put in: at rest its button in the host's bar, a
// capsule with the kit's grid glyph, marked while any app asks for attention; out, the same surface grown from the
// button's rect to its card's, under the bar, the items fading in as it nears its size, or with reduced motion asked,
// the card fading in. The card holds the items kept there, then those running only, in a row, each its mod's app icon,
// in the order main tells, the one a seat drags lifted. A running item has a dot in the card's padding under its icon,
// in the text's ink for the active mod's item, larger and in the accent where its mod asks for attention; the item
// under the pointer has a step of fill and its name under the card, and a pressed one the next step. It comes out as
// the pointer comes on the button, and stays out while the pointer is on the button, the room between it and the card
// or the card, a press holds it or its menu is open; it goes back faster than it came out; `onOut(out)` hears it come
// out and go back. Still, the surface is glass, its colour a tint over a material laid under it, where the system does
// not ask for less transparency, and so are the menu and the name label, a capsule: `onGlass(materials)` hears `[{
// material, x, y, width, height, cornerRadius }]`, the surface's at its rect, none as it moves. The page recognizes
// nothing: `onPointer(event)` hears what the pointer does on the card and on the menu, `{ part: 'dock', type, x, y,
// button, count }` in the page, a context press as a press of button 2, and what the keyboard presses with `item`
// (desktop/protocol.js pointer); the menu of an item is drawn where main tells it, its entries at the rects the Dock's
// model gave them. `ui` is the page's kit.
function make({ ui, onPointer, onOut, onGlass }) {
    ui.addStyle(STYLE);
    let items = [];
    let active = null;
    let attention = new Set(); // the ids of the mods that ask for attention
    let held = null; // the id of the item a seat drags
    let menu = null; // the menu open, as main tells it
    let menuHeld = null; // what releases the Dock once the menu closes
    let out = false;
    let laid = null; // `{ button, card }`, the rects main tells
    let pointed = false; // whether the pointer is over the Dock
    let holds = 0; // the presses and menus that keep it out
    let hiding = null;
    let named = null; // the name label while it shows
    let moves = 0; // the moves begun, so one that ends late is told apart
    let still = true; // whether it is done moving

    const element = tag('nav', 'deckit-dock');
    element.setAttribute('aria-label', 'Dock');
    const reach = tag('div', 'deckit-dock-reach');
    const card = tag('div', 'deckit-dock-card');
    card.dataset.deckitGlass = ''; // its material is the desktop's to lay
    const glyph = tag('div', 'deckit-dock-glyph');
    glyph.innerHTML = ui.icon('grid', { size: GLYPH.size });
    const keptList = LIST.list({
        element: tag('div', 'deckit-dock-list'),
        key: (item) => item.id,
        create: itemOf,
        update: paint,
        animated: true,
    });
    const divider = tag('div', 'deckit-dock-divider');
    const runningList = LIST.list({
        element: tag('div', 'deckit-dock-list'),
        key: (item) => item.id,
        create: itemOf,
        update: paint,
        animated: true,
    });
    const menuBox = tag('div', 'deckit-dock-menu');
    menuBox.setAttribute('role', 'menu');
    menuBox.dataset.deckitGlass = '';
    menuBox.hidden = true;
    TOKEN.whenOpaque(glaze);
    const lined = tag('div', 'deckit-dock-items');
    lined.append(keptList.element, divider, runningList.element);
    card.append(lined);
    element.append(reach, card, glyph);
    // The menu stands beside what moves, not in it: what moves is what its fixed descendants are placed against, so
    // a menu in it would stand off the model's rects until the move is over.
    const root = tag('div', 'deckit-dock-root');
    root.append(element, menuBox);

    forward(card);
    forward(menuBox);
    element.addEventListener('pointerenter', () => {
        pointed = true;
        settle();
    });
    element.addEventListener('pointerleave', () => {
        pointed = false;
        unname();
        settle();
    });
    element.addEventListener('pointerover', (event) => {
        const row = event.target.closest?.('.deckit-dock-item');
        if (row && !holds) name(row);
    });
    element.addEventListener('pointerdown', () => {
        unname();
        const release = hold();
        const view = element.ownerDocument.defaultView;
        const up = () => {
            view.removeEventListener('pointerup', up, true);
            view.removeEventListener('pointercancel', up, true);
            release();
        };
        view.addEventListener('pointerup', up, true);
        view.addEventListener('pointercancel', up, true);
    });
    // What the keyboard does in the menu: the arrows go from entry to entry, and Escape puts it away.
    menuBox.addEventListener('keydown', (event) => {
        const entries = [...menuBox.querySelectorAll('.deckit-dock-menu-entry')];
        const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
        const focused = menuBox.ownerDocument.activeElement;
        if (step) entries.at((entries.indexOf(focused) + step) % entries.length)?.focus();
        else if (event.key === 'Escape') pressed('dock', '');
        else return;
        event.preventDefault();
    });

    // `dock` `{ button, card, items, active, attention, held, menu }`, as main tells it.
    function update(dock) {
        lay(dock);
        active = dock.active;
        attention = new Set(dock.attention);
        held = dock.held;
        items = dock.items;
        draw(
            items.filter(({ pinned }) => pinned),
            items.filter(({ pinned }) => !pinned)
        );
        glyph.toggleAttribute('data-attention', attention.size > 0);
        drawMenu(dock.menu);
        glaze();
    }

    // MARK: - Private
    // The surface at the card's rect, the room that holds the pointer from the button's top to the card's in the
    // button's column, the glyph at the button's rect, and at rest the surface drawn at the button's rect, a capsule:
    // scaled from the card's top left, its corners as round as the button's once scaled.
    function lay({ button, card: at }) {
        const next = JSON.stringify([button, at]);
        if (JSON.stringify(laid) === next) return;
        laid = { button, card: at };
        place(element, at);
        const inside = { x: button.x - at.x, y: button.y - at.y };
        place(reach, { ...inside, width: button.width, height: at.y - button.y });
        place(glyph, { ...inside, width: button.width, height: button.height });
        const across = button.width / Math.max(1, at.width);
        const down = button.height / Math.max(1, at.height);
        const round = button.height / 2;
        element.style.setProperty(
            '--deckit-dock-rest',
            `translate(${inside.x}px, ${inside.y}px) scale(${across}, ${down})`
        );
        element.style.setProperty('--deckit-dock-rest-radius', `${round / across}px / ${round / down}px`);
    }

    // What the pointer does on `node`, told as it does it: its first button's press there, and with the button held
    // each move and the up, wherever it goes; and a context press, however it is made. A point on the card is told
    // where it is on the card laid at its full size, so a press as the card grows or shrinks is on the item drawn
    // under it. The document does nothing of its own with a press. A context press the keyboard makes is on the item
    // that has the focus.
    function forward(node) {
        const at = ({ clientX: x, clientY: y }) =>
            node === card
                ? DOCK.laidAt(rectOf(element.getBoundingClientRect()), rectOf(card.getBoundingClientRect()), { x, y })
                : { x, y };
        const send = (type, event, more) => onPointer({ part: 'dock', type, ...at(event), ...more });
        const holding = (event) => node.hasPointerCapture(event.pointerId);
        node.addEventListener('pointerdown', (down) => {
            down.preventDefault();
            if (down.button !== 0) return;
            node.setPointerCapture(down.pointerId);
            send('down', down, { button: 0, count: down.detail });
        });
        node.addEventListener('pointermove', (event) => holding(event) && send('move', event, { button: 0 }));
        for (const ends of ['pointerup', 'pointercancel'])
            node.addEventListener(ends, (event) => holding(event) && send('up', event, { button: 0 }));
        node.addEventListener('contextmenu', (event) => {
            event.preventDefault();
            unname();
            const focused = event.target.closest?.('.deckit-dock-item:focus-visible');
            if (focused) return pressed('dock', focused.dataset.modId, 2);
            for (const type of ['down', 'up']) send(type, event, { button: 2 });
        });
    }

    // What the keyboard presses is pressed and let go where it is: the item `item` of the Dock, an entry of the menu
    // with `part` 'dock-menu', or '' to put the menu away.
    function pressed(part, item, button = 0) {
        for (const type of ['down', 'up']) onPointer({ part, item, type, x: 0, y: 0, button });
    }

    // The menu `next` drawn where main tells it, each entry and each rule at its rect, the item it is of marked; the
    // Dock stays out while it is open. Opened from an item that has the focus, its first entry takes the focus, and
    // closed with the focus in it, the item takes it back.
    function drawMenu(next) {
        if (JSON.stringify(next) === JSON.stringify(menu)) return;
        const from = menuBox.ownerDocument.activeElement?.closest?.('.deckit-dock-item, .deckit-dock-menu') ?? null;
        for (const row of card.querySelectorAll('[data-deckit-target]')) row.removeAttribute('data-deckit-target');
        menu = next;
        menuBox.hidden = !menu;
        if (!menu) {
            menuBox.replaceChildren();
            menuHeld?.();
            menuHeld = null;
            return;
        }
        menuHeld ??= hold();
        const of = card.querySelector(`.deckit-dock-item[data-mod-id="${CSS.escape(menu.item)}"]`);
        of?.setAttribute('data-deckit-target', '');
        place(menuBox, menu.frame);
        menuBox.style.borderRadius = menu.radius + 'px';
        const inside = ({ x, y, width, height }) => ({ x: x - menu.frame.x, y: y - menu.frame.y, width, height });
        const entries = menu.entries.map(({ id, label, rect }) => {
            const entry = tag('button', 'deckit-dock-menu-entry');
            entry.type = 'button';
            entry.setAttribute('role', 'menuitem');
            entry.dataset.entry = id;
            entry.textContent = label;
            entry.addEventListener('click', ({ detail }) => detail === 0 && pressed('dock-menu', id));
            return place(entry, inside(rect));
        });
        menuBox.replaceChildren(
            ...entries,
            ...menu.rules.map((rect) => place(tag('div', 'deckit-dock-menu-rule'), inside(rect)))
        );
        if (from) entries[0]?.focus();
    }

    // An item that joins fades in and those that stay glide to where they are drawn; one that leaves goes at once.
    function draw(kept, running) {
        MOTION.glide([...card.querySelectorAll('.deckit-dock-item, .deckit-dock-divider')], () => {
            keptList.set(kept);
            runningList.set(running);
            divider.hidden = !kept.length || !running.length;
        });
    }

    function itemOf(item) {
        const row = tag('button', 'deckit-dock-item');
        row.type = 'button';
        row.dataset.modId = item.id;
        // An item the keyboard clicks is pressed and let go where it is.
        row.addEventListener('click', ({ detail }) => detail === 0 && pressed('dock', item.id));
        paint(row, item);
        return row;
    }

    function paint(row, item) {
        row.toggleAttribute('data-active', item.id === active);
        row.toggleAttribute('data-held', item.id === held);
        row.toggleAttribute('data-running', item.running);
        if (attention.has(item.id) && !row.hasAttribute('data-attention') && row.isConnected) ask(row);
        row.toggleAttribute('data-attention', attention.has(item.id));
        row.dataset.name = item.name;
        const states = [item.running && 'running', attention.has(item.id) && 'asks for attention'].filter(Boolean);
        row.setAttribute('aria-label', [item.name, ...states].join(', '));
        const drawn = JSON.stringify([item.icon, item.name]);
        if (row.dataset.drawn === drawn) return;
        row.dataset.drawn = drawn;
        row.replaceChildren(ui.appIcon(item.icon, { size: 'dock' }));
    }

    // An item that asks for attention lights once in the selection's tint, its dot easing to the accent: no bounce.
    function ask(row) {
        const style = row.ownerDocument.defaultView.getComputedStyle(row);
        const lit = style.getPropertyValue('--deckit-selected').trim();
        if (lit) MOTION.swell(row, { backgroundColor: style.backgroundColor }, { backgroundColor: lit });
    }

    // The name of the item `row` under the card, centred on it, at once, shown while the Dock is out and nothing holds
    // it.
    function name(row) {
        if (!out || !laid) return;
        if (!named) {
            named = tag('div', 'deckit-dock-label');
            named.setAttribute('aria-hidden', 'true');
            named.dataset.deckitGlass = '';
            root.append(named);
        }
        const at = row.getBoundingClientRect();
        named.textContent = row.dataset.name;
        named.style.left = at.left + at.width / 2 + 'px';
        named.style.top = laid.card.y + laid.card.height + BESIDE + 'px';
        glaze();
    }

    function unname() {
        named?.remove();
        named = null;
        glaze();
    }

    // Kept out until the returned release runs, once.
    function hold() {
        holds++;
        settle();
        return () => {
            holds--;
            settle();
        };
    }

    // Out at once as the pointer comes or something holds it; back in a moment after neither is so.
    function settle() {
        clearTimeout(hiding);
        if (pointed || holds > 0) return grow(true);
        hiding = setTimeout(() => grow(false), HIDE_DELAY);
    }

    function grow(on) {
        if (out === on) return;
        out = on;
        if (!on) unname();
        element.toggleAttribute('data-out', on);
        onOut(on);
        still = false;
        glaze();
        const move = ++moves;
        moved(() => move === moves && ((still = true), glaze()));
    }

    // Once what moves it, growing, shrinking or fading, is over.
    function moved(then) {
        const running = element.getAnimations({ subtree: true }).filter(isMove);
        Promise.all(running.map(({ finished }) => finished.catch(() => {}))).then(then);
    }

    // The surface as glass while it is still, out or at rest, opaque otherwise, the menu and the name label as glass
    // with it, and main told where.
    function glaze() {
        const glass = still && !!laid && !TOKEN.opaque();
        card.toggleAttribute('data-material', glass);
        menuBox.toggleAttribute('data-material', glass && !!menu);
        named?.toggleAttribute('data-material', glass);
        if (!glass) return onGlass([]);
        const surface = out ? laid.card : laid.button;
        const label = named?.getBoundingClientRect();
        onGlass([
            { material: 'popover', ...surface, cornerRadius: out ? RADIUS : surface.height / 2 },
            ...(menu ? [{ material: 'menu', ...menu.frame, cornerRadius: menu.radius }] : []),
            ...(label ? [{ material: 'popover', ...rectOf(label), cornerRadius: label.height / 2 }] : []),
        ]);
    }

    return { element: root, update };
}

// MARK: - Private
// A move or a fade, not the card's tint easing in or out.
function isMove({ transitionProperty }) {
    return transitionProperty !== 'background-color';
}

// The rect of a DOMRect, as plain data.
function rectOf({ x, y, width, height }) {
    return { x, y, width, height };
}

// `node` at `rect` in what it is placed against.
function place(node, { x, y, width, height }) {
    Object.assign(node.style, { left: x + 'px', top: y + 'px', width: width + 'px', height: height + 'px' });
    return node;
}

function tag(name, className) {
    const made = document.createElement(name);
    made.className = className;
    return made;
}

export { make };
