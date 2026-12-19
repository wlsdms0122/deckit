// The desktop of the app under test as its local seat sees it, read through a client's named calls: the windows
// and panels laid, the Switcher's list, the Seats mod's item and view, and the desktop drawn as a person sees it.
const fs = require('fs');
const path = require('path');
const { sleep, until } = require('./devtools.js');

// The name of each mod the app under test ships or the test adds, by its id, as its manifest has it.
const NAMES = Object.fromEntries(
    [path.join(__dirname, '..', '..', 'deckit', 'mods'), path.join(__dirname, 'mods')].flatMap((folder) =>
        fs.readdirSync(folder).flatMap((id) => {
            const manifest = path.join(folder, id, 'manifest.toml');
            const name = fs.existsSync(manifest) && /^name = "(.*)"$/m.exec(fs.readFileSync(manifest, 'utf8'))?.[1];
            return name ? [[id, name]] : [];
        })
    )
);

// The two answers of the machine's box that asks whether a user may sit, by the buttons it shows, and what its
// message says after the user's name (deckit-electron/environment).
const ANSWERS = { allow: 'Allow', deny: 'Deny' };
const ASKS = ' asks to sit';

// What a picture of a stage draws of `layers`, `desktopLaid`'s: from the backdrop up, each not hidden, whether it takes
// the pointer or not, as the stage draws it.
function drawn(layers) {
    const from = layers.findIndex(({ name }) => name === 'backdrop');
    return from < 0 ? [] : layers.slice(from).filter(({ hidden }) => !hidden);
}

// What reads the desktop through a client's (devtools.js, driver.js) calls.
function seat({
    laidNow,
    desktopLaid,
    windows,
    panels,
    pageAt: hit,
    capture,
    mouse,
    mouseAt,
    boxes,
    answer: box,
    pageById,
    compose,
}) {
    // The id of the page a press at `point` on the desktop reaches, as the host window hit tests it, through the views
    // laid, their clips and the rects of each that take the pointer, or null where it reaches none.
    const pageAt = async ({ x, y }) => {
        const laid = await desktopLaid();
        if (!laid) return null;
        const at = { x: laid.rect.x + x, y: laid.rect.y + y };
        return hit(laid.window, at);
    };
    // The mod of the local seat's key window, or null.
    const keyMod = async () => (await windows()).find(({ key }) => key)?.mod ?? null;
    // The session of the content of mod `id`'s front window on the desktop, or null.
    const windowOf = async (id) => {
        const front = (await windows()).filter(({ mod }) => mod === id).at(-1);
        return front ? pageById(front.content) : null;
    };
    // On the native host the Switcher is a native mod: a seat reads its overlay windows (`readsSwitcher`), and the
    // local seat's keys go to the one that holds its keyboard, as the machine's keys go.
    let reading = null;
    // The Switcher's main window as the seat reads it while it is open, `{ id, rect, field, rows }`: `id` its
    // window's (`w3`), `field` the text in its field, `rows` each `{ name, selected }`, none where nothing matches
    // what is typed, or null. A heading reads no line, as the web's quick pick's reads none.
    const switcherRead = async () => {
        const line = (await reading.desktop())
            .split('\n')
            .find((each) => /^overlay w\d+ "[^"]*" switcher at /.test(each));
        if (!line) return null;
        const id = line.split(' ')[1];
        const parts = (await reading.window(id))
            .split('\n')
            .map((each) => each.trim().match(/^(\S+)(?: "((?:[^"\\]|\\.)*)")?(.*?) (\S+)$/))
            .filter(Boolean)
            .map(([, role, name = '', states]) => ({ role, name, states }));
        const field = parts.find(({ role }) => role === 'combobox');
        const rows = parts
            .filter(({ role }) => role === 'option')
            .map(({ name, states }) => ({ name, selected: /\[[^\]]*\bselected\b/.test(states) }));
        if (!field) return null;
        const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(line);
        return {
            id,
            rect: { x: +x, y: +y, width: +width, height: +height },
            field: /\bvalue "((?:[^"\\]|\\.)*)"/.exec(field.states)?.[1] ?? '',
            rows,
        };
    };
    // The Switcher's apps row as the seat reads it while it is shown, `{ id, rect, apps }`: `id` its window's, `apps`
    // each cell, an option, `{ mod, selected, rect }`, its mod known by its name (NAMES), its rect as its node reads,
    // or null.
    const switcherRowRead = async () => {
        const lines = (await reading.desktop())
            .split('\n')
            .filter((each) => /^overlay w\d+ "[^"]*" switcher at /.test(each));
        for (const line of lines) {
            const id = line.split(' ')[1];
            const parts = (await reading.window(id)).split('\n').map((each) => each.trim());
            if (parts.some((each) => each.startsWith('combobox'))) continue;
            const apps = [];
            for (const each of parts.filter((one) => one.startsWith('option '))) {
                const name = /^option "((?:[^"\\]|\\.)*)"/.exec(each)?.[1] ?? '';
                const mod = Object.keys(NAMES).find((id) => NAMES[id] === name) ?? name;
                const [, left, top, wide, high] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(
                    (await reading.node(each.split(' ').at(-1))).split('\n')[0]
                ) ?? ['', 0, 0, 0, 0];
                const rect = { x: +left, y: +top, width: +wide, height: +high };
                apps.push({ mod, selected: /\[[^\]]*\bselected\b/.test(each), rect });
            }
            if (!apps.length) continue;
            const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(line);
            return { id, rect: { x: +x, y: +y, width: +width, height: +height }, apps };
        }
        return null;
    };
    // Each key of `text` pressed as the local seat's keyboard types it.
    const typed = async (text) => {
        const codes = { ' ': 'Space', '-': 'Minus', '.': 'Period' };
        for (const char of text) {
            const code = codes[char] ?? (/\d/.test(char) ? `Digit${char}` : `Key${char.toUpperCase()}`);
            await reading.key(char, code);
        }
    };
    // The Switcher's list as it is laid on a screen of the local seat's, `{ id, rect }`, while it is open, or null.
    // On the web its page stays laid once it opened, and draws no rows while the list is put away.
    const switcherLaid = async () => {
        if (reading) return switcherRead();
        const page = (await panels()).find(({ mod, kind }) => mod === 'switcher' && kind === 'overlay');
        if (!page) return null;
        const rows = await (
            await pageById(page.id)
        )?.evaluate(`document.querySelectorAll('.switcher-row, .switcher-cell').length`);
        return rows ? page : null;
    };
    // The Switcher's list put away by its key: it stays where no window of the test's app takes the keyboard from it.
    const switcherAway = async () => {
        const list = await switcherLaid();
        if (!list) return;
        if (reading) await reading.key('Escape', 'Escape');
        else await (await pageById(list.id))?.key('Escape', 'Escape');
        await until(async () => !(await switcherLaid()), 2000);
    };
    // The mod `id` opened as the person opens it: the Switcher's list opened by the machine's press on its item in the
    // status bar, or by what presses the bar's items where one is told (`pressesBar`), the mod's name (NAMES) typed,
    // which ranks its cell first in the row of apps, and that cell pressed. On the native host the name is typed by
    // the local seat's keys and its row selected by the arrow keys and picked by Enter.
    let pressItem = null;
    // The Switcher's rows as the last pick on the native host read them, the selected one in brackets.
    let picked = [];
    const pick = async (id) => {
        await switcherAway();
        if (pressItem) await pressItem('switcher');
        else await pressIn((await laidOf('status-bar'))[0], '.status-bar-item[data-item="switcher"]');
        const list = await until(switcherLaid, 3000);
        if (reading) {
            const name = NAMES[id] ?? id;
            if (list) await typed(name);
            // The option named `name` is selected by the arrow keys from the selected one, whichever the list ranks
            // first, and picked by Enter.
            const rows = await until(async () => {
                const read = await switcherRead();
                return read?.rows.some((row) => row.name === name) && read.rows;
            }, 3000);
            picked = (rows || (await switcherRead())?.rows || []).map((row) =>
                row.selected ? `[${row.name}]` : row.name
            );
            if (!rows) return;
            const steps = rows.findIndex((row) => row.name === name) - rows.findIndex(({ selected }) => selected);
            const arrow = steps > 0 ? 'ArrowDown' : 'ArrowUp';
            for (let step = 0; step < Math.abs(steps); step++) await reading.key(arrow, arrow);
            const first = async () => (await switcherRead())?.rows.find(({ selected }) => selected)?.name === name;
            if (await until(first, 3000)) await reading.key('Enter', 'Enter');
            return;
        }
        const session = list && (await pageById(list.id));
        const cell = `document.querySelector('.switcher-cell[data-mod-id=${JSON.stringify(id)}]')`;
        await session?.type(NAMES[id] ?? id);
        await until(() => session?.evaluate(`!!${cell}?.hasAttribute('data-active')`), 3000);
        await pressOn(list, cell);
    };
    // The mod `id` brought front as the person opens it, its window the key window.
    const show = async (id) => {
        await pick(id);
        await until(async () => (await keyMod()) === id, 3000);
        await switcherAway();
    };
    // The window of the mod `id`, opened as the person opens it where none stands and left a second to settle.
    const open = async (id) => {
        if (!(await windowOf(id))) await pick(id);
        await until(async () => !!(await windowOf(id)), 8000);
        await switcherAway();
        await sleep(1000);
        return windowOf(id);
    };
    // The item of the mod `id` pressed in the Mods mod's window, as a person opens a mod from it.
    const openFromMods = async (id) => {
        const mods = await windowOf('mods');
        const item = `document.querySelector('.mods-item[data-mod-id="${id}"]')`;
        await until(() => mods?.evaluate(`!!${item}`), 4000);
        await mods?.evaluate(`${item}.click()`);
    };
    // A picture of the stage as `layers`, `desktopLaid`'s, have it, `rect` of it at `scale` pixels a point, taken as
    // the stage takes one (Capture): a PNG in base64.
    const stagePicture = (layers, rect, scale = 1) =>
        capture(
            layers.map(({ material, id, rect: frame, clips = [], radius, opacity }) =>
                material
                    ? { material: 'menu', frame, cornerRadius: radius, opacity }
                    : {
                          page: id,
                          frame,
                          clips: clips.map(({ rect: cut, radius: cornerRadius }) => ({ ...cut, cornerRadius })),
                      }
            ),
            { rect, scale }
        );
    // The desktop as a person sees it, as the stage takes its picture (drawn), with `compose`'s options.
    const desktopShot = async (name, options) => {
        const stage = await desktopLaid();
        const laid = drawn(stage?.layers || []);
        const session = laid.length ? await pageById(laid[0].id) : null;
        if (!session) return;
        const scale = await session.evaluate('devicePixelRatio');
        const rect = { x: 0, y: 0, width: stage.rect.width, height: stage.rect.height };
        const data = await stagePicture(laid, rect, scale);
        if (typeof data === 'string') await compose(name, [{ session, data }], options);
    };
    // The panel windows of the mod `mod` on the local seat's screen, as `panels` has each.
    const laidOf = async (mod) => (await panels()).filter((page) => page.mod === mod && page.kind === 'window');
    // The machine's press in the middle of what `selector` finds in the laid page `page`, the local seat's: where
    // it pressed on the stage, or null where nothing is found there.
    const pressIn = (page, selector) => pressOn(page, `document.querySelector(${JSON.stringify(selector)})`);
    // The machine's press in the middle of the element `script` answers in the laid page `page`, as pressIn's.
    const pressOn = async (page, script) => {
        const session = page && (await pageById(page.id));
        const at = await session?.evaluate(`(() => {
            const part = ${script};
            if (!part) return null;
            const { x, y, width, height } = part.getBoundingClientRect();
            return { x: Math.round(x + width / 2), y: Math.round(y + height / 2) };
        })()`);
        if (!at) return null;
        for (const type of ['down', 'up']) await mouse(page.id, { type, ...at });
        return { x: page.rect.x + at.x, y: page.rect.y + at.y };
    };
    // The Seats mod's item in the status bar as the capsule draws it, `{ name, text, cut, x, y }`, what it is called,
    // what it writes, whether its label is drawn cut short, and its middle on the stage, or null while there is none.
    const seatsItem = async () => {
        const [bar] = await laidOf('status-bar');
        const drawn = await (bar && (await pageById(bar.id)))?.evaluate(`(() => {
            const item = document.querySelector('.status-bar-item[data-item="seats"]');
            if (!item) return null;
            const { x, y, width, height } = item.getBoundingClientRect();
            const name = item.getAttribute('aria-label');
            const label = item.querySelector('.status-bar-label');
            const cut = !!label && label.scrollWidth > label.clientWidth;
            return { name, text: item.textContent, cut, x: x + width / 2, y: y + height / 2 };
        })()`);
        if (!drawn) return null;
        return { ...drawn, x: Math.round(bar.rect.x + drawn.x), y: Math.round(bar.rect.y + drawn.y) };
    };
    // The Seats mod's view on the local seat's screen, as `desktopLaid` has it, shown by the machine's press on the
    // mod's item where it is not there; null where no item stands or the view did not come within `within` ms.
    const seatsShown = async (within = 3000) => {
        const [shown] = await laidOf('seats');
        if (shown) return shown;
        const [bar] = await laidOf('status-bar');
        if (!(await pressIn(bar, '.status-bar-item[data-item="seats"]'))) return null;
        return until(async () => (await laidOf('seats'))[0], within);
    };
    // That view put away where it is on the local seat's screen, by the machine's press on the mod's item, which
    // toggles it: the local seat's keyboard is its key window's again. It is looked for once more after a while, since
    // a view whose item went and came back comes back with it.
    const seatsAway = async () => {
        for (let tries = 0; tries < 3; tries++) {
            if ((await laidOf('seats')).length) {
                const [bar] = await laidOf('status-bar');
                await pressIn(bar, '.status-bar-item[data-item="seats"]');
                await until(async () => !(await laidOf('seats')).length, 3000);
            }
            await sleep(300);
            if (!(await laidOf('seats')).length) return;
        }
    };
    // The rows of the Seats mod's view as it draws them, `{ seats }`, each seat's `{ name, says, colour, idle,
    // following }`; of `view`, a view `seatsShown` answered, read where it stands or not, or of the one shown now,
    // empty where none is.
    const seatsRows = async (view = null) => {
        const from = view ?? (await seatsShown());
        const rows = await (from && (await pageById(from.id)))?.evaluate(`({
            seats: [...document.querySelectorAll('.seats-seat')].map((node) => ({
                name: node.querySelector('.seats-name').textContent,
                says: node.querySelector('.seats-says').textContent,
                colour: node.style.getPropertyValue('--seats-colour'),
                idle: node.hasAttribute('data-idle'),
                following: node.getAttribute('aria-pressed') === 'true',
            })),
        })`);
        return rows || { seats: [] };
    };
    // The users that ask to sit, by name, in the order they asked, as the machine's boxes ask of each, held by the
    // stand-in for them (inactive.js) and shown on no screen.
    const asksNow = async () => {
        const messages = await boxes();
        return messages.filter((message) => message.endsWith(ASKS)).map((message) => message.slice(0, -ASKS.length));
    };
    // Whether the machine asks of the user named `name` within `within` ms.
    const answerOf = (name, word, within) =>
        until(async () => (await asksNow()).includes(name) && { name, word }, within);
    // The machine's press at a point of the desktop, the local seat's: what its up answered, `{ missed }` where the
    // host found nothing to press at the point.
    const pressAt = async (at) => {
        const down = await mouseAt('down', at);
        const up = await mouseAt('up', at);
        return down?.missed ? down : up;
    };
    // The answer, 'allow' or 'deny', of whoever is at the machine to the user named `name`, pressed on the machine's
    // box that asks of it: the users that asked as it did, by name, or null where the user did not ask in time.
    const answer = async (name, word, within = 10000) => {
        const found = await answerOf(name, word, within);
        const asking = found && (await asksNow());
        if (found) await box(name + ASKS, ANSWERS[word]);
        return asking;
    };
    // What `attaching` comes to, whoever is at the machine allowing the user named `name` where it is asked.
    const allowed = async (name, attaching) => {
        let over = false;
        const come = Promise.resolve(attaching).finally(() => (over = true));
        come.catch(() => {});
        while (!over) if (await answer(name, 'allow', 300)) break;
        return come;
    };
    return {
        laidNow,
        desktopLaid,
        pageAt,
        windowsNow: windows,
        keyMod,
        windowOf,
        switcherLaid,
        pick,
        picked: () => picked,
        switcherAway,
        show,
        open,
        openFromMods,
        desktopShot,
        stagePicture,
        asksNow,
        answerOf,
        pressAt,
        mouseAt,
        answer,
        allowed,
        laidOf,
        pressIn,
        pressesBar: (press) => (pressItem = press),
        readsSwitcher: (seen) => (reading = seen),
        switcherRead,
        switcherRowRead,
        typed,
        seatsView: { item: seatsItem, shown: seatsShown, away: seatsAway, rows: seatsRows, pressIn },
    };
}

// Each line of what a seat reads, `{ role, name, states, ref }`: its role, the name in quotes after it ('' where it
// has none), what follows, and the ref it ends with where it has one. A line with no ref is a text the seat cannot
// press, so a one-word name in quotes is its name and never taken for a ref. A ref is numbers joined by dots or a
// window's part (`w3.bar`), so a window's size that ends its line stays in what follows.
const lines = (read) =>
    read
        .split('\n')
        .map((line) => line.trim().match(/^(\S+)(?: "((?:[^"\\]|\\.)*)")?(.*?)(?: (w\d+\.[\w.]+|\d+(?:\.\d+)*))?$/))
        .filter(Boolean)
        .map(([, role, name = '', states, ref]) => ({ role, name, states, ref }));

module.exports = { seat, drawn, lines };
