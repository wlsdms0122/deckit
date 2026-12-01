import * as ICON from '../icon/index.js';
import * as LAYER from '../layer/index.js';
import * as PLACE from '../place/index.js';
import * as PRESENTATION from '../presentation/index.js';
import * as LISTBOX from '../list/listbox.js';

// MARK: - Property
const STYLE = `
    .deckit-menu {
        position: fixed;
        box-sizing: border-box;
        overflow-y: auto;
        overscroll-behavior: contain;
        padding: 4px;
        border-radius: var(--deckit-radius-large);
        background: var(--deckit-elevated);
        box-shadow: var(--deckit-rim), var(--deckit-shadow-float);
        color: var(--deckit-text);
        font: var(--deckit-type-body);
    }
    .deckit-menu-separator { height: 1px; margin: 4px 6px; background: var(--deckit-divider); }
    .deckit-menu-row {
        display: flex;
        align-items: center;
        gap: 7px;
        min-height: 28px;
        height: 28px;
        padding: 0 12px 0 8px;
        border-radius: var(--deckit-radius-control);
        cursor: pointer;
        white-space: nowrap;
    }
    .deckit-menu-row[data-ticks] { padding-left: 6px; }
    .deckit-menu-row[data-active] { background: var(--deckit-selected); }
    .deckit-menu-row[aria-disabled='true'] { color: var(--deckit-disabled); cursor: default; }
    .deckit-menu-tick { display: flex; flex: 0 0 14px; color: var(--deckit-accent); }
    .deckit-menu-row:not([aria-checked='true']) .deckit-menu-tick { visibility: hidden; }
    .deckit-menu-icon { display: flex; flex: 0 0 auto; color: var(--deckit-muted); }
    .deckit-menu[data-icons] .deckit-menu-icon { justify-content: center; width: 16px; }
    .deckit-menu-label { flex: 1 1 auto; overflow: hidden; line-height: 28px; }
    .deckit-menu-more { display: flex; flex: 0 0 auto; margin: 0 -6px 0 16px; color: var(--deckit-muted); }
    .deckit-menu-hint { flex: 0 0 auto; margin-left: 16px; color: var(--deckit-muted); }
    .deckit-toolbar { display: none; gap: 1px; align-items: center; padding: 3px; max-height: none; overflow: visible; }
    .deckit-select {
        display: flex;
        align-items: center;
        gap: 6px;
        flex: 0 0 auto;
        max-width: 240px;
        height: var(--deckit-control);
        padding: 0 8px 0 12px;
        border: 0;
        border-radius: var(--deckit-radius-round);
        background: var(--deckit-fill);
        color: var(--deckit-text);
        font: var(--deckit-type-body);
        cursor: pointer;
    }
    .deckit-select[data-size='small'] { height: 24px; padding: 0 6px 0 10px; font: var(--deckit-type-small); }
    .deckit-select:hover { background: var(--deckit-selected); }
    .deckit-select-icon { display: flex; flex: 0 0 auto; margin-left: -2px; }
    .deckit-select-label { flex: 0 1 auto; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .deckit-select-caret { display: flex; flex: 0 0 auto; color: var(--deckit-muted); }
    [data-deckit-target] { outline: 2px solid var(--deckit-target); outline-offset: -2px; }
`;
// How long the pointer rests on a row before its submenu opens, and on another row before it closes.
const SUBMENU_OPEN_MS = 120;
const SUBMENU_CLOSE_MS = 200;
const WIDTH_MIN = 160;
// While the menu is open, rows out of view wear their faces a few at a time, a frame's length apart: a face takes a
// few ms to read in.
const FACES_PER_TURN = 2;
const TURN_MS = 16;
const openUnder = new WeakMap(); // anchor -> the menu open under it

// MARK: - Initializer
// MARK: - Public
function make() {
    return { menu, select, contextMenu, floatingToolbar, autocomplete };
}

// MARK: - Private
// A menu under an anchor or at a point. Under an anchor one at a time: the press on the anchor is the menu's own,
// so nothing else would close it, and a second press closes it and returns null.
function menu({ items, anchor = null, point = null, onClose }) {
    const open = anchor && openUnder.get(anchor);
    if (open?.isOpen()) {
        open.close();
        return null;
    }
    const shown = popMenu({
        items,
        point,
        anchor,
        onClose: () => {
            if (anchor && openUnder.get(anchor) === shown) openUnder.delete(anchor);
            onClose?.();
        },
    });
    if (anchor) openUnder.set(anchor, shown);
    return shown;
}

// One of `options` ({ value, label, font, icon, hint }), chosen from a menu. A choice is reported; the caller sets it.
// It is named by `label`, the words beside it, and its value is the chosen option's label.
function select({ options, value = null, size = 'medium', label: name = '', onChange }) {
    let current = value;
    let choices = options;
    let shown = null;
    const element = tag('button', 'deckit-select');
    element.type = 'button';
    element.dataset.size = size;
    element.setAttribute('role', 'combobox');
    if (name) element.setAttribute('aria-label', name);
    element.setAttribute('aria-haspopup', 'listbox');
    element.setAttribute('aria-expanded', 'false');
    const glyph = tag('span', 'deckit-select-icon');
    const label = tag('span', 'deckit-select-label');
    const caret = tag('span', 'deckit-select-caret');
    caret.innerHTML = ICON.icon('chevronsUpDown', { size: 13 });
    element.append(glyph, label, caret);
    const set = (next) => {
        current = next;
        const option = choices.find((candidate) => candidate.value === current);
        label.textContent = element.value = option ? option.label : '';
        label.style.fontFamily = option?.font || '';
        glyph.style.display = option?.icon ? '' : 'none';
        glyph.innerHTML = option?.icon ? iconMarkup(option.icon) : '';
    };
    const setOptions = (next) => {
        choices = next;
        set(current);
    };
    const open = () => {
        element.setAttribute('aria-expanded', 'true');
        shown = popMenu({
            anchor: element,
            minWidth: element.getBoundingClientRect().width,
            active: Math.max(
                0,
                choices.findIndex((option) => option.value === current)
            ),
            items: choices.map((option) => ({
                label: option.label,
                font: option.font,
                icon: option.icon,
                hint: option.hint,
                checked: option.value === current,
                run: () => option.value !== current && onChange?.(option.value),
            })),
            onClose: () => {
                element.setAttribute('aria-expanded', 'false');
                shown = null;
            },
        });
    };
    element.addEventListener('click', () => (shown ? shown.close() : open()));
    element.addEventListener('keydown', (event) => {
        if (shown || ![' ', 'Enter', 'ArrowDown', 'ArrowUp'].includes(event.key)) return;
        event.preventDefault();
        open();
    });
    set(current);
    return { element, set, setOptions };
}

// The menu of a row of `area`, opened by the context click, or by the ContextMenu key or Shift+F10 on the row
// with the focus. The row it is about is marked while it is open.
function contextMenu(area, { rowAt, items, keyRow = () => rowAt(area.ownerDocument.activeElement) }) {
    let shown = null;
    const show = (row, where) => {
        if (shown?.isOpen()) {
            shown.close();
            return true;
        }
        const list = items(row);
        if (!list?.length) return false;
        row?.setAttribute('data-deckit-target', '');
        shown = popMenu({ items: list, ...where, onClose: () => row?.removeAttribute('data-deckit-target') });
        return true;
    };
    const onContext = (event) => {
        if (!show(rowAt(event.target), { point: { x: event.clientX, y: event.clientY } })) return;
        event.preventDefault();
        event.stopPropagation();
    };
    const onKey = (event) => {
        if (event.key !== 'ContextMenu' && !(event.key === 'F10' && event.shiftKey)) return;
        const row = keyRow();
        const box = area.getBoundingClientRect();
        if (!show(row, row ? { anchor: row } : { point: { x: box.left + 12, y: box.top + 12 } })) return;
        event.preventDefault();
        event.stopPropagation();
    };
    area.addEventListener('contextmenu', onContext);
    area.addEventListener('keydown', onKey);
    return () => {
        area.removeEventListener('contextmenu', onContext);
        area.removeEventListener('keydown', onKey);
    };
}

// A bar over what its caller acts on: `show(rect)` puts it centred above the rect, or below when only that fits, in
// the document `over` is in as it shows, the element whose text it acts on (the page's own unless given). A press on
// it never takes the focus from the text it acts on.
function floatingToolbar({ over = null } = {}) {
    const element = tag('div', 'deckit-menu deckit-toolbar');
    element.style.zIndex = String(PLACE.Z.float);
    element.addEventListener('mousedown', (event) => event.preventDefault());
    return {
        element,
        show: (rect) => {
            const body = (over?.ownerDocument ?? document).body;
            if (element.parentNode !== body) body.append(element);
            element.style.display = 'flex';
            PLACE.place(element, { rect, gap: 8, align: 'center', prefer: 'top' });
        },
        hide: () => (element.style.display = 'none'),
    };
}

// Candidates under a text its caller edits: the caller moves through them with its own keys. In the document `over`
// is in, the element holding that text (the page's own unless given), only while open: left in it, it would keep alive
// whatever its rows hold. With `layer` it lies on a layer of its own instead, over the page's web pages too. The first
// candidate is active as they show, or with `picksFirst` false none is until the caller moves; `pick()` says whether
// it took one.
function autocomplete({ onPick, over = null, layer = false, picksFirst = true }) {
    const box = tag('div', 'deckit-menu');
    Object.assign(box.style, { minWidth: '220px', zIndex: String(PLACE.Z.float) });
    box.addEventListener('mousedown', (event) => event.preventDefault());
    let items = [];
    let open = false;
    const list = LISTBOX.listbox(box, { onPick: (index) => pick(index) });
    const place = (rect) => open && rect && PLACE.place(box, { rect, gap: 6, fit: true });
    const close = () => {
        open = false;
        items = [];
        list.set([]);
        box.replaceChildren();
        box.remove();
    };
    const pick = (index = list.active()) => {
        const item = items[index];
        if (!item) return false;
        close();
        onPick(item);
        return true;
    };
    const show = (next, rect) => {
        items = next;
        const icons = items.some((item) => item.icon);
        box.toggleAttribute('data-icons', icons);
        const rows = items.map((item) => rowOf(item, false, icons));
        box.replaceChildren(...rows);
        list.set(
            rows.map((row) => ({ element: row, disabled: false })),
            { active: picksFirst ? Math.max(0, list.active()) : -1 }
        );
        open = true;
        const body = (over?.ownerDocument ?? document).body;
        if (layer && !box.isConnected) LAYER.add(box);
        else if (!layer && box.parentNode !== body) body.append(box);
        place(rect);
    };
    return { show, place, move: (by) => list.move(by), pick: () => pick(), close, isOpen: () => open };
}

// A menu on the overlay. `beside` is the row a submenu opens from; `done` runs when an item is taken anywhere in
// it, to close the menus it hangs from.
function popMenu({ items, anchor = null, point = null, beside = null, active = -1, minWidth = 0, onClose, done }) {
    const box = tag('div', 'deckit-menu');
    box.setAttribute('role', 'menu');
    box.dataset.deckitGlass = 'menu';
    box.style.minWidth = Math.max(minWidth, WIDTH_MIN) + 'px';
    const shown = withoutStraySeparators(items);
    const ticks = shown.some((item) => item !== '-' && typeof item.checked === 'boolean');
    // One label column: when any row has an icon, a row without one keeps its room.
    const icons = shown.some((item) => item !== '-' && item.icon);
    box.toggleAttribute('data-icons', icons);
    const options = [];
    for (const item of shown) {
        if (item === '-') {
            box.append(tag('div', 'deckit-menu-separator'));
            continue;
        }
        const row = rowOf(item, ticks, icons);
        options.push({ element: row, disabled: !!item.disabled, item });
        box.append(row);
    }
    let open = true;
    let submenu = null; // { index, menu }
    let timer = 0;
    let stopFaces = () => {};
    let resized = null;
    const closeSubmenu = () => {
        clearTimeout(timer);
        const closing = submenu;
        submenu = null;
        closing?.menu.close();
    };
    const openSubmenu = (index, keyboard) => {
        clearTimeout(timer);
        if (submenu?.index === index) return;
        closeSubmenu();
        const { item, element: row } = options[index];
        if (!item.items || item.disabled) return;
        const child = popMenu({
            items: item.items,
            beside: row,
            active: keyboard ? 0 : -1,
            done: () => {
                close();
                done?.();
            },
            onClose: () => {
                if (submenu?.menu === child) submenu = null;
            },
        });
        submenu = { index, menu: child };
        // Reaching the submenu keeps it: crossing a row on the way there set it to close.
        child.element.addEventListener('mouseenter', () => clearTimeout(timer));
    };
    const close = () => {
        if (!open) return;
        open = false;
        closeSubmenu();
        stopFaces();
        resized?.disconnect();
        presented.close();
        onClose?.();
    };
    const take = (index, keyboard) => {
        const { item } = options[index];
        if (item.items) return openSubmenu(index, keyboard);
        close();
        done?.();
        item.run?.();
    };
    const list = LISTBOX.listbox(box, {
        onPick: (index, { keyboard }) => take(index, keyboard),
        onActivate: (index, { pointer }) => {
            if (!pointer) return;
            clearTimeout(timer);
            if (options[index].item.items) timer = setTimeout(() => openSubmenu(index, false), SUBMENU_OPEN_MS);
            else if (submenu) timer = setTimeout(closeSubmenu, SUBMENU_CLOSE_MS);
        },
    });
    const onKey = (event) => {
        const index = list.active();
        if (event.key === 'ArrowDown') list.move(1);
        else if (event.key === 'ArrowUp') list.move(-1);
        else if (event.key === 'ArrowRight' && options[index]?.item.items) openSubmenu(index, true);
        else if (event.key === 'ArrowLeft' && beside) close();
        else if ((event.key === 'Enter' || event.key === ' ') && index >= 0) take(index, true);
        else if (event.key === 'Tab') close();
        else return false;
        return true;
    };
    const presented = PRESENTATION.present({
        element: box,
        anchor,
        point,
        beside,
        fit: true,
        transient: true,
        onKey,
        onDismiss: close,
    });
    list.set(options, { active: options[active]?.disabled ? -1 : active });
    options[active]?.element.scrollIntoView({ block: 'nearest' });
    // A menu that grows once placed is placed again, so it stays clear of the edges: as its rows wear their faces, at
    // once, since an overlay off the screen draws no frame until it is shown, and on any other growth in a frame of
    // its own, as a place that changes its size again is not one more turn of the same observation.
    let placedWidth = box.offsetWidth;
    stopFaces = wearFaces(box, options, () => {
        if (!open || box.offsetWidth === placedWidth) return;
        presented.place();
        placedWidth = box.offsetWidth;
    });
    const view = box.ownerDocument.defaultView;
    resized = new view.ResizeObserver(() => view.requestAnimationFrame(() => open && presented.place()));
    resized.observe(box);
    return { element: box, close, isOpen: () => open };
}

// Each row of `options` whose item has a `font` wears it as it nears the menu's view, and the others a few at a time
// after: a face is read in as it is first drawn, and many at once hold the page up. `worn()` hears each turn of it.
// Answers its stop.
function wearFaces(box, options, worn) {
    const unworn = new Map(); // row -> [its label, the face it wears]
    for (const { element, item } of options) {
        if (item.font) unworn.set(element, [element.querySelector('.deckit-menu-label'), item.font]);
    }
    if (!unworn.size) return () => {};
    const wear = (row) => {
        const [label, font] = unworn.get(row);
        label.style.fontFamily = font;
        unworn.delete(row);
        seen.unobserve(row);
    };
    const seen = new box.ownerDocument.defaultView.IntersectionObserver(
        (entries) => {
            for (const { target, isIntersecting } of entries) if (isIntersecting && unworn.has(target)) wear(target);
            worn();
        },
        { root: box, rootMargin: '120px 0px' }
    );
    for (const row of unworn.keys()) seen.observe(row);
    let timer = setTimeout(function warm() {
        for (const row of [...unworn.keys()].slice(0, FACES_PER_TURN)) wear(row);
        worn();
        timer = unworn.size ? setTimeout(warm, TURN_MS) : 0;
    }, TURN_MS);
    return () => {
        seen.disconnect();
        clearTimeout(timer);
    };
}

function rowOf(item, ticks, icons) {
    const row = tag('div', 'deckit-menu-row');
    row.setAttribute('role', ticks ? 'menuitemcheckbox' : 'menuitem');
    if (ticks) {
        row.dataset.ticks = '';
        row.setAttribute('aria-checked', String(!!item.checked));
        const tick = tag('span', 'deckit-menu-tick');
        tick.innerHTML = ICON.icon('check', { size: 13 });
        row.append(tick);
    }
    if (item.disabled) row.setAttribute('aria-disabled', 'true');
    if (icons) {
        const glyph = tag('span', 'deckit-menu-icon');
        if (item.icon instanceof Element) glyph.append(item.icon);
        else if (item.icon) glyph.innerHTML = iconMarkup(item.icon);
        row.append(glyph);
    }
    const label = tag('span', 'deckit-menu-label');
    label.textContent = item.label;
    row.append(label);
    if (item.items) {
        const more = tag('span', 'deckit-menu-more');
        more.innerHTML = ICON.icon('chevronRight', { size: 13 });
        row.append(more);
    } else if (item.hint) {
        const hint = tag('span', 'deckit-menu-hint');
        hint.textContent = item.hint;
        row.append(hint);
    }
    return row;
}

// A separator at either end, or next to another, is not drawn.
function withoutStraySeparators(items) {
    const kept = [];
    for (const item of items) {
        if (item === '-' && (!kept.length || kept.at(-1) === '-')) continue;
        kept.push(item);
    }
    if (kept.at(-1) === '-') kept.pop();
    return kept;
}

// An item's icon: SVG markup as given, or the name of one of the kit's.
function iconMarkup(icon) {
    return /^\s*<svg/.test(icon) ? icon : ICON.icon(icon, { size: 14 });
}

function tag(name, className) {
    const made = document.createElement(name);
    made.className = className;
    return made;
}

export { STYLE, make };
