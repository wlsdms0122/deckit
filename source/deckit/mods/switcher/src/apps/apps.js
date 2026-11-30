const MODEL = require('./model.js');

// MARK: - Property
// The chords it takes: Option-Tab goes to the next app, and with Shift to the one before.
const CHORDS = [
    [{ code: 'Tab', alt: true }, false],
    [{ code: 'Tab', alt: true, shift: true }, true],
];
// A cell of the row: its width, its padding, the icon's size (`grid`) and the gap under it, and the name's line; the
// gap between cells, the row's padding, which is all the padding its card has, and the most cells shown before it
// scrolls.
const CELL = 88;
const CELL_PADDING = 8;
const ICON = 56;
const ICON_GAP = 8;
const NAME_LINE = 16;
const GAP = 4;
const PADDING = 12;
const SHOWN_MOST = 9;
const HEIGHT = PADDING * 2 + CELL_PADDING * 2 + ICON + ICON_GAP + NAME_LINE;
const STYLE = `
    .switcher-apps {
        display: flex;
        align-items: center;
        gap: ${GAP}px;
        box-sizing: border-box;
        height: 100%;
        padding: ${PADDING}px;
        overflow-x: auto;
        outline: none;
    }
    .switcher-app {
        display: flex;
        flex: 0 0 auto;
        flex-direction: column;
        align-items: center;
        gap: ${ICON_GAP}px;
        box-sizing: border-box;
        width: ${CELL}px;
        padding: ${CELL_PADDING}px;
        border-radius: var(--deckit-radius-medium);
    }
    .switcher-app[data-active] { background: var(--deckit-selected); }
    .switcher-app-name {
        max-width: 100%;
        overflow: hidden;
        text-overflow: ellipsis;
        white-space: nowrap;
        line-height: ${NAME_LINE}px;
        color: var(--deckit-text);
        font: var(--deckit-type-small);
    }
`;

// MARK: - Initializer
// MARK: - Public
// The apps running, gone through on the chords the Switcher takes in `attach` (CHORDS), in the order they were last
// in front (`shell.mods.recent()`), as the model (model.js) picks them. Let go within HOLD_MS of the first press, the
// picked app opens and nothing is drawn; held past it, an overlay window shows the row of apps, each its icon and
// name, the pick marked, until the chord is let go and the pick opens, an app in it is pressed and opens, or Escape or
// the window giving up the keyboard puts it away, opening none. While `busy()` answers true a press does nothing.
// `end()` puts it away.
function apps(shell, { busy }) {
    const { ui, theme } = shell;
    const model = MODEL.make();
    let queue = Promise.resolve(); // each press, release and hold in the order it came, the reads it waits on included
    let switches = 0; // the number of the switch under way, which its releases and its hold are for
    let about = new Map(); // an app's id -> { name, icon }, as the switch under way read them
    let timer = null;
    let shown = null; // the row on screen: { modal, window, listbox, cells }
    ui.addStyle(STYLE);

    for (const [keystroke, back] of CHORDS)
        shell.keys
            .take(keystroke, ({ released }) => pressed(back, released), { scope: 'app' })
            .catch((error) => console.error('[switcher] its key to the next app was not taken', error));

    return { end };

    function end() {
        model.cancel();
        putAway();
    }

    function later(step) {
        queue = queue
            .then(step)
            .catch((error) => console.error('[switcher] the apps could not be gone through', error));
    }

    // The first press reads the apps and begins, the row due once HOLD_MS pass; each later one moves the pick. Each
    // press's release ends the switch it was a press of.
    function pressed(back, released) {
        later(async () => {
            if (model.state()) model.step(back);
            else if (busy() || !(await begin(back))) return;
            const mine = switches;
            if (!model.state().shown && !timer)
                timer = setTimeout(() => later(() => mine === switches && hold()), MODEL.HOLD_MS);
            draw();
            released.then(() => later(() => mine === switches && go(model.release())));
        });
    }

    async function begin(back) {
        const [ids, listed] = await Promise.all([shell.mods.recent(), shell.mods.list()]);
        if (model.state() || busy() || !model.begin(ids, back)) return false;
        switches++;
        about = new Map(listed.map(({ id, name, icon }) => [id, { name, icon }]));
        return true;
    }

    function hold() {
        timer = null;
        if (model.held()) show();
    }

    // What the switch ended with: the app it picked opened, as the person opens it, and the row put away.
    function go(ended) {
        if (!ended) return;
        if (ended.open)
            shell.mods.open(ended.open).catch((error) => console.error(`[switcher] ${ended.open} did not open`, error));
        putAway();
    }

    // The row is a modal that fills an overlay window's page, a floating card on glass, as the quick list is, the window
    // closing once it has gone.
    function show() {
        const { ids } = model.state();
        const list = ui.element('div', { className: 'switcher-apps' });
        list.tabIndex = -1;
        const cells = ids.map((id) => cellOf(id, about.get(id) ?? { name: id, icon: '' }));
        list.append(...cells);
        const listbox = ui.listbox(list, {
            onPick: (index) => later(() => go(model.choose(index))),
            onActivate: (index) => later(() => model.point(index)),
        });
        const modal = ui.modal({
            chrome: false,
            align: 'fill',
            clear: true,
            glass: theme.glass,
            fill: (card) => {
                card.style.padding = '0';
                card.append(list);
                return list;
            },
            onClose: () => later(() => go(model.cancel())),
        });
        const room = theme.float.room;
        const width = PADDING * 2 + Math.min(ids.length, SHOWN_MOST) * (CELL + GAP) - GAP;
        const window = shell.windows.open({
            name: 'apps',
            content: document.createElement('div'),
            level: 'overlay',
            width: width + 2 * room,
            height: HEIGHT + 2 * room,
            didResignKey: () => later(() => go(model.cancel())),
            didClose: () => later(() => go(model.cancel())),
        });
        shown = { modal, window, listbox, cells };
        draw();
    }

    function cellOf(id, { name, icon }) {
        const cell = ui.element('div', { className: 'switcher-app' });
        cell.dataset.modId = id;
        cell.append(
            ui.appIcon(icon, { size: 'grid', alt: '' }),
            ui.element('div', { className: 'switcher-app-name', text: name })
        );
        return cell;
    }

    function draw() {
        const now = model.state();
        if (!shown || !now) return;
        shown.listbox.set(
            shown.cells.map((element) => ({ element })),
            { active: now.at }
        );
    }

    function putAway() {
        clearTimeout(timer);
        timer = null;
        if (!shown) return;
        const { modal, window, listbox } = shown;
        shown = null;
        listbox.dispose();
        modal.close().then(() => window.close());
    }
}

module.exports = { apps };
