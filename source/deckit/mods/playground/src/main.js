const { PARTS, search, grouped } = require('./catalogue/catalogue.js');
const { DEMOS } = require('./demos/demos.js');

// Where the sidebar's width and fold are kept, as the person leaves them.
const SIDEBAR = 'sidebar';

// UI Playground: every part of the kit's web side (deckit-sdk/shell/ui) in one window, the parts by group in a list
// with a search field over it, and the part picked beside it, live in each of its kinds, sizes and states.
class Playground {
    // What attach has put on screen for open() to reach, while it is attached.
    screen = null;

    attach(shell, deckit, { web }) {
        const { ui } = shell;
        // The Web view part's pages, blank, of a session of the Playground's own.
        const session = web.session('playground');
        const newPage = () => shell.web.page({ session });
        let closeShown = null;
        ui.addStyle(`
            .playground-sidebar { display: flex; flex-direction: column; gap: 6px; padding: 8px; height: 100%;
                box-sizing: border-box; }
            .playground-groups { flex: 1; overflow: auto; }
            .playground-group { font: 600 var(--deckit-type-body); color: var(--deckit-muted); padding: 10px 8px 4px;
 }
            .playground-page { display: flex; flex-direction: column; height: 100%; overflow: hidden; }
            .playground-body { flex: 1; overflow: auto; padding: 16px 20px; }
            .playground-name { font: 600 var(--deckit-type-heading); margin: 0 0 4px; }
            .playground-line { margin: 0 0 4px; }
            .playground-from { font-family: ui-monospace, monospace; font-size: 12px; color: var(--deckit-muted);
                margin: 0 0 16px; user-select: text; }
            .playground-kind { border: var(--deckit-border); border-radius: var(--deckit-radius-medium);
                padding: 10px; margin-bottom: 10px; }
            .playground-kind-label { font-size: 11px; color: var(--deckit-muted); margin-bottom: 8px; }
            .playground-kind-body { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
            .playground-tile { padding: 8px 12px; border-radius: var(--deckit-radius-small);
                border: var(--deckit-border); }
            .playground-target { border-style: dashed; }
            .playground-swatch { display: inline-flex; align-items: center; justify-content: center; min-width: 28px;
                height: 28px; border-radius: var(--deckit-radius-small); padding: 0 6px;
                border: var(--deckit-border); font-size: 11px; }
            .playground-token { display: flex; align-items: center; gap: 8px; width: 100%; font-size: 12px; }
            .playground-split { height: 160px; width: 100%; border: var(--deckit-border); position: relative; }
            .playground-pane { padding: 8px; height: 100%; box-sizing: border-box; }
            .playground-resized { position: relative; height: 48px; border: var(--deckit-border);
                border-radius: var(--deckit-radius-small); }
            .playground-handle { position: absolute; right: -3px; top: 0; bottom: 0; width: 6px; cursor: ew-resize; }
            .playground-area { width: 100%; padding: 8px; }
            .playground-fold { overflow: hidden; }
        `);

        let picked = PARTS[0];
        const rows = new Map(); // part -> its row
        const sidebar = ui.element('div', { className: 'playground-sidebar' });
        const groups = ui.element('div', { className: 'playground-groups' });
        groups.setAttribute('role', 'listbox');
        groups.setAttribute('aria-label', 'Parts');
        let shownParts = PARTS;
        const find = ui.field({
            placeholder: 'Search parts',
            icon: ui.icon('search', { size: 13 }),
            clearable: true,
            onInput: filter,
        });
        sidebar.append(find.element, groups);

        const page = ui.element('div', { className: 'playground-page' });
        const body = ui.element('div', { className: 'playground-body' });
        page.append(ui.titleBar({ title: 'UI Playground', scroller: body }).element, body);

        const split = ui.splitView({
            sidebar,
            content: page,
            ...deckit.storage.values.get(SIDEBAR, {}),
            onChange: (kept) => deckit.storage.values.set(SIDEBAR, kept),
        });
        filter('');
        show(picked);

        // The parts found by `text`, by group; the picked one stays picked where it is found, else the first found is.
        function filter(text) {
            shownParts = search(text);
            rows.clear();
            groups.replaceChildren();
            for (const { group, parts } of grouped(shownParts)) {
                // A group a seat reads as a `group` named for it, its label not read again.
                const shelf = ui.element('div');
                shelf.setAttribute('role', 'group');
                shelf.setAttribute('aria-label', group);
                const label = ui.element('div', { className: 'playground-group', text: group });
                label.setAttribute('aria-hidden', 'true');
                shelf.append(label);
                groups.append(shelf);
                for (const part of parts) {
                    const row = ui.row();
                    row.element.append(ui.element('span', { text: part.name }));
                    row.element.setAttribute('role', 'option');
                    row.element.addEventListener('click', () => show(part));
                    rows.set(part, row);
                    shelf.append(row.element);
                }
            }
            if (!shownParts.length)
                groups.append(ui.emptyState({ icon: ui.icon('search', { size: 24 }), title: 'No Parts' }).element);
            else if (!shownParts.includes(picked)) show(shownParts[0]);
            mark();
        }

        function mark() {
            for (const [part, row] of rows) row.setActive(part === picked);
        }

        // The part's name, what it is, where it comes from, and the part live in each of its kinds.
        function show(part) {
            picked = part;
            mark();
            const on = part.on ?? 'shell.ui';
            const from = part.calls.length
                ? `${part.from} · ${on}.${part.calls.join(`, ${on}.`)}`
                : `${part.from} · inside the kit's parts`;
            body.replaceChildren(
                ui.element('h1', { className: 'playground-name', text: part.name }),
                ui.element('p', { className: 'playground-line', text: part.line }),
                ui.element('p', { className: 'playground-from', text: from })
            );
            const boxes = new Map();
            const kind = (label) => {
                if (!boxes.has(label)) {
                    const box = ui.element('div', { className: 'playground-kind' });
                    const held = ui.element('div', { className: 'playground-kind-body' });
                    box.dataset.kind = label;
                    box.append(ui.element('div', { className: 'playground-kind-label', text: label }), held);
                    boxes.set(label, held);
                    body.append(box);
                }
                return boxes.get(label);
            };
            for (const label of part.kinds) kind(label);
            closeShown?.();
            closeShown = null;
            try {
                closeShown = DEMOS[part.id](ui, kind, { newPage }) ?? null;
            } catch (error) {
                const text = `${part.name} could not be drawn.`;
                body.append(ui.notice({ kind: 'failure', text, details: String(error?.stack ?? error) }).element);
            }
        }

        const openWindow = () => shell.windows.open({ name: 'main', titleBar: 'unified', content: split.element });
        this.screen = { openWindow };
    }

    // Its window, opened as the app is opened with none open, as it launches too.
    open() {
        this.screen?.openWindow();
    }

    detach() {
        this.screen = null;
    }
}

module.exports = Playground;
