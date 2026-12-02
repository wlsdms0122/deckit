const MODEL = require('./model/map.js');

// The spaces on screen, while the mod is attached: the name of the space the shown seat is in, told to the status bar
// through `onItem`, and the map, a view under the mod's item that `toggle()` opens or puts away. The map is the spaces
// in their order, each a miniature of its desktop in its background, each window an outline at its frame holding its
// app's icon, a dot in the colour of each seat in it, and its name under it, the space the shown seat is in marked;
// then a cell that adds a space. A press on a miniature goes there and puts the map away; a window's outline dragged
// onto another miniature moves the window there; a context press on a space opens its menu: Rename, Background, Move
// Left, Move Right and Remove. The map holds the keyboard of the one who opened it: the arrows move along the cells,
// Return presses the one they are on, Shift-F10 or the menu key opens its menu, and the shell puts the map away at
// Escape and at a press outside it. It is read anew as the spaces or the seats change.
// The item of the status bar the map stands under: the mod's own, which the bar names by the mod's id.
const ANCHOR = Object.freeze({ mod: 'status-bar', id: 'spaces' });
// What a window's outline is carried as.
const KIND = 'spaces/window';

const STYLE = `
    .spaces {
        display: flex;
        flex-wrap: wrap;
        align-content: flex-start;
        gap: ${MODEL.GAP}px;
        box-sizing: border-box;
        height: 100%;
        padding: ${MODEL.PADDING}px;
        color: var(--deckit-text);
        font: var(--deckit-type-small);
    }
    .spaces-cell {
        display: flex;
        flex-direction: column;
        width: ${MODEL.MINI.width}px;
        cursor: default;
    }
    /* A miniature is the desktop drawn small: its background, or the shell's own, edged by a hairline. */
    .spaces-mini {
        position: relative;
        width: ${MODEL.MINI.width}px;
        height: ${MODEL.MINI.height}px;
        overflow: hidden;
        border-radius: var(--deckit-radius-medium);
        background: var(--spaces-background);
        transition: box-shadow var(--deckit-press-fade) var(--deckit-press-curve);
    }
    /* The cell the pointer or the keys are on is ringed a step of fill out from its miniature, pressed a step deeper;
       the one here is ringed inside in the accent, over the windows in it. The one a menu or a drop is for is marked
       on its miniature, as the kit marks a target. */
    .spaces-cell { --spaces-ring: inset 0 0 0 1px var(--deckit-divider); --spaces-wash: 0 0 0 transparent; }
    .spaces-cell[data-here] { --spaces-ring: inset 0 0 0 2px var(--deckit-accent); }
    .spaces-cell[data-active] { --spaces-wash: 0 0 0 3px var(--deckit-hover); }
    .spaces-cell:active { --spaces-wash: 0 0 0 3px var(--deckit-pressed); }
    .spaces-cell[data-space] .spaces-mini { box-shadow: var(--spaces-wash); }
    .spaces-cell[data-space] .spaces-mini::after {
        content: '';
        position: absolute;
        inset: 0;
        border-radius: inherit;
        box-shadow: var(--spaces-ring);
        pointer-events: none;
    }
    .spaces-cell[data-deckit-target] { outline: none; }
    .spaces-cell[data-deckit-target] .spaces-mini { outline: 2px solid var(--deckit-target); outline-offset: -2px; }
    .spaces-window {
        position: absolute;
        display: flex;
        align-items: center;
        justify-content: center;
        box-sizing: border-box;
        overflow: hidden;
        border: 1px solid var(--deckit-tertiary);
        border-radius: var(--deckit-radius-small);
        background: color-mix(in srgb, var(--deckit-elevated) 72%, transparent);
    }
    .spaces-seats { position: absolute; right: 6px; bottom: 6px; display: flex; gap: 3px; }
    .spaces-seat {
        width: 8px;
        height: 8px;
        border-radius: var(--deckit-radius-round);
        background: var(--spaces-seat);
        box-shadow: 0 0 0 1.5px var(--deckit-background);
    }
    .spaces-name {
        flex: 0 0 auto;
        height: ${MODEL.NAME}px;
        overflow: hidden;
        line-height: ${MODEL.NAME}px;
        text-align: center;
        text-overflow: ellipsis;
        white-space: nowrap;
    }
    .spaces-cell[data-here] .spaces-name { font-weight: 600; }
    .spaces-add .spaces-mini {
        display: flex;
        align-items: center;
        justify-content: center;
        background: none;
        box-shadow: none;
        outline: 1.5px dashed var(--deckit-tertiary);
        outline-offset: -1.5px;
        color: var(--deckit-muted);
    }
    .spaces-add[data-active] .spaces-mini { background: var(--deckit-hover); }
    .spaces-add:active .spaces-mini { background: var(--deckit-pressed); }
    .spaces-add .spaces-name { color: var(--deckit-muted); }
`;
// The shell's own background, under a space whose background is null.
const OWN = 'color-mix(in srgb, var(--deckit-background) var(--deckit-glass), transparent)';

function map(shell, { onItem }) {
    // MARK: - Property
    const { ui } = shell;
    let now = { spaces: [], seats: [], size: { width: 1, height: 1 } }; // as last read
    let cells = []; // the cells drawn, in order
    let reads = 0; // the reads begun, so an answer a later one overtook is dropped
    let panel = null; // the map's view, while it stands
    let apps = new Map(); // an app mod's id -> { name, icon }
    const cellsList = ui.list({ key: ({ key }) => key, create, update: fill, animated: true });
    const content = cellsList.element;
    content.classList.add('spaces');
    content.setAttribute('aria-label', 'Spaces');
    // A cell is pressed as the press is let go, by its click, so a press can still become a drag.
    const choice = ui.listbox(content, { onPick: () => {} });
    const spaceAt = (target) => target?.closest?.('.spaces-cell[data-space]') ?? null;

    // MARK: - Initializer
    ui.addStyle(STYLE);
    const offs = [
        shell.spaces.onChange(read),
        shell.seats.onChange(read),
        ui.contextMenu(content, { rowAt: spaceAt, items: (cell) => (cell ? menuOf(cell.dataset.space) : []) }),
        ui.dragSource(content, { itemAt: (target) => target?.closest?.('.spaces-window') ?? null, describe: carried }),
        ui.dropTarget(content, { kind: KIND, placeAt, onDrop: (payload, place) => moved(payload, place) }),
    ];
    content.ownerDocument.addEventListener('keydown', keyed);
    read();

    // MARK: - Public
    // The map opened for the one who asked, or put away where it stands.
    function toggle() {
        if (panel) return panel.toggle();
        const opened = shell.windows.open({
            name: 'map',
            content,
            level: 'panel',
            anchor: ANCHOR,
            ...MODEL.sizeOf(cells.length),
            didClose: () => panel === opened && (panel = null),
        });
        panel = opened;
        const here = cells.findIndex((cell) => cell.here);
        choice.activate(Math.max(0, here));
    }

    function end() {
        for (const off of offs) off();
        content.ownerDocument.removeEventListener('keydown', keyed);
        panel?.close();
        panel = null;
    }

    // MARK: - Private
    // The spaces, the seats and the apps, whose names and icons the windows show, read anew.
    async function read() {
        const turn = ++reads;
        try {
            const [spaces, size, seats, mods] = await Promise.all([
                shell.spaces.list(),
                shell.spaces.size(),
                shell.seats.list(),
                shell.mods.list(),
            ]);
            if (turn !== reads) return;
            apps = new Map(mods.map(({ id, name, icon }) => [id, { name, icon }]));
            now = { spaces, seats, size };
            draw();
        } catch (error) {
            console.error('[spaces] the spaces are not read', error);
        }
    }

    function draw() {
        onItem(MODEL.itemOf(now.spaces, now.seats));
        cells = MODEL.cellsOf(now.spaces, now.seats, now.size);
        cellsList.set(cells);
        choice.set(
            cells.map(({ key }) => ({ element: cellsList.elementOf(key), disabled: false })),
            { active: Math.min(Math.max(0, choice.active()), cells.length - 1) }
        );
        const { width, height } = MODEL.sizeOf(cells.length);
        panel?.resize(width, height);
    }

    function keyed(event) {
        if (event.defaultPrevented || event.metaKey || event.ctrlKey || event.altKey) return;
        const at = choice.active();
        const to = event.shiftKey ? null : MODEL.steppedOf(at, cells.length, event.key);
        const menuKey = event.key === 'ContextMenu' || (event.key === 'F10' && event.shiftKey);
        if (to !== null) choice.activate(to);
        else if (event.key === 'Enter' && !event.shiftKey && cells[at]) press(cells[at]);
        else if (menuKey && cells[at]?.id) menuAt(cells[at]);
        else return;
        event.preventDefault();
    }

    // The menu of a space opened by the keys, under its cell.
    function menuAt(cell) {
        const made = cellsList.elementOf(cell.key);
        made.setAttribute('data-deckit-target', '');
        ui.menu({ items: menuOf(cell.id), anchor: made, onClose: () => made.removeAttribute('data-deckit-target') });
    }

    // The menu of the space `id`: rename it in place, give it a background, move it a step, or remove it where it is
    // not the only one.
    function menuOf(id) {
        const { spaces } = now;
        const space = spaces.find((each) => each.id === id);
        if (!space) return [];
        const order = (step) => MODEL.movedOf(spaces, id, step);
        const background = (label, value) => ({
            label,
            checked: space.background === value,
            run: () => acted(shell.spaces.setBackground(id, value)),
        });
        const colours = MODEL.COLOURS.map((name) =>
            background(name[0].toUpperCase() + name.slice(1), MODEL.backgroundOf(name))
        );
        return [
            { label: 'Rename…', run: () => rename(id) },
            { label: 'Background', items: [background('None', null), '-', ...colours] },
            '-',
            { label: 'Move Left', disabled: !order(-1), run: () => acted(shell.spaces.reorder(order(-1))) },
            { label: 'Move Right', disabled: !order(1), run: () => acted(shell.spaces.reorder(order(1))) },
            ...(spaces.length > 1 ? ['-', { label: 'Remove', run: () => acted(shell.spaces.remove(id)) }] : []),
        ];
    }

    // The space's name edited in place, under its miniature.
    function rename(id) {
        const label = cellsList.elementOf(`space ${id}`)?.querySelector('.spaces-name');
        if (!label) return;
        ui.inlineEdit(label, { onCommit: (text) => acted(shell.spaces.rename(id, text)) });
    }

    // A window's outline is carried as the window, named by its app.
    function carried(outline) {
        const app = apps.get(outline.dataset.mod);
        return {
            kind: KIND,
            payload: { window: Number(outline.dataset.window), space: spaceAt(outline).dataset.space },
            text: app?.name ?? outline.dataset.mod,
            icon: ui.icon('window'),
        };
    }

    // A window lands on a space's miniature, and stays where it is on its own space's.
    function placeAt(element, { space }) {
        const cell = spaceAt(element);
        if (!cell) return null;
        return {
            mark: cell.querySelector('.spaces-mini'),
            stays: cell.dataset.space === space,
            to: cell.dataset.space,
        };
    }

    function moved({ window }, { to }) {
        acted(shell.spaces.moveWindow(window, to));
    }

    // A press on a space goes there and puts the map away; one on the last cell adds a space.
    function press(cell) {
        if (cell.key === MODEL.ADD) return acted(shell.spaces.add(MODEL.nameOf(now.spaces)));
        panel?.close();
        acted(shell.spaces.go(cell.id));
    }

    function create(cell) {
        const made = ui.element('div', { className: 'spaces-cell' });
        made.setAttribute('role', 'option');
        made.addEventListener('click', () => {
            const shown = cells.find(({ key }) => key === cell.key);
            if (shown) press(shown);
        });
        fill(made, cell);
        return made;
    }

    // A cell holds what it shows: its miniature and its name, or the plus that adds one.
    function fill(made, cell) {
        if (cell.key === MODEL.ADD) {
            made.classList.add('spaces-add');
            made.setAttribute('aria-label', 'New Space');
            const plus = ui.element('div', { className: 'spaces-mini' });
            plus.innerHTML = ui.icon('plus', { size: 20 });
            made.replaceChildren(plus, ui.element('div', { className: 'spaces-name', text: 'New Space' }));
            return;
        }
        const count = cell.outlines.length;
        const windows = count === 1 ? '1 window' : `${count} windows`;
        made.setAttribute('aria-label', [cell.name, cell.here && 'here', windows].filter(Boolean).join(', '));
        made.toggleAttribute('data-here', cell.here);
        made.dataset.space = cell.id;
        const mini = ui.element('div', { className: 'spaces-mini' });
        mini.style.setProperty('--spaces-background', cell.background ?? OWN);
        mini.append(...cell.outlines.map(outline));
        if (cell.seats.length) {
            const dots = ui.element('div', { className: 'spaces-seats' });
            for (const colour of cell.seats) {
                const dot = ui.element('span', { className: 'spaces-seat' });
                dot.style.setProperty('--spaces-seat', `var(--deckit-seat-${colour})`);
                dots.append(dot);
            }
            mini.append(dots);
        }
        made.replaceChildren(mini, ui.element('div', { className: 'spaces-name', text: cell.name }));
    }

    // A window as an outline at its frame, its app's icon in it.
    function outline({ id, mod, x, y, width, height }) {
        const made = ui.element('div', { className: 'spaces-window' });
        made.dataset.window = String(id);
        made.dataset.mod = mod;
        made.setAttribute('aria-label', apps.get(mod)?.name ?? mod);
        Object.assign(made.style, { left: `${x}px`, top: `${y}px`, width: `${width}px`, height: `${height}px` });
        if (width >= 20 && height >= 20) made.append(ui.appIcon(apps.get(mod)?.icon ?? '', { size: 'small', alt: '' }));
        return made;
    }

    function acted(done) {
        done.catch((error) => console.error('[spaces] not done', error));
    }

    return Object.freeze({ toggle, end });
}

module.exports = { map };
