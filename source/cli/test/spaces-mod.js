// The Spaces mod (mods/spaces). Its model (src/map/model/map.js): the space the shown seat is in, the item, the
// outlines of a miniature, the cells of the map and its size, a new space's name and the keys' steps. Then the mod
// itself over stand-ins for the handles, the kit and the document: its item names the space as the spaces change, its
// command opens the map under its item and toggles it, a press on a miniature goes there and puts the map away, the
// last cell adds a space, the keys move along the cells, a space's menu renames, colours, orders and removes it, and
// a window's outline dropped on another miniature moves it there. Exits 1 with a line for each check that failed.
const path = require('path');

const MODS = path.join(__dirname, '..', '..', 'deckit', 'mods');
const MODEL = require(path.join(MODS, 'spaces', 'src', 'map', 'model', 'map.js'));
const Spaces = require(path.join(MODS, 'spaces', 'src', 'main.js'));

const failures = [];
let count = 0;
function check(name, passed, detail) {
    count += 1;
    if (!passed) failures.push(`FAIL ${name}: ${JSON.stringify(detail)}`);
}
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const seat = (id, colour, more = {}) => ({ id, name: id, colour, idle: false, following: false, ...more });
const frame = (x, y, width, height) => ({ x, y, width, height });
const space = (id, name, more = {}) => ({ id, name, background: null, seats: [], windows: [], ...more });

function modelChecks() {
    const seats = [seat('a', 'blue'), seat('b', 'green')];
    const spaces = [
        space('1', 'Desktop', { seats: ['b'], windows: [{ id: 3, mod: 'editor', frame: frame(0, 0, 640, 400) }] }),
        space('2', 'Work', { seats: ['a'], background: 'red' }),
    ];
    check(
        'the shown seat is the one followed, else the first; here is its space, or the first where none is known',
        MODEL.hereOf(spaces, seats) === '2' &&
            MODEL.hereOf(spaces, [seats[0], seat('b', 'green', { following: true })]) === '1' &&
            MODEL.hereOf(spaces, []) === '1' &&
            MODEL.hereOf([], seats) === null,
        [MODEL.hereOf(spaces, seats)]
    );
    const long = [space('1', 'A'.repeat(30), { seats: ['a'] })];
    check(
        'the item says the name of the space here, cut to what a label holds',
        same(MODEL.itemOf(spaces, seats), { label: 'Work', count: null, tone: 'plain' }) &&
            MODEL.itemOf(long, seats).label === 'A'.repeat(23) + '…' &&
            MODEL.itemOf(long, seats).label.length === MODEL.LETTERS,
        [MODEL.itemOf(spaces, seats), MODEL.itemOf(long, seats)]
    );
    const wide = [space('1', 'One', { windows: [{ id: 1, mod: 'm', frame: frame(1600, 0, 960, 800) }] })];
    check(
        'the desktop holds every window and is no smaller than the least; outlines scale by one factor, centred',
        same(MODEL.desktopOf(spaces), MODEL.DESKTOP) &&
            same(MODEL.desktopOf(wide), { width: 2560, height: 800 }) &&
            same(MODEL.outlinesOf(spaces[0], MODEL.DESKTOP), [
                { id: 3, mod: 'editor', x: 0, y: 0, width: 72, height: 45 },
            ]) &&
            same(MODEL.outlinesOf(wide[0], MODEL.desktopOf(wide)), [
                { id: 1, mod: 'm', x: 90, y: 23, width: 54, height: 45 },
            ]) &&
            MODEL.outlinesOf(space('1', '', { windows: [{ id: 1, mod: 'm', frame: frame(0, 0, 8, 8) }] }), {
                width: 1280,
                height: 800,
            })[0].width === MODEL.LEAST,
        [MODEL.outlinesOf(wide[0], MODEL.desktopOf(wide))]
    );
    const cells = MODEL.cellsOf(spaces, [...seats, seat('c', 'pink')]);
    check(
        "the cells are every space with its seats' colours and whether it is here, then the one that adds",
        same(
            cells.map(({ key, here, seats: dots, background }) => [key, here, dots, background]),
            [
                ['space 1', false, ['green'], null],
                ['space 2', true, ['blue'], 'red'],
                ['add', undefined, undefined, undefined],
            ]
        ) && cells[0].outlines.length === 1,
        cells
    );
    const { MINI, NAME, GAP, PADDING } = MODEL;
    check(
        'the map lays three cells to a row, as large as its rows and no wider than a view is',
        same(MODEL.sizeOf(2), {
            width: 2 * PADDING + 2 * MINI.width + GAP,
            height: 2 * PADDING + MINI.height + NAME,
        }) &&
            same(MODEL.sizeOf(4), {
                width: 2 * PADDING + 3 * MINI.width + 2 * GAP,
                height: 2 * PADDING + 2 * (MINI.height + NAME) + GAP,
            }) &&
            MODEL.sizeOf(3).width <= 480,
        [MODEL.sizeOf(2), MODEL.sizeOf(4)]
    );
    check(
        'a new space is "Space n", n the first from one past the count that no space is named',
        MODEL.nameOf(spaces) === 'Space 3' && MODEL.nameOf([...spaces, space('3', 'Space 3')]) === 'Space 4',
        MODEL.nameOf(spaces)
    );
    check(
        'the arrows step along a row and across rows, and stay at an end',
        MODEL.steppedOf(0, 5, 'ArrowRight') === 1 &&
            MODEL.steppedOf(0, 5, 'ArrowLeft') === 0 &&
            MODEL.steppedOf(1, 5, 'ArrowDown') === 4 &&
            MODEL.steppedOf(2, 5, 'ArrowDown') === 2 &&
            MODEL.steppedOf(4, 5, 'ArrowUp') === 1 &&
            MODEL.steppedOf(0, 5, 'Enter') === null,
        [MODEL.steppedOf(1, 5, 'ArrowDown')]
    );
}

// An element as the map uses one.
function made(tag, { className = '', text = '' } = {}) {
    const listeners = {};
    const one = {
        tag,
        className,
        textContent: text,
        innerHTML: '',
        dataset: {},
        attributes: {},
        style: { setProperty: (name, value) => (one.style[name] = value) },
        children: [],
        classList: { add: (name) => (one.className = `${one.className} ${name}`.trim()) },
        setAttribute: (name, value) => (one.attributes[name] = String(value)),
        toggleAttribute: (name, on) => (on ? (one.attributes[name] = '') : delete one.attributes[name]),
        append: (...children) => children.forEach((child) => one.children.push(Object.assign(child, { parent: one }))),
        replaceChildren: (...children) => {
            one.children = [];
            one.append(...children);
        },
        // The selectors the map asks: a class, and a data attribute it has.
        matches: (selector) => {
            const [, name, data] = selector.match(/^\.([\w-]+)(?:\[data-([\w-]+)\])?$/);
            return one.className.split(' ').includes(name) && (!data || data in one.dataset);
        },
        closest: (selector) => (one.matches(selector) ? one : (one.parent?.closest?.(selector) ?? null)),
        querySelector: (selector) => {
            for (const child of one.children) {
                const found = child.matches?.(selector) ? child : child.querySelector?.(selector);
                if (found) return found;
            }
            return null;
        },
        addEventListener: (type, listener) => (listeners[type] ??= []).push(listener),
        fire: (type, event = {}) => (listeners[type] ?? []).forEach((listener) => listener(event)),
    };
    return one;
}

// The handles: the spaces and seats as the test sets them, each call the mod made, the bar's exports, the windows.
function world() {
    const state = {
        seats: [seat('a', 'blue')],
        spaces: [
            space('1', 'Desktop', { seats: ['a'], windows: [{ id: 2, mod: 'editor', frame: frame(0, 0, 640, 400) }] }),
        ],
    };
    const calls = { set: [], removed: 0, opened: [], toggled: 0, closed: 0, resized: [], go: [], add: [], acts: [] };
    const heard = { changes: [], connect: null, exports: null, keydown: null, menu: null, drag: null, drop: null };
    const document = { addEventListener: (type, listener) => (heard[type] = listener), removeEventListener() {} };
    let active = -1;
    const ui = {
        element: made,
        addStyle: () => {},
        icon: (name) => `<svg data-icon="${name}"></svg>`,
        appIcon: (icon) => made('img', { className: `icon ${icon}` }),
        list: ({ key, create, update }) => {
            const list = made('div', { className: 'deckit-list' });
            list.ownerDocument = document;
            const kept = new Map();
            return {
                element: list,
                elementOf: (id) => kept.get(id),
                set: (items) => {
                    for (const item of items)
                        if (kept.has(key(item))) update(kept.get(key(item)), item);
                        else kept.set(key(item), create(item));
                    list.children = items.map((item) => kept.get(key(item)));
                },
            };
        },
        contextMenu: (area, given) => (heard.menu = given) && (() => {}),
        dragSource: (area, given) => (heard.drag = given) && (() => {}),
        dropTarget: (area, given) => (heard.drop = given) && (() => {}),
        inlineEdit: (label, { onCommit }) => onCommit(`${label.textContent} Two`),
        listbox: () => ({
            set: (options, { active: wanted }) => (active = wanted),
            activate: (index) => (active = index),
            active: () => active,
        }),
    };
    const listened = [];
    const answer = async () => state.spaces.map((each) => ({ ...each }));
    const shell = {
        ui,
        seats: {
            list: async () => state.seats.map((each) => ({ ...each })),
            onChange: (l) => listened.push(l) && (() => {}),
        },
        spaces: {
            list: answer,
            onChange: (listener) => listened.push(listener) && (() => {}),
            go: async (id) => calls.go.push(id) && answer(),
            add: async (name) => calls.add.push(name) && answer(),
            ...Object.fromEntries(
                ['rename', 'setBackground', 'reorder', 'remove', 'moveWindow'].map((name) => [
                    name,
                    async (...args) => calls.acts.push([name, ...args]) && answer(),
                ])
            ),
        },
        mods: { list: async () => [{ id: 'editor', name: 'Editor', icon: 'icon-of-editor' }] },
        windows: {
            open: (options) => {
                calls.opened.push(options);
                return {
                    toggle: () => (calls.toggled += 1),
                    close: () => {
                        calls.closed += 1;
                        options.didClose?.();
                    },
                    resize: (width, height) => calls.resized.push({ width, height }),
                };
            },
        },
    };
    const deckit = {
        exports: { register: (given) => (heard.exports = given) },
        dependencies: { onConnect: (named, listener) => (heard.connect = { named, listener }) },
    };
    const bar = {
        set: async (item) => void calls.set.push(item),
        remove: async () => void (calls.removed += 1),
    };
    const change = async (next) => {
        Object.assign(state, next);
        for (const listener of listened) listener();
        await settled();
    };
    return { state, calls, heard, shell, deckit, bar, change, active: () => active };
}

const settled = () => new Promise((resolve) => setImmediate(resolve));

async function modChecks() {
    const { calls, heard, shell, deckit, bar, change, active } = world();
    const mod = new Spaces();
    mod.start(deckit);
    heard.connect.listener(bar);
    mod.attach(shell, deckit);
    await settled();
    await settled();
    check(
        'the mod asks the status bar for its items and labels its item with the space here',
        heard.connect.named === 'status-bar/items' &&
            same(calls.set, [{ label: 'Desktop', count: null, tone: 'plain' }]),
        calls.set
    );
    await change({
        seats: [seat('a', 'blue'), seat('b', 'green')],
        spaces: [
            space('1', 'Desktop', { seats: ['b'], windows: [{ id: 2, mod: 'editor', frame: frame(0, 0, 640, 400) }] }),
            space('2', 'Work', { seats: ['a'] }),
        ],
    });
    check('as the seat goes to another space the item names it', calls.set.at(-1).label === 'Work', calls.set);
    const run = heard.exports.connect().runCommand;
    await run('toggle');
    const opened = calls.opened[0];
    await run('toggle');
    const refused = await run('other').then(
        () => null,
        (error) => error.message
    );
    check(
        'its command opens the map under its item, as large as its cells, on the space here, then toggles it',
        calls.opened.length === 1 &&
            opened.level === 'panel' &&
            same(opened.anchor, { mod: 'status-bar', id: 'spaces' }) &&
            opened.width === MODEL.sizeOf(3).width &&
            opened.height === MODEL.sizeOf(3).height &&
            active() === 1 &&
            calls.toggled === 1 &&
            refused === 'Spaces has no command other',
        [opened.width, opened.height, active(), calls.toggled, refused]
    );
    const cells = () => opened.content.children;
    const [first, second, add] = cells();
    const mini = first.children[0];
    const outline = mini.children[0];
    check(
        "each cell is an option named by its space, its miniature in its background with its windows and seats' dots",
        first.attributes.role === 'option' &&
            first.attributes['aria-label'] === 'Desktop, 1 window' &&
            second.attributes['aria-label'] === 'Work, here, 0 windows' &&
            'data-here' in second.attributes &&
            !('data-here' in first.attributes) &&
            outline.dataset.window === '2' &&
            same([outline.style.left, outline.style.width, outline.style.height], ['0px', '72px', '45px']) &&
            outline.children[0].className === 'icon icon-of-editor' &&
            mini.children[1].children[0].style['--spaces-seat'] === 'var(--deckit-seat-green)' &&
            first.children[1].textContent === 'Desktop' &&
            add.attributes['aria-label'] === 'New Space',
        [first.attributes, second.attributes, outline.style]
    );
    first.fire('click');
    await settled();
    check('a press on a miniature goes there and puts the map away', same(calls.go, ['1']) && calls.closed === 1, [
        calls.go,
        calls.closed,
    ]);
    await run('toggle');
    const reopened = calls.opened[1];
    const key = (name) => {
        let taken = false;
        heard.keydown({ key: name, preventDefault: () => (taken = true) });
        return taken;
    };
    const moves = [key('ArrowRight'), active(), key('ArrowRight'), active(), key('ArrowRight'), active()];
    const entered = key('Enter');
    await settled();
    add.fire('click');
    await settled();
    check(
        'the arrows move along the cells, and Return or a press on the last cell adds a space',
        calls.opened.length === 2 &&
            reopened.content === opened.content &&
            same(moves, [true, 2, true, 2, true, 2]) &&
            entered &&
            same(calls.add, ['Space 3', 'Space 3']),
        [moves, calls.add]
    );
    const items = (id) => heard.menu.items(cellOf(id));
    const cellOf = (id) => cells().find((cell) => cell.dataset.space === id);
    const labels = (list) => list.map((item) => (item === '-' ? item : [item.label, !!item.disabled]));
    const first2 = items('1');
    check(
        "a space's menu renames it, colours it, moves it a step where it can and removes it, the add cell has none",
        same(labels(first2), [
            ['Rename…', false],
            ['Background', false],
            '-',
            ['Move Left', true],
            ['Move Right', false],
            '-',
            ['Remove', false],
        ]) &&
            same(
                first2[1].items.map((item) => (item === '-' ? item : [item.label, !!item.checked])),
                [['None', true], '-', ...MODEL.COLOURS.map((name) => [name[0].toUpperCase() + name.slice(1), false])]
            ) &&
            heard.menu.rowAt(add) === null &&
            heard.menu.rowAt(outline) === first,
        labels(first2)
    );
    first2[0].run();
    first2[1].items[2].run();
    first2[4].run();
    first2[6].run();
    check(
        'its items rename it in place, set its background, reorder the spaces and remove it',
        same(calls.acts, [
            ['rename', '1', 'Desktop Two'],
            ['setBackground', '1', MODEL.backgroundOf('blue')],
            ['reorder', ['2', '1']],
            ['remove', '1'],
        ]),
        calls.acts
    );
    await change({ spaces: [space('1', 'Desktop', { seats: ['a'] })] });
    check(
        'the only space is not offered for removal',
        same(labels(items('1')).at(-1), ['Move Right', true]),
        labels(items('1'))
    );
    await change({
        spaces: [
            space('1', 'Desktop', { windows: [{ id: 2, mod: 'editor', frame: frame(0, 0, 640, 400) }] }),
            space('2', 'Work', { seats: ['a'] }),
        ],
    });
    const held = heard.drag.itemAt(cellOf('1').children[0].children[0]);
    const carried = heard.drag.describe(held);
    const onOwn = heard.drop.placeAt(held, carried.payload);
    const onOther = heard.drop.placeAt(cellOf('2').children[1], carried.payload);
    heard.drop.onDrop(carried.payload, onOther);
    check(
        "a window's outline is carried as its window, named by its app, stays on its own space and moves to another",
        held.dataset.window === '2' &&
            held.attributes['aria-label'] === 'Editor' &&
            carried.kind === heard.drop.kind &&
            same(carried.payload, { window: 2, space: '1' }) &&
            carried.text === 'Editor' &&
            onOwn.stays === true &&
            onOther.stays === false &&
            onOther.mark === cellOf('2').children[0] &&
            heard.drop.placeAt(add, carried.payload) === null &&
            same(calls.acts.at(-1), ['moveWindow', 2, '2']),
        [carried, onOther && { stays: onOther.stays, to: onOther.to }, calls.acts.at(-1)]
    );
    mod.detach();
    const offScreen = await run('toggle').then(
        () => null,
        (error) => error.message
    );
    check(
        'with the screen the map goes and the item stands as declared',
        calls.removed === 2 && calls.closed === 2 && offScreen === 'no screen shows the spaces now',
        [calls.removed, calls.closed, offScreen]
    );
}

async function main() {
    modelChecks();
    await modChecks();
    for (const failure of failures) console.error(failure);
    if (failures.length) process.exit(1);
    console.log(`ok: ${count} checks of the spaces mod`);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
