// What the playground draws of each part of the kit's web side, by its id in the catalogue: `draw(ui, kind)` lays the
// part live in the box `kind(label)` answers, one box for each kind, size or state. A part that shows nothing alone is
// drawn at work in a small demo. A part that opens something over the page opens it only on a press.
const elementOf = (made) => made?.element ?? made;
const glyph = (ui, name, size = 16) => {
    const span = ui.element('span');
    span.innerHTML = ui.icon(name, { size });
    return span;
};
const words = (ui, text) => ui.element('span', { className: 'playground-words', text });
const rowsOf = (ui, names) => {
    const list = ui.list({ name: 'Rows', key: (name) => name, create: (name) => rowOf(ui, name).element });
    list.set(names);
    return list;
};
const rowOf = (ui, name, options = {}) => {
    const row = ui.row(options);
    row.element.append(words(ui, name));
    return row;
};
const press = (ui, label, run) => elementOf(ui.button({ label, onClick: run }));
// A token of the theme, `--deckit-<name>`, as the page draws it now.
const tokenOf = (name) => getComputedStyle(document.body).getPropertyValue(`--deckit-${name}`).trim();
const FRUITS = ['Apple', 'Banana', 'Cherry', 'Damson', 'Elderberry', 'Fig', 'Grape', 'Hawthorn'];

const DEMOS = {
    button(ui, kind) {
        for (const variant of ['plain', 'primary', 'destructive'])
            kind(variant).append(elementOf(ui.button({ label: 'Save', variant, onClick: () => ui.toast(variant) })));
        for (const size of ['small', 'medium'])
            kind(size).append(elementOf(ui.button({ label: size, size, onClick: () => {} })));
        kind('icon').append(
            elementOf(ui.iconButton({ icon: ui.icon('gear', { size: 16 }), title: 'Settings', onClick: () => {} }))
        );
        kind('muted').append(
            elementOf(
                ui.iconButton({ icon: ui.icon('trash', { size: 16 }), title: 'Remove', muted: true, onClick: () => {} })
            )
        );
        const off = ui.button({ label: 'Disabled', onClick: () => ui.toast('pressed') });
        off.setEnabled(false);
        kind('disabled').append(off.element);
        let on = false;
        const toggle = ui.toggle({ value: on, label: 'Wi-Fi', onChange: (value) => toggle.set((on = value)) });
        kind('toggle').append(elementOf(toggle));
        let chosen = 'day';
        const segmented = ui.segmented({
            items: ['day', 'week', 'month'].map((key) => ({ key, label: key })),
            value: chosen,
            onChange: (key) => segmented.set((chosen = key)),
        });
        kind('segmented').append(elementOf(segmented));
        const tipped = elementOf(ui.button({ label: 'Hover me', onClick: () => {} }));
        ui.tooltip(tipped, { text: 'A tooltip' });
        kind('tooltip').append(tipped);
    },
    icon(ui, kind) {
        for (const size of [12, 16, 20, 24]) {
            const box = kind(String(size));
            for (const name of ['star', 'folder', 'search', 'bell', 'gear']) box.append(glyph(ui, name, size));
        }
    },
    'app-icon'(ui, kind) {
        const svg =
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 8 8">' +
            '<rect width="8" height="8" rx="2" fill="#7a6cf0"/></svg>';
        for (const size of ['small', 'row', 'lead', 'grid'])
            kind(size).append(elementOf(ui.appIcon(svg, { size, alt: size })));
        kind('default').append(elementOf(ui.appIcon('', { size: 'lead', alt: 'None' })));
    },
    part(ui, kind) {
        kind('element').append(ui.element('span', { text: 'ui.element("span")' }));
        const pressed = ui.element('div', { className: 'playground-tile', text: 'Pressable' });
        ui.pressable(pressed);
        kind('pressable').append(pressed);
        const picked = ui.element('div', { className: 'playground-tile', text: 'Selectable' });
        ui.selectable(picked);
        kind('selectable').append(picked);
        kind('title bar').append(elementOf(ui.titleBar({ title: 'A Title Bar' })));
    },
    section(ui, kind) {
        const body = (made) => {
            const element = elementOf(made);
            (made.body ?? element).append(words(ui, 'What the section holds.'));
            return element;
        };
        kind('plain').append(body(ui.section({ label: 'Plain' })));
        let collapsed = false;
        const folding = ui.section({
            label: 'Foldable',
            collapsed,
            onToggle: (folded) => folding.setCollapsed((collapsed = folded)),
        });
        kind('foldable').append(body(folding));
        const actions = [{ icon: ui.icon('plus', { size: 16 }), title: 'Add', run: () => ui.toast('Add') }];
        kind('actions').append(
            body(ui.section({ label: 'With Actions', icon: ui.icon('list', { size: 16 }), actions }))
        );
        const empty = ui.section({ label: 'Empty', empty: 'Nothing here yet' });
        empty.setEmpty(true);
        kind('empty').append(elementOf(empty));
        const path = ui.breadcrumb({ onGo: (key) => ui.toast(`Go to ${key}`) });
        const places = ['Home', 'Projects', 'Deckit', 'source'];
        path.set(places.map((label, index) => ({ key: label, label, current: index === places.length - 1 })));
        kind('breadcrumb').append(elementOf(path));
    },
    notice(ui, kind) {
        kind('failure').append(elementOf(ui.notice({ kind: 'failure', text: 'The file could not be read.' })));
        kind('warning').append(elementOf(ui.notice({ kind: 'warning', text: 'The disk is nearly full.' })));
        const details = 'Error: ENOENT\n    at open (file.js:1:1)';
        kind('details').append(elementOf(ui.notice({ kind: 'failure', text: 'It failed.', details })));
        const action = { label: 'Try Again', run: () => ui.toast('Trying again') };
        kind('action').append(elementOf(ui.notice({ kind: 'warning', text: 'It is offline.', action })));
    },
    'empty-state'(ui, kind) {
        kind('empty').append(elementOf(ui.emptyState({ icon: ui.icon('search', { size: 24 }), title: 'No Results' })));
        const hint = 'Type another word, or fewer.';
        kind('hint').append(
            elementOf(ui.emptyState({ icon: ui.icon('search', { size: 24 }), title: 'No Results', hint }))
        );
    },
    loading(ui, kind) {
        kind('spinner').append(elementOf(ui.spinner()));
        kind('small').append(elementOf(ui.spinner({ size: 10 })));
        kind('large').append(elementOf(ui.spinner({ size: 24 })));
        kind('busy').append(elementOf(ui.loading({ text: 'Loading…' })));
        kind('skeleton').append(elementOf(ui.loading.skeleton({ rows: 3 })));
    },
    field(ui, kind) {
        kind('text').append(elementOf(ui.field({ label: 'Name', placeholder: 'A name' })));
        kind('icon').append(
            elementOf(ui.field({ placeholder: 'Search', icon: ui.icon('search', { size: 13 }), clearable: true }))
        );
        kind('small').append(elementOf(ui.field({ placeholder: 'Small', size: 'small' })));
        let value = 12;
        const stepper = ui.stepper({
            label: 'Size',
            value,
            min: 8,
            max: 32,
            unit: 'px',
            onChange: (next) => stepper.set((value = next)),
        });
        kind('stepper').append(elementOf(stepper));
        kind('find').append(elementOf(ui.findBar({ nav: true, onChange: () => {} })));
    },
    menu(ui, kind) {
        const items = [
            { label: 'Open', run: () => ui.toast('Open') },
            { label: 'Rename', run: () => ui.toast('Rename') },
            '-',
            { label: 'Remove', disabled: true, run: () => {} },
        ];
        const opener = press(ui, 'Show Menu', () => ui.menu({ items, anchor: opener }));
        kind('menu').append(opener);
        let value = 'b';
        const options = ['a', 'b', 'c'].map((key) => ({ value: key, label: `Option ${key.toUpperCase()}` }));
        const select = ui.select({ options, value, label: 'Choice', onChange: (next) => select.set((value = next)) });
        kind('select').append(elementOf(select));
        const area = ui.element('div', { className: 'playground-tile', text: 'Context-click here' });
        ui.contextMenu(area, { rowAt: () => area, items: () => items });
        kind('context').append(area);
    },
    'inline-edit'(ui, kind) {
        const label = ui.element('span', { className: 'playground-tile', text: 'notes.txt' });
        label.addEventListener('dblclick', () =>
            ui.inlineEdit(label, {
                selectStem: true,
                onCommit: (text) => (text.trim() ? void (label.textContent = text) : 'A name cannot be empty'),
            })
        );
        kind('rename').append(label, words(ui, 'Double-click to rename; an empty name is refused.'));
    },
    'color-picker'(ui, kind) {
        let colour = tokenOf('accent');
        const swatch = ui.element('span', { className: 'playground-swatch', style: { background: colour } });
        const open = press(ui, 'Pick a Colour', () =>
            ui.colorPicker({ value: colour, onPick: (hex) => (swatch.style.background = colour = hex) })
        );
        kind('modal').append(open, swatch);
    },
    row(ui, kind) {
        kind('row').append(rowOf(ui, 'A row').element);
        kind('glyph').append(rowOf(ui, 'With a glyph', { glyph: ui.icon('star', { size: 16 }) }).element);
        const active = rowOf(ui, 'Chosen');
        active.setActive(true);
        kind('active').append(active.element);
        const acting = rowOf(ui, 'Hover for actions');
        acting.element.append(
            elementOf(
                ui.rowAction({
                    icon: ui.icon('trash', { size: 14 }),
                    title: 'Remove',
                    onClick: () => ui.toast('Remove'),
                })
            )
        );
        kind('actions').append(acting.element);
        for (const size of ['small', 'medium']) kind(size).append(rowOf(ui, size, { size }).element);
        const chosen = (tab) => {
            for (const one of tabs.element.children) tabs.select(one, one === tab);
        };
        const tabs = ui.tabs({
            name: 'Tabs',
            key: (tab) => tab,
            create: (tab) => {
                const made = rowOf(ui, tab).element;
                made.setAttribute('role', 'tab');
                made.addEventListener('click', () => chosen(made));
                return made;
            },
        });
        tabs.set(['One', 'Two', 'Three']);
        chosen(tabs.elementOf('One'));
        kind('tabs').append(tabs.element);
    },
    list(ui, kind) {
        kind('keyed').append(rowsOf(ui, FRUITS.slice(0, 4)).element);
        let lead = FRUITS[0];
        const rows = new Map();
        const list = ui.list({
            role: 'listbox',
            name: 'Fruit',
            key: (name) => name,
            create: (name) => {
                const row = rowOf(ui, name);
                rows.set(name, row);
                row.element.addEventListener('click', () => pick(name));
                return row.element;
            },
        });
        const pick = (name) => {
            lead = name;
            for (const [one, row] of rows) row.setActive(one === lead);
        };
        list.set(FRUITS.slice(0, 5));
        ui.tree(list.element, {
            items: () => FRUITS.slice(0, 5),
            lead: () => lead,
            nameOf: (name) => name,
            onSelect: pick,
        });
        pick(lead);
        kind('tree').append(list.element);
        const empty = rowsOf(ui, []);
        kind('empty').append(empty.element, words(ui, 'A list set to no items.'));
    },
    'file-tree'(ui, kind) {
        const box = kind('folder');
        const folder = ui.treeRow({ folder: true, open: true, name: 'source' });
        let open = true;
        folder.element.addEventListener('click', () => folder.setOpen((open = !open)));
        box.append(folder.element);
        for (const name of ['main.js', 'README.md'])
            box.append(ui.treeRow({ depth: 1, name, glyph: ui.icon('filePlus', { size: 15 }) }).element);
        for (const open of [false, true]) {
            const mark = ui.element('span');
            mark.innerHTML = ui.folderIcon({ open, size: 16 });
            kind('icon').append(mark);
        }
    },
    scroll(ui, kind) {
        const list = ui.list({ maxRows: 4, key: (name) => name, create: (name) => rowOf(ui, name).element });
        list.set(FRUITS);
        ui.edgeFade(list.element);
        kind('edge fade').append(list.element);
    },
    popover(ui, kind) {
        const card = ui.popover({ name: 'About', width: '240px' });
        elementOf(card).append(words(ui, 'A card about its anchor. Escape or a press elsewhere puts it away.'));
        const anchor = press(ui, 'Show Popover', () => card.show(anchor));
        kind('card').append(anchor);
    },
    modal(ui, kind) {
        const open = (options) => () =>
            ui.modal({
                title: options.title,
                ...options,
                fill: (body) => body.append(words(ui, 'What the modal asks.')),
                onConfirm: () => ui.toast(`${options.title}: confirmed`),
            });
        kind('confirm').append(press(ui, 'Open', open({ title: 'Save Changes?' })));
        kind('destructive').append(
            press(ui, 'Open', open({ title: 'Remove?', confirmLabel: 'Remove', destructive: true }))
        );
        const extra = {
            title: 'Close?',
            confirmLabel: 'Save',
            extraLabel: "Don't Save",
            onExtra: () => ui.toast('Not saved'),
        };
        kind('extra').append(press(ui, 'Open', open(extra)));
    },
    dialog(ui, kind) {
        const show = (options) => () =>
            ui.dialog({ onConfirm: (values) => ui.toast(JSON.stringify(values)), ...options });
        kind('message').append(press(ui, 'Open', show({ title: 'Hello', message: 'A dialog that says something.' })));
        const fields = [
            { key: 'name', label: 'Name', placeholder: 'A name' },
            { key: 'shared', label: 'Shared', type: 'switch', value: false },
            { key: 'colour', label: 'Colour', type: 'color', value: tokenOf('accent') },
        ];
        kind('fields').append(press(ui, 'Open', show({ title: 'New Item', message: 'Its values.', fields })));
        kind('trash').append(
            press(ui, 'Open', () => ui.confirmTrash({ name: 'Old Folder', onConfirm: () => ui.toast('Trashed') }))
        );
    },
    'quick-pick'(ui, kind) {
        const open = press(ui, 'Open Quick Pick', () => {
            const pick = ui.quickPick({
                placeholder: 'Pick a fruit',
                key: (name) => name,
                create: (name) => rowOf(ui, name).element,
                optionOf: (name) => ({ disabled: name === 'Banana' }),
                onInput: (text) => pick.set(FRUITS.filter((name) => name.toLowerCase().includes(text.toLowerCase()))),
                onPick: (name) => ui.toast(name),
            });
            pick.set(FRUITS);
        });
        kind('options').append(open, words(ui, 'Banana is disabled; typing filters.'));
    },
    toast(ui, kind) {
        kind('done').append(press(ui, 'Show', () => ui.toast('Saved')));
        kind('failure').append(press(ui, 'Show', () => ui.toast('It could not be saved', { kind: 'failure' })));
        const action = { label: 'Undo', run: () => ui.toast('Undone') };
        kind('action').append(press(ui, 'Show', () => ui.toast('Moved to the Trash', { action })));
    },
    layer(ui, kind) {
        kind('over the page').append(
            press(ui, 'Toast and Popover', () => ui.toast('On a layer over the page')),
            words(ui, 'Toasts, menus and popovers each draw on a layer (ui.layer).')
        );
    },
    place(ui, kind) {
        const items = [{ label: 'Placed by its anchor', run: () => {} }];
        const below = press(ui, 'Below', () => ui.menu({ items, anchor: below }));
        kind('below').append(below);
        const area = ui.element('div', { className: 'playground-tile', text: 'Click anywhere here' });
        area.addEventListener('click', (event) => ui.menu({ items, point: { x: event.clientX, y: event.clientY } }));
        kind('at a point').append(area);
    },
    presentation(ui, kind) {
        const card = ui.popover({ name: 'First' });
        elementOf(card).append(
            words(ui, 'Open a modal from here: Escape closes the modal first, then this.'),
            press(ui, 'Open Modal', () => ui.modal({ title: 'On Top', onConfirm: () => {} }))
        );
        const anchor = press(ui, 'Present', () => card.show(anchor));
        kind('stacked').append(anchor);
    },
    drag(ui, kind) {
        const source = ui.element('div', { className: 'playground-tile', text: 'Drag me' });
        ui.dragSource(source, {
            itemAt: () => source,
            describe: () => ({ kind: 'playground/tile', payload: 1, text: 'A tile' }),
        });
        const target = ui.element('div', { className: 'playground-tile playground-target', text: 'Drop here' });
        let dropped = 0;
        ui.dropTarget(target, {
            kind: 'playground/tile',
            placeAt: () => ({ mark: target }),
            onDrop: () => (target.textContent = `Dropped ${++dropped}`),
        });
        kind('source').append(source);
        kind('target').append(target);
    },
    sortable(ui, kind) {
        let order = FRUITS.slice(0, 5);
        const list = rowsOf(ui, order);
        ui.sortable(list, {
            onReorder: (key, toKey) => {
                const to = order.indexOf(toKey);
                order = order.filter((one) => one !== key);
                order.splice(to, 0, key);
                list.set(order);
            },
        });
        kind('reorder').append(list.element);
    },
    marquee(ui, kind) {
        const list = rowsOf(ui, FRUITS.slice(0, 6));
        const area = ui.element('div', { className: 'playground-area' });
        area.append(list.element);
        let selection = new Set();
        ui.marquee(area, {
            listAt: () => ({ list }),
            selection: () => selection,
            onSelect: (keys) => {
                selection = new Set(keys);
                for (const name of FRUITS.slice(0, 6))
                    list.elementOf(name)?.toggleAttribute('data-active', selection.has(name));
            },
        });
        kind('select').append(area);
    },
    gesture(ui, kind) {
        kind('drag').append(words(ui, 'Drag the handle: the resizer tells a drag from a click by the gesture slop.'));
        DEMOS.resizer(ui, kind);
    },
    pointer(ui, kind) {
        const tipped = elementOf(ui.button({ label: 'Rest the pointer here', onClick: () => {} }));
        ui.tooltip(tipped, { text: 'Shown by hover intent' });
        kind('hover intent').append(tipped);
        kind('capture').append(words(ui, 'A drag captures the pointer: see Sortable and Drag.'));
    },
    'split-view'(ui, kind) {
        const sidebar = ui.element('div', { className: 'playground-pane', text: 'Sidebar' });
        const content = ui.element('div', { className: 'playground-pane', text: 'Content' });
        const split = ui.splitView({ sidebar, content, name: 'Demo Sidebar', width: 160 });
        const box = ui.element('div', { className: 'playground-split' });
        box.append(elementOf(split));
        kind('sidebar').append(box);
    },
    resizer(ui, kind) {
        const box = ui.element('div', { className: 'playground-resized' });
        const handle = ui.element('div', { className: 'playground-handle' });
        box.append(handle);
        let width = 160;
        box.style.width = `${width}px`;
        ui.resizer(handle, {
            axis: 'x',
            size: () => width,
            min: 80,
            max: 320,
            onResize: (px) => (box.style.width = `${px}px`),
            onCommit: (px) => (width = px),
        });
        kind('x').append(box);
    },
    sheet(ui, kind) {
        const tile = ui.element('div', {
            className: 'playground-tile playground-sheet',
            text: 'Styled by ui.addStyle',
        });
        let added = false;
        const add = press(ui, 'Add a Rule', () => {
            if (!added) ui.addStyle('.playground-sheet { outline: 2px solid var(--deckit-accent); }');
            added = true;
        });
        kind('rules').append(tile, add);
    },
    kit(ui, kind) {
        const names = Object.keys(ui).sort();
        kind('parts').append(words(ui, `${names.length} calls on shell.ui: ${names.join(', ')}`));
    },
    motion(ui, kind) {
        const tile = () => ui.element('div', { className: 'playground-tile', text: 'Moving' });
        const shown = tile();
        let gone = null;
        kind('come').append(
            press(ui, 'Come', () => {
                gone?.cancel();
                gone = null;
                ui.motion.come(shown);
            }),
            press(ui, 'Go', () => (gone ??= ui.motion.go(shown))),
            shown
        );
        const swelling = tile();
        kind('swell').append(
            press(ui, 'Swell', () => ui.motion.swell(swelling, { transform: 'scale(1)' }, { transform: 'scale(1.1)' })),
            swelling
        );
        const folded = ui.element('div', { className: 'playground-fold' });
        folded.append(words(ui, 'A body that folds.'));
        let open = true;
        kind('fold').append(
            press(ui, 'Fold', () => ui.motion.fold(folded, (open = !open))),
            folded
        );
        const appearing = ui.element('div');
        kind('appear').append(
            press(ui, 'Appear', () => {
                const one = tile();
                appearing.replaceChildren(one);
                ui.motion.appear(one);
            }),
            appearing
        );
    },
    token(ui, kind) {
        const tokens = customProperties();
        const colours = kind('colours');
        const sizes = kind('sizes');
        for (const [name, value] of tokens) {
            const line = ui.element('div', { className: 'playground-token' });
            if (CSS.supports('color', value)) {
                line.append(
                    ui.element('span', { className: 'playground-swatch', style: { background: `var(${name})` } })
                );
                line.append(words(ui, name));
                colours.append(line);
            } else {
                line.append(words(ui, `${name}: ${value}`));
                sizes.append(line);
            }
        }
    },
    color(ui, kind) {
        const base = tokenOf('accent');
        const swatch = (color, text) => {
            const one = ui.element('span', {
                className: 'playground-swatch',
                style: { background: color, color: ui.onColor(color) },
            });
            one.textContent = text;
            return one;
        };
        kind('alpha').append(...[1, 0.6, 0.3].map((amount) => swatch(ui.alpha(base, amount), String(amount))));
        kind('mix').append(
            ...[0.25, 0.5, 0.75].map((amount) => swatch(ui.mix(base, tokenOf('background'), amount), String(amount)))
        );
        kind('on colour').append(swatch(base, 'Aa'), swatch(tokenOf('alert'), 'Aa'));
    },
    fonts(ui, kind) {
        for (const [name, list] of [
            ['text', ui.textFonts()],
            ['monospaced', ui.monospacedFonts()],
        ]) {
            const box = kind(name);
            for (const { label, font } of list.slice(0, 12))
                box.append(ui.element('div', { text: label, style: font ? { fontFamily: font } : {} }));
        }
    },
    // A page `newPage()` makes laid in a box as the Browser lays a tab, with a popover over it that a press on the page
    // puts away. It answers what closes the page, as the next part is shown.
    'web-view'(ui, kind, { newPage }) {
        const page = newPage();
        Object.assign(page.element.style, { position: 'absolute', inset: '0', width: '100%', height: '100%' });
        const box = ui.element('div', { className: 'playground-split', style: { height: '320px' } });
        box.append(page.element);
        const card = ui.popover({ name: 'About the page', width: '240px' });
        elementOf(card).append(words(ui, 'A page laid in the window. A press on it puts this away.'));
        page.delegate = { didFocus: () => card.close() };
        const anchor = press(ui, 'About the page', () => card.show(anchor));
        kind('page').append(anchor, box);
        return () => page.close();
    },
};

// The theme's custom properties, `[name, value]`, as the rules of the page's documents set them on the root.
function customProperties() {
    const found = new Map();
    const sheets = [...document.adoptedStyleSheets, ...document.styleSheets];
    for (const sheet of sheets) {
        let rules = [];
        try {
            rules = [...sheet.cssRules];
        } catch {
            continue;
        }
        for (const rule of rules)
            for (const name of rule.style ?? [])
                if (name.startsWith('--deckit-'))
                    found.set(name, getComputedStyle(document.body).getPropertyValue(name).trim());
    }
    return [...found].sort(([a], [b]) => a.localeCompare(b));
}

module.exports = { DEMOS };
