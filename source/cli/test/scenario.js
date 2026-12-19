// What the test does to Deckit.app, as a person would, and what it checks along the way. Each check is a name, whether
// it held, and what was seen.
const fs = require('fs');
const path = require('path');
const { execFileSync, spawn } = require('child_process');
const { until, sleep, ALT, CTRL, META, SHIFT } = require('./devtools.js');
const { seat, lines: seatLines } = require('./seat.js');
const INPUT = require('./input.js');
const READ = require('./read.js');
const KIT = require('./kit.js');
const VIEWS = require('./views.js');
const OUTSIDE = require('./outside.js');
const { readPng } = require('./png.js');

// A user `id` named `name` sat from a terminal at the app whose folder is `home`, unasked, as outside.js's seats sit:
// `{ as, rises, leaves }`, `as(...words)` what `deckit seat <words> --as <id>` prints, `rises()` the seat detached and
// the host asking again as it did before, the user kept, and `leaves()` that and the user removed with its key, so the
// user can sit again.
async function sitting(home, id, name) {
    const command = path.join(__dirname, '..', 'deckit');
    const cli = (...args) =>
        execFileSync(command, [...args, '--home', home], { encoding: 'utf8', stdio: 'pipe', timeout: 30000 });
    const asked = cli('seat', 'asking').trim();
    cli('seat', 'asking', 'off');
    const key = path.join(home, '..', `${id}.key`);
    cli('user', 'add', id, '--name', name, '--key', key);
    const sits = spawn(command, ['seat', 'attach', id, '--key', key, '--home', home]);
    let told = '';
    sits.stdout.on('data', (chunk) => (told += chunk));
    const gone = new Promise((resolve) => sits.once('exit', resolve));
    await until(() => new RegExp(`^attached as ${id}, seat s\\d+$`, 'm').test(told), 10000);
    const as = (...args) => {
        try {
            return cli('seat', ...args, '--as', id).trim();
        } catch (error) {
            return String(error.stderr).trim();
        }
    };
    let seated = true;
    const rises = async () => {
        if (!seated) return;
        seated = false;
        as('detach');
        await Promise.race([gone, sleep(3000)]);
        cli('seat', 'asking', asked);
    };
    const leaves = async () => {
        await rises();
        cli('user', 'remove', id);
        fs.rmSync(key, { force: true });
    };
    return { as, rises, leaves };
}

// The mods Deckit.app ships that are apps, each opened as a person opens it at the start: every one but the
// accessories, such as Deckit, the Switcher and Notifications.
const SHIPPED = ['editor', 'settings', 'bot', 'browser', 'calendar', 'finder', 'mods', 'note', 'playground'];
// The test's own apps: the window probe, which the test ships with the app as a system mod and opens with the shipped
// apps, the region parent, the window user, the web user, the web parts and BROKEN. The region child and the rest are
// accessories, in no list.
const PROBE = 'window-probe';
// The probe's native module: the core package's product, built where the test's builds go, and its name in the mod.
const PROBE_MODULE = { product: 'WindowProbeWindow', name: 'Window' };
const TEST_APPS = 6;
// The test's own web mod whose page draws the kit's parts the walk reads how a web page draws and moves, on both hosts.
const PARTS = 'web-parts';
// The surface probe, a native mod the test ships with the app on the native host, its executable the core package's
// product placed at native/Mod in its folder.
const SURFACE_PROBE = 'surface-probe';
const SURFACE_PROBE_MODULE = { product: 'SurfaceProbeMod', name: 'Mod' };
// The test's own mods the person opens from the window probe's page, and no work asks for them.
const OPENED = ['broker-user', 'broker-refused', 'open-user', 'window-user', 'web-user'];
const LINES = 'lines.txt';
const FOUND = 'source/quick-open-target.js';
const BROKEN = 'opens-everything';
// Where the region child's next revision is, which the window probe installs over the one there.
const NEXT_CHILD = 'region-child-next';
// A mod with a main process module, the probe's, beside which it is written which version of the mod it is, and where
// its next revision is, which the window probe installs over the one there.
const NATIVE_VERSION = 'native-version';
const NATIVE_NEXT = 'native-version-next';
// A mod that joins the status bar, which the window probe installs.
const JOINS = 'status-item';
// The items of the status bar by the first words of their names, and the ones fixed as a machine starts
// (StatusBarModel.fixedAtFirst, model/bar.js), which the walk keeps so: a seat's reading of the bar names neither.
const BAR_ITEMS = {
    Switcher: 'switcher',
    Spaces: 'spaces',
    Notifications: 'notifications',
    Clock: 'clock',
    Star: JOINS,
};
const FIXED_AT_FIRST = ['clock', 'notifications', 'spaces', 'switcher'];
// A mod with a band in the bar and a view under an anchor it tells there, opened as its checks come and its windows
// closed after them, so the bar holds the status bar alone before and after.
const ANCHORS = 'anchor-user';
// A mod removed with its data whose web sessions were not cleared then, so what deck keeps of it is erased at start.
const REMOVED = 'removed-with-data';
// The Browser's tabs brought back: the one in front, and the one behind it, asleep.
const FRONT_TAB = 'https://example.com/';
const BEHIND_TAB = 'https://example.org/';
// The seconds a seat gives no input before it is idle, short so the scenario can wait it out.
const IDLE_TIME = 8;

// A folder of files the Editor comes back to with LINES open, as a session it saved: an Open dialog cannot be driven.
// The test's own mods, installed, one of them declaring addresses as it may not, the window probe shipped with the app
// assembled in `app` as a system mod, what REMOVED left, noted as not cleared yet, and the seats' settings as a host sets
// them:
// the idle time, and a user that attaches asking to sit.
const NOTED = [
    ['seeded-new', 'Seeded new', 'Runs a command as it is pressed.', { command: 'noted', args: { word: 'pressed' } }],
    ['seeded-old', 'Seeded old', '', {}],
];

// What the joining mod posts in the walk: one with an action stays on screen until it is answered.
const TOAST = {
    title: 'Toasted',
    body: 'Stands until it is pressed.',
    command: 'noted',
    args: { word: 'toasted' },
    actions: [{ title: 'Later', command: 'noted', args: { word: 'later' } }],
};

function seed({ data, files, app, host = 'electron' }) {
    const mods = path.join(data, 'deckit', 'mods');
    fs.cpSync(path.join(__dirname, 'mods'), mods, { recursive: true });
    for (const shipped of [PROBE, SURFACE_PROBE]) fs.rmSync(path.join(mods, shipped), { recursive: true });
    fs.renameSync(path.join(mods, JOINS), path.join(data, JOINS));
    shipProbe({ app });
    // Electron runs no native mod: the surface probe is shipped only to the native app.
    if (host === 'swift') shipSurfaceProbe({ app });
    const next = path.join(data, NEXT_CHILD);
    fs.cpSync(path.join(__dirname, 'mods', 'region-child'), next, { recursive: true });
    fs.appendFileSync(path.join(next, 'main.js'), '// The next revision.\n');
    versionNative({ data, mods, app });
    fs.mkdirSync(path.join(mods, BROKEN), { recursive: true });
    fs.writeFileSync(
        path.join(mods, BROKEN, 'manifest.toml'),
        [
            `id = "${BROKEN}"\nversion = "1.0.0"\napi = "1.0.0"\nmain = "main.js"\n`,
            '[[contributes."deckit/urls"]]\nscheme = "*"\n',
            '[[contributes."deckit/urls"]]\nscheme = "https"\n',
        ].join('\n')
    );
    fs.writeFileSync(path.join(mods, BROKEN, 'main.js'), 'module.exports = class { start() {} };\n');
    const contents = {
        [LINES]: Array.from({ length: 40 }, (_, index) => `line ${index + 1}`).join('\n') + '\n',
        [FOUND]: 'export {};\n',
        'source/other.js': 'export {};\n',
    };
    for (const [name, text] of Object.entries(contents)) {
        fs.mkdirSync(path.dirname(path.join(files, name)), { recursive: true });
        fs.writeFileSync(path.join(files, name), text);
    }
    const lines = path.join(files, LINES);
    const session = { spaces: [{ root: files, open: [lines], active: lines, mode: 'files' }], active: files };
    // Notifications' record as a run left it, so the bar holds its count from the start. The newer names a command of
    // the joining mod's.
    const noted = path.join(data, 'deckit', 'records', 'notifications', 'notifications.json');
    fs.mkdirSync(path.dirname(noted), { recursive: true });
    fs.writeFileSync(
        noted,
        JSON.stringify(
            NOTED.map(([id, title, body, more], at) => ({
                id,
                mod: { id: JOINS, name: 'Status Item' },
                title,
                body,
                silent: false,
                ...more,
                actions: [],
                posted: Date.now() - (at + 1) * 60000,
            }))
        )
    );
    const record = path.join(data, 'deckit', 'records', 'editor', 'session.json');
    fs.mkdirSync(path.dirname(record), { recursive: true });
    fs.writeFileSync(record, JSON.stringify(session));
    // Two tabs the Browser brings back, the one behind asleep.
    const tabs = [
        { id: 1, url: FRONT_TAB, title: 'Example', icon: '' },
        { id: 2, url: BEHIND_TAB, title: 'Behind', icon: '' },
    ];
    const browserRecord = path.join(data, 'deckit', 'records', 'browser', 'session.json');
    fs.mkdirSync(path.dirname(browserRecord), { recursive: true });
    fs.writeFileSync(browserRecord, JSON.stringify({ tabs, front: 1, closed: [] }));
    fs.mkdirSync(path.join(data, 'deckit', 'state'), { recursive: true });
    fs.writeFileSync(
        path.join(data, 'deckit', 'state', 'seats.json'),
        JSON.stringify({ idleTime: IDLE_TIME, asking: true })
    );
    fs.writeFileSync(path.join(data, 'deckit', 'deck.json'), JSON.stringify({ uncleared: [REMOVED] }));
    for (const kept of [
        ['records', REMOVED, 'tabs.json'],
        ['data', REMOVED, 'a.txt'],
    ]) {
        fs.mkdirSync(path.dirname(path.join(data, 'deckit', ...kept)), { recursive: true });
        fs.writeFileSync(path.join(data, 'deckit', ...kept), '{}');
    }
}

// The window probe, shipped with the app assembled in `app` after the mods it ships, a system mod: what it asks for is
// granted only to one. Its native module is built and placed at native/<name> in its folder.
function shipProbe({ app }) {
    shipWithModule({ app, id: PROBE, module: PROBE_MODULE });
}

// The surface probe, shipped with the app assembled in `app` as the window probe is: a native mod runs only with
// system.main-process, granted only to a system mod.
function shipSurfaceProbe({ app }) {
    shipWithModule({ app, id: SURFACE_PROBE, module: SURFACE_PROBE_MODULE });
}

// The test's mod `id` shipped with the app assembled in `app`, listed in its ships, with the core package's product
// `module.product` built and placed at native/<module.name> in its folder.
function shipWithModule({ app, id, module }) {
    const folder = path.join(app, 'deckit', 'mods', id);
    fs.cpSync(path.join(__dirname, 'mods', id), folder, { recursive: true });
    const core = path.join(__dirname, '..', '..', 'deckit');
    const scratch = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
    const swift = ['--quiet', '--package-path', core, '--scratch-path', scratch, '--product', module.product];
    execFileSync('swift', ['build', ...swift], { stdio: 'inherit' });
    const bin = execFileSync('swift', ['build', '--show-bin-path', ...swift], { encoding: 'utf8' }).trim();
    fs.mkdirSync(path.join(folder, 'native'), { recursive: true });
    fs.copyFileSync(path.join(bin, module.product), path.join(folder, 'native', module.name));
    fs.chmodSync(path.join(folder, 'native', module.name), 0o755);
    const listed = path.join(app, 'config', 'ships.json');
    const ships = JSON.parse(fs.readFileSync(listed, 'utf8'));
    fs.writeFileSync(listed, JSON.stringify([...ships, id], null, 4) + '\n');
}

// NATIVE_VERSION with the probe's module and version 1 written beside it, and its next revision at NATIVE_NEXT, whose
// code and module's version are 2.
function versionNative({ data, mods, app }) {
    const module = path.join(app, 'deckit', 'mods', PROBE, 'native', PROBE_MODULE.name);
    const next = path.join(data, NATIVE_NEXT);
    fs.cpSync(path.join(mods, NATIVE_VERSION), next, { recursive: true });
    for (const [folder, version] of [
        [path.join(mods, NATIVE_VERSION), '1'],
        [next, '2'],
    ]) {
        fs.mkdirSync(path.join(folder, 'native'), { recursive: true });
        fs.copyFileSync(module, path.join(folder, 'native', PROBE_MODULE.name));
        fs.chmodSync(path.join(folder, 'native', PROBE_MODULE.name), 0o755);
        fs.writeFileSync(path.join(folder, 'native', 'version'), version);
    }
    for (const [file, from, to] of [
        ['manifest.toml', 'version = "1.0.0"', 'version = "2.0.0"'],
        ['main.js', "REVISION = '1'", "REVISION = '2'"],
    ]) {
        const at = path.join(next, file);
        fs.writeFileSync(at, fs.readFileSync(at, 'utf8').replace(from, to));
    }
}

// The data store WebKit keeps the session `partition` spells in, for the app whose data folder is `data`: a UUID made
// from the key the folder keeps and the name.
function storeOf(data, partition) {
    const key = fs.readFileSync(path.join(data, 'webkit-key'), 'utf8').trim();
    const hash = require('crypto').createHash('sha1').update(`deckit-web:${key}:${partition}`).digest();
    hash[6] = (hash[6] & 0x0f) | 0x50;
    hash[8] = (hash[8] & 0x3f) | 0x80;
    const hex = hash.subarray(0, 16).toString('hex');
    return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

// Whether two rects are the same to a point.
function near(a, b, by = 1) {
    return !!a && !!b && ['x', 'y', 'width', 'height'].every((key) => Math.abs(a[key] - b[key]) <= by);
}

// What a reading of the capsule (`capsuleNow`) says of the bar beside its clock, whose label changes width as the time
// does: `{ right, y, height, room }`, where the band's right edge, its top and its height are, and `room`, how wide it
// is less the clock; null where either is not there.
function besideClock({ bar, clock }) {
    if (!bar || !clock) return null;
    return { right: bar.x + bar.width, y: bar.y, height: bar.height, room: bar.width - clock.width };
}

// Whether two readings of the capsule have the bar the same beside its clock, to a point.
function sameBesideClock(one, other) {
    const [a, b] = [besideClock(one), besideClock(other)];
    return !!a && !!b && Object.keys(a).every((key) => Math.abs(a[key] - b[key]) <= 1);
}

// Polls `probe` until it answers something, the same twice 100 ms apart, as a window's rect does once its motion has
// come to rest, or gives up after `ms`: answers what it answered last.
async function atRest(probe, ms = 3000) {
    const end = Date.now() + ms;
    let last = await probe();
    for (;;) {
        await sleep(100);
        const now = await probe();
        if ((now && JSON.stringify(now) === JSON.stringify(last)) || Date.now() > end) return now;
        last = now;
    }
}

// The status bar as it stands: `barPage()` is the document of its capsule, and `capsuleNow()` answers `{ fixed, bar,
// name, clock, joined, items }`, where the fixed items a new machine starts with stand in the capsule, the
// Notifications item and the clock as one, `{ x, width }`, the rect its band is laid at on the stage, what its toolbar
// is called, and the clock's item and the joining mod's, `{ id, name, region, x, y, width, height }` each as its button
// is drawn in the capsule, `region` the one it stands in, `fixed` or `scrolled`, or null, and every item so, in the
// order they are drawn. `countedWide(text)` is how wide an item of a glyph and the count `text` is laid: its text as
// wide as the capsule's document draws it. `pressItem(id)` presses an item as the local seat, `itemNow(id)` reads its
// `{ name, disabled }` or null, `itemAt(id)` its rect on the desktop, and `leaves()` ends what reads it.
// On the native host the bar has no page: a seat, sat as it first reads, reads the bar's panel window in its reading of
// the desktop, its toolbar and buttons in that window's, each button's rect from its node's, and the local seat presses
// an item at the middle of that rect (`pressAt`). Its reading names no item's id nor region: an item is known by its
// name's first words (BAR_ITEMS), fixed where it is fixed at first. No seat measures a text: `countedWide` answers null
// there.
function statusBar({ pages, desktopLaid, home, host, pressAt }) {
    let seat = null;
    const seated = async () => (seat ??= await sitting(home, 'bar-reader', 'Bar Reader'));
    const rectIn = (line) => {
        const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(line ?? '') ?? [];
        return x === undefined ? null : { x: +x, y: +y, width: +width, height: +height };
    };
    // The bar's panel window as a seat reads it: `{ bar, name, items }`, each item `{ id, name, ref, disabled }`.
    const seatBar = async () => {
        const reader = await seated();
        const panel = reader
            .as('read', 'desktop')
            .split('\n')
            .find((line) => /^panel w\d+ .* status-bar(?: \S+)? at /.test(line));
        const parts = panel ? seatLines(reader.as('read', 'window', panel.split(' ')[1])) : [];
        return {
            bar: rectIn(panel),
            name: parts.find(({ role }) => role === 'toolbar')?.name ?? null,
            items: parts
                .filter(({ role }) => role === 'button')
                .map(({ name, states, ref }) => ({
                    id: BAR_ITEMS[name.split(', ')[0]] ?? null,
                    name,
                    ref,
                    disabled: /\[[^\]]*\bdisabled\b/.test(states),
                })),
        };
    };
    // The capsule as the seat reads it, less the Seats item its sitting brings (`Seats, Bar Reader, 2`: the seat's
    // name, two with the local seat): the items it stood left of laid where they would be, the capsule as much
    // narrower at its left.
    const seatCapsule = async () => {
        const { bar, name, items } = await seatBar();
        const laid = items.map(({ id, name: label, ref }) => {
            const at = rectIn(seat.as('read', 'node', ref).split('\n')[0]);
            const region = FIXED_AT_FIRST.includes(id) ? 'fixed' : 'scrolled';
            return at && bar
                ? { id, name: label, region, x: at.x - bar.x, y: at.y - bar.y, width: at.width, height: at.height }
                : { id, name: label, region, x: null, y: null, width: null, height: null };
        });
        const mine = laid.find((item) => /^Seats\b.*\b2$/.test(item.name) && item.x !== null);
        if (!mine || !bar) return { bar, name, items: laid };
        const next = laid.filter(({ x }) => x !== null && x > mine.x).sort((one, other) => one.x - other.x)[0];
        const freed = next ? next.x - mine.x : mine.width;
        return {
            bar: { ...bar, x: bar.x + freed, width: bar.width - freed },
            name,
            items: laid
                .filter((item) => item !== mine)
                .map((item) => (item.x === null ? item : { ...item, x: item.x > mine.x ? item.x - freed : item.x })),
        };
    };
    const barPage = async () => {
        for (const each of await pages('about:blank'))
            if (await each.evaluate(`!!document.querySelector('.status-bar')`)) return each;
        return null;
    };
    const capsuleNow = async () => {
        const seen = host === 'swift' ? await seatCapsule() : null;
        const bar = seen
            ? { rect: seen.bar }
            : ((await desktopLaid())?.pages || []).find(
                  ({ opener, name }) => opener.startsWith('deckit://status-bar.mod') && /^deckit-window-/.test(name)
              );
        const drawn =
            seen ??
            (await (
                await barPage()
            )?.evaluate(`(() => ({
            name: document.querySelector('.status-bar').getAttribute('aria-label'),
            items: [...document.querySelectorAll('.status-bar-item')].map((item) => {
                const { x, y, width, height } = item.getBoundingClientRect();
                const region = item.closest('.status-bar-fixed') ? 'fixed' : 'scrolled';
                return { id: item.dataset.item, name: item.getAttribute('aria-label'), region, x, y, width, height };
            }),
        }))()`));
        const item = (id) => drawn?.items.find((each) => each.id === id) ?? null;
        const kept = (drawn?.items ?? []).filter(({ id, region }) => region === 'fixed' && id !== JOINS);
        const left = Math.min(...kept.map(({ x }) => x));
        return {
            fixed: kept.length ? { x: left, width: Math.max(...kept.map(({ x, width }) => x + width)) - left } : null,
            bar: bar?.rect ?? null,
            name: drawn?.name ?? null,
            clock: item('clock'),
            joined: item(JOINS),
            items: drawn?.items ?? [],
        };
    };
    const countedWide = async (text) => {
        if (host === 'swift') return null;
        const drawn = await (
            await barPage()
        )?.evaluate(`(() => {
            const span = document.createElement('span');
            span.className = 'status-bar-measure';
            span.textContent = ${JSON.stringify(text)};
            document.querySelector('.status-bar').append(span);
            const { width } = span.getBoundingClientRect();
            span.remove();
            return width;
        })()`);
        return drawn ? 2 * 8 + 16 + 4 + Math.ceil(drawn) : null;
    };
    // The rect of item `id` on the desktop as the seat reads it, its own Seats item standing, or null; null on a host
    // whose bar is a page.
    const itemAt = async (id) => {
        if (host !== 'swift') return null;
        const ref = (await seatBar()).items.find((item) => item.id === id)?.ref;
        return ref ? rectIn(seat.as('read', 'node', ref).split('\n')[0]) : null;
    };
    const itemSelector = (id) => `.status-bar-item[data-item="${id}"]`;
    const pressItem = async (id) => {
        if (host !== 'swift') return (await barPage())?.press(itemSelector(id));
        const at = await itemAt(id);
        return at ? pressAt({ x: Math.round(at.x + at.width / 2), y: Math.round(at.y + at.height / 2) }) : null;
    };
    const itemNow = async (id) => {
        if (host === 'swift') {
            const item = (await seatBar()).items.find((each) => each.id === id);
            return item ? { name: item.name, disabled: item.disabled } : null;
        }
        for (const each of await pages('about:blank')) {
            const item = await each.evaluate(`(() => {
                const item = document.querySelector(${JSON.stringify(itemSelector(id))});
                return item && { name: item.getAttribute('aria-label'), disabled: item.disabled };
            })()`);
            if (item) return item;
        }
        return null;
    };
    const leaves = async () => {
        await seat?.leaves();
        seat = null;
    };
    return { barPage, capsuleNow, countedWide, pressItem, itemNow, itemAt, leaves, seated };
}

// The desktop and the shipped apps, as a person walks through them from the app's start. `logged()` is the app's log so
// far; `home` the app's folder; `id` the id it runs under; `local` the local seat, `desktop` the desktop's page.
// Whether the line of the window `read` that `pattern` finds is of a document listed as an overlay: a document is
// numbered as a seat is first told of it.
function inOverlay(read, pattern) {
    const lines = read.split('\n');
    const overlays = lines
        .filter((line) => /^\s*document \d+ overlay\b/.test(line))
        .map((line) => line.trim().split(' ')[1]);
    const ref = lines
        .find((line) => pattern.test(line))
        ?.trim()
        .split(' ')
        .at(-1);
    return !!ref && overlays.includes(ref.split('.')[0]);
}

async function walk({
    page,
    pageById,
    pages,
    overlayOf,
    compose,
    targets,
    mouse: mouseIn,
    laid: laidTrees,
    load,
    drop,
    drag,
    keyWindow,
    modRuns,
    downloaded,
    menuRoles,
    systemNotifications,
    webPage,
    thrown,
    logged,
    home,
    files,
    id: appId,
    check: checked,
    local,
    strip,
    desktopKey,
    endDesktop,
    endCore,
    host,
    surfacePicture,
    surfaceKill,
    mouseAt,
    putInput,
    panels,
}) {
    const { laidNow, desktopLaid, pageAt, windowsNow, keyMod, windowOf, show, open, desktopShot } = local;
    const { stagePicture } = local;
    // A check that fails while `notYet` names what the native host has not drawn yet says so first in its detail.
    let notYet = '';
    const check = (name, ok, detail = '') => checked(name, ok, !ok && notYet ? `${notYet}; ${detail}` : detail);
    // The apps as `shell.mods.list()` answers them to the window probe, `{ id, open, attention }` each, in order.
    const appsNow = async () => {
        const probe = await page('deckit://window-probe.mod');
        const marks = 'document.documentElement.dataset';
        await probe?.evaluate(`delete ${marks}.apps; document.dispatchEvent(new CustomEvent('test-apps'))`);
        return JSON.parse((await until(() => probe?.evaluate(`${marks}.apps`), 3000)) || '[]');
    };
    const asksAttention = async (id) => !!(await appsNow()).find((item) => item.id === id)?.attention;
    // What the strip over the desktop holds: nothing but the host's controls.
    const stripText = async () => (await strip())?.text ?? null;
    // The host's stage, bottom to top, `{ id, url, name, opener, rect }` each; and whether the window probe's main
    // process module finds the window its page is shown in.
    const stackNow = async () =>
        ((await desktopLaid())?.pages || []).map(({ id, url, name, opener, rect }) => ({
            id,
            url,
            name,
            opener,
            rect,
        }));
    const probeFinds = async () => {
        const probe = await page('deckit://window-probe.mod');
        await probe?.evaluate(
            `delete document.documentElement.dataset.found; document.dispatchEvent(new CustomEvent('test-stack'))`
        );
        return (
            (await until(
                async () => (await probe?.evaluate('document.documentElement.dataset.found')) || false,
                4000
            )) === 'true'
        );
    };
    const namesOf = (stack) => stack.map(({ url, name }) => name || url.replace(/\/$/, ''));
    // The pages of the host's stage from the bottom, as `layers` has them; the materials laid among them left out.
    const layersNow = async () =>
        ((await desktopLaid())?.layers ?? [])
            .filter(({ material }) => !material)
            .map((layer) => ({ url: '', ...layer }));
    // Where the content of each window, back to front, is in `layers`, -1 where it is not.
    const contentsAt = async (layers) =>
        (await windowsNow()).map(({ content }) => layers.findIndex(({ id }) => String(id) === String(content)));
    // Whether a layer is the overlay of mod `mod`, or its page, by the id the host gives it or its name and url.
    const isOverlay = (layer, mod) =>
        String(layer?.id) === `${mod}/deckit-overlay` ||
        (layer?.name === 'deckit-overlay' && String(layer.opener).startsWith(`deckit://${mod}.mod`));
    const isModPage = (layer, mod) =>
        !isOverlay(layer, mod) && (String(layer?.id) === mod || String(layer?.url).startsWith(`deckit://${mod}.mod`));

    // Only the background mods, and the mods whose interfaces they use, run as the app starts, Calendar among them and
    // Settings for it, with no window open. The shipped apps and the window probe are each opened as a person opens
    // one, the Editor last, so it is in front. The region parent is opened from the Mods mod. The region child comes as
    // its parent places it, the test's own mods are opened as a person opens them, and the rest run as their work asks
    // for them.
    // The pages are read until the background mods' are among them.
    // On the native host Notifications is a native mod, with no page: it runs where the bar's item counts the record
    // seeded, which only the running owner of deckit/notifications sets.
    // A native mod, which has no page, runs where the driver reads its run as running.
    let launchedAtStart = [];
    let nativeAtStart = [];
    const runsAtStart = (id) =>
        nativeAtStart.includes(id) || launchedAtStart.some((url) => url.startsWith(`deckit://${id}.mod`));
    const { capsuleNow, countedWide, pressItem, itemNow, itemAt, leaves, seated } = statusBar({
        pages,
        desktopLaid,
        home,
        host,
        pressAt: local.pressAt,
    });
    if (host === 'swift') {
        local.pressesBar(pressItem);
        local.readsSwitcher({
            desktop: async () => (await seated()).as('read', 'desktop'),
            window: async (id) => (await seated()).as('read', 'window', id),
            node: async (ref) => (await seated()).as('read', 'node', ref),
            key: (key, code, modifiers = 0) => desktopKey(key, code, modifiers),
        });
    }
    const notificationsItem = async () => (await itemNow('notifications'))?.name ?? null;
    let notificationsRuns = false;
    await until(async () => {
        launchedAtStart = (await targets()).map(({ url }) => url);
        const runs = host === 'swift' ? await modRuns() : [];
        nativeAtStart = (Array.isArray(runs) ? runs : [])
            .filter(({ state }) => state === 'running')
            .map(({ mod }) => mod);
        notificationsRuns =
            host === 'swift'
                ? (await notificationsItem()) === `Notifications, ${NOTED.length}`
                : runsAtStart('notifications');
        return (
            notificationsRuns &&
            [host === 'swift' ? [] : ['switcher'], 'calendar', 'settings'].flat().every(runsAtStart)
        );
    });
    // On the native host the Switcher has no page: it runs where the core's runs, as the driver reads them, say so.
    let switcherRead = null;
    const switcherRuns =
        host === 'swift'
            ? await until(async () => {
                  const read = await modRuns();
                  switcherRead = JSON.stringify(read).slice(0, 200);
                  const run = (Array.isArray(read) ? read : []).find(({ mod }) => mod === 'switcher');
                  return run?.state === 'running' && `switcher ${run.state}`;
              }, 5000)
            : launchedAtStart.some((url) => url.startsWith('deckit://switcher.mod')) && launchedAtStart.join(' ');
    check(
        'a background mod runs as the app starts',
        !!switcherRuns,
        String(switcherRuns || switcherRead || launchedAtStart.join(' '))
    );
    check(
        'Notifications, the owner of deckit/notifications, runs as the app starts',
        notificationsRuns,
        JSON.stringify({ item: await notificationsItem(), pages: launchedAtStart })
    );
    check(
        'a mod that is not a background mod does not run as the app starts',
        !launchedAtStart.some((url) => url.startsWith('deckit://editor.mod')),
        launchedAtStart.join(' ')
    );
    await sleep(1000);
    const windowsAtLaunch = await windowsNow();
    check(
        'the desktop starts with no window, no app open while Calendar and Settings run, its strip an empty bar that ' +
            'drags the window',
        windowsAtLaunch.length === 0 && ['calendar', 'settings'].every(runsAtStart) && (await stripText()) === '',
        JSON.stringify({ windows: windowsAtLaunch.map(({ mod }) => mod), strip: await stripText(), launchedAtStart })
    );
    // The status bar: a capsule 28 high in the host's bar, 8 in from its right end and centred on it, one button an
    // item in its document, 24 high, the Switcher's the leftmost, then the Spaces item named with the space it says, and
    // the clock's the rightmost, its label wider than a glyph's item.
    const screenWidth = (await desktopLaid())?.rect.width;
    const capsule =
        (await until(async () => {
            const now = await capsuleNow();
            return now.bar && now.clock && now.clock.width > 32 && now;
        }, 8000)) || (await capsuleNow());
    check(
        'the status bar stands at the top right of the host bar, the clock an item in it',
        (({ bar, name, clock }) =>
            bar?.height === 28 &&
            bar.y === 12 &&
            bar.x + bar.width === screenWidth - 8 &&
            name === 'Status Bar' &&
            /^Clock, \S/.test(clock?.name ?? '') &&
            clock.height === 24 &&
            clock.y === 2 &&
            capsule.fixed?.x === 2 &&
            capsule.items.map(({ id }) => id).join() === 'switcher,spaces,notifications,clock' &&
            capsule.items[0].name === 'Switcher' &&
            capsule.items[1].name === 'Spaces, Desktop' &&
            capsule.items[2].name === 'Notifications, 2' &&
            clock.x + clock.width === bar.width - 2)(capsule),
        JSON.stringify({ ...capsule, screenWidth })
    );
    // The Switcher's item in the status bar opens its list, and a press on an app's Show row there opens the app as
    // the person opens it: one that does not run launches, its window in front as the key window.
    await show('finder');
    check(
        "a press on an app's Show row in the Switcher, opened by its item in the status bar, launches it, its window " +
            'in front as the key window',
        (await keyMod()) === 'finder',
        JSON.stringify({ windows: await windowsNow(), picked: local.picked() })
    );
    const shownAsOpened = [];
    for (const id of [...SHIPPED, PROBE]) {
        if (id === 'editor' || id === 'finder') continue;
        await show(id);
        if (runsAtStart(id)) shownAsOpened.push(`${id} ${(await keyMod()) === id ? 'key' : 'none'}`);
        await sleep(300);
    }
    check(
        'an app that ran with no window from the start shows its window as the key window as it is opened',
        ['calendar', 'settings'].every((id) => shownAsOpened.includes(`${id} key`)) &&
            shownAsOpened.every((one) => one.endsWith(' key')),
        shownAsOpened.join()
    );
    // The UI Playground as the person meets it, read by a seat and pressed and typed in by the local seat: its
    // listbox "Parts" holds a group named for each group of parts, each part an option named for it; what is typed in
    // its textbox narrows the list, and an option pressed shows its part on the right under a heading of its name.
    // Electron reads its web side, the native host its native side.
    await show('playground');
    const playgroundSeat = await sitting(home, 'playground-reader', 'Playground Reader');
    // Each line of the playground window's reading, `{ role, name, states, ref }`, and the groups and options of its
    // listbox, each `{ name, options }`, an option `{ name, selected, ref }`.
    const playgroundLines = async () => {
        const id = (await windowsNow()).find(({ mod }) => mod === 'playground')?.id;
        if (id === undefined) return [];
        return seatLines(playgroundSeat.as('read', 'window', `w${id}`));
    };
    // Every group of the list read so far by its name, with the names of the options read in it: a group holding no
    // option is a demo's on the right.
    const playgroundSeen = new Map();
    const playgroundGroups = async () => {
        const groups = [];
        for (const line of await playgroundLines()) {
            if (line.role === 'group') groups.push({ name: line.name, options: [] });
            if (line.role === 'option' && groups.length) {
                const selected = /\[[^\]]*\bselected\b/.test(line.states);
                groups.at(-1).options.push({ name: line.name, selected, ref: line.ref });
            }
        }
        for (const { name, options } of groups.filter((group) => group.options.length)) {
            const seen = playgroundSeen.get(name) ?? new Set();
            for (const option of options) seen.add(option.name);
            playgroundSeen.set(name, seen);
        }
        return groups;
    };
    const playgroundOptions = async () => (await playgroundGroups()).flatMap(({ options }) => options);
    // The line `role` named `name` (any where none is given) pressed at the middle of its rect by the local seat.
    const playgroundPress = async (role, name) => {
        const line = (await playgroundLines()).find(
            (each) => each.role === role && (name == null || each.name === name)
        );
        const read = line ? playgroundSeat.as('read', 'node', line.ref).split('\n')[0] : '';
        const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(read) ?? [];
        if (x === undefined) return false;
        await local.pressAt({ x: +x + Math.round(width / 2), y: +y + Math.round(height / 2) });
        return true;
    };
    // `text` typed in the search, emptied first by its button "Clear".
    const playgroundSearch = async (text) => {
        if (await playgroundPress('button', 'Clear')) await sleep(200);
        await playgroundPress('textbox');
        await until(
            async () =>
                (await playgroundLines()).some((line) => line.role === 'textbox' && /\bfocused\b/.test(line.states)),
            2000
        );
        if (host === 'swift') await local.typed(text);
        else await (await windowOf('playground'))?.type(text);
    };
    // The part named `name` pressed in the list, and the heading the right shows then, or null.
    const playgroundPick = async (name) => {
        await playgroundPress('option', name);
        const shown = async () =>
            (await playgroundLines()).some((line) => line.role === 'heading' && line.name === name);
        return until(shown, 3000);
    };
    const playgroundAll =
        (await until(async () => (await playgroundGroups()).length && playgroundGroups(), 5000)) || [];
    // Every part its catalogue holds with its group, as a seat reads only the rows on the screen: the web catalogue's
    // on Electron, the native one's on the native host.
    const playgroundFolder = path.join(__dirname, '..', '..', 'deckit', 'mods', 'playground');
    const catalogue =
        host === 'swift'
            ? [
                  ...fs
                      .readFileSync(
                          path.join(playgroundFolder, 'Sources/PlaygroundMod/PlaygroundCatalogue.swift'),
                          'utf8'
                      )
                      .matchAll(/^\s*name: "([^"]+)",$[\s\S]*?^\s*group: \.(\w+),?$/gm),
              ].map(([, name, group]) => ({ name, group }))
            : require(path.join(playgroundFolder, 'src/catalogue/catalogue.js')).PARTS;
    const allParts = catalogue.map(({ name }) => name);
    const listedFirst = playgroundAll.flatMap(({ options }) => options).length;
    const sought = playgroundAll.at(-1)?.options.at(-1)?.name ?? '';
    await playgroundSearch(sought);
    const narrowed =
        (await until(async () => {
            const names = (await playgroundOptions()).map((option) => option.name);
            return names.includes(sought) && names.length < listedFirst && names;
        }, 3000)) || (await playgroundOptions()).map((option) => option.name);
    check(
        "typing a part's name in the UI Playground's search narrows its list to that part",
        narrowed.includes(sought) && narrowed.length < listedFirst,
        JSON.stringify({ sought, narrowed })
    );
    const pickedShown = !!(await playgroundPick(sought));
    const pickedRow = (await playgroundOptions()).find((option) => option.name === sought);
    check(
        'a part picked in the UI Playground shows on its right under a heading of its name, its option selected',
        pickedShown && !!pickedRow?.selected,
        JSON.stringify({ sought, pickedShown, pickedRow })
    );
    // Every part, found by its name and picked in turn, shows under its heading with no notice that it could not be
    // drawn.
    const partsFailing = [];
    for (const name of allParts) {
        await playgroundSearch(name);
        await until(async () => (await playgroundOptions()).some((option) => option.name === name), 3000);
        const shown = await playgroundPick(name);
        const read = await playgroundLines();
        const failed = read.find((line) => /could not be drawn/.test(line.name));
        const search = read.find((line) => line.role === 'textbox');
        const heading = read.find((line) => line.role === 'heading')?.name;
        const missed = `no heading (search${search?.states}, heading "${heading}")`;
        if (!shown || failed) partsFailing.push(`${name}: ${failed ? failed.name : missed}`);
    }
    // The list read on the screen at its opening, and over the walk, as each search brings its part's group on the
    // screen: every group of the catalogue, each holding its parts.
    const groupsRead = [...playgroundSeen].map(([name, options]) => `${name} ${options.size}`);
    const partsRead = [...playgroundSeen.values()].flatMap((options) => [...options]);
    check(
        'the UI Playground opens from its app, its list reading each group of parts, each holding its parts',
        playgroundAll.length > 0 &&
            playgroundAll.every(({ name, options }) => name && options.length) &&
            playgroundSeen.size === new Set(catalogue.map(({ group }) => group)).size &&
            allParts.every((name) => partsRead.includes(name)),
        JSON.stringify({ first: playgroundAll.map(({ name, options }) => `${name} ${options.length}`), groupsRead })
    );
    check(
        'every part of the UI Playground, picked in turn, shows with no failure notice',
        allParts.length > 20 && partsFailing.length === 0,
        `${allParts.length} parts; ${partsFailing.join('; ')}`.slice(0, 600)
    );
    // The web view's popover floats over its page on each host, read by its seat, and a press on the page puts it away.
    await playgroundSearch('Web view');
    await until(async () => (await playgroundOptions()).some((option) => option.name === 'Web view'), 3000);
    await playgroundPick('Web view');
    const aboutLine = async () =>
        (await playgroundLines()).find((line) => line.role === 'dialog' && line.name === 'About the page');
    await until(async () => (await playgroundLines()).some((line) => line.name === 'About the page'), 5000);
    await playgroundPress('button', 'About the page');
    const about = await until(aboutLine, 3000);
    const aboutRead = about ? playgroundSeat.as('read', 'node', about.ref).split('\n')[0] : '';
    const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(aboutRead) ?? [];
    const pagePoint = x !== undefined ? { x: +x + Math.round(width / 2), y: +y + +height + 50 } : null;
    const pagePressed = pagePoint && (await local.pressAt(pagePoint));
    const putAway = !!pagePoint && !!(await until(async () => !(await aboutLine()), 3000));
    check(
        "the web view's popover reads over its page, and a press on the page puts it away",
        !!about && !pagePressed?.missed && putAway,
        JSON.stringify({ about: aboutRead, at: pagePoint, missed: pagePressed?.missed, putAway })
    );
    await playgroundSeat.rises();
    await sleep(3000);
    // The Mods mod lists every app, and opens one.
    await show('mods');
    const allMods = await windowOf('mods');
    const gridIds = `[...document.querySelectorAll('.mods-item')].map((item) => item.dataset.modId)`;
    // On the native host the Mods window is read and pressed as a seat does: a list "Mods" whose items are each a
    // button named for its mod, a textbox "Search" with its button "Clear". Electron reads its web mod's page.
    const modsSeat = host === 'swift' ? await sitting(home, 'mods-reader', 'Mods Reader') : null;
    const modNames = {
        editor: 'Editor',
        switcher: 'Switcher',
        'region-parent': 'Region Parent',
        'region-child': 'Region Child',
        [PROBE]: 'Window Probe',
    };
    // Each line of the Mods window's reading, `{ role, name, states, ref }`.
    const modsLines = async () => {
        const id = (await windowsNow()).find(({ mod }) => mod === 'mods')?.id;
        return seatLines(modsSeat.as('read', 'window', `w${id}`));
    };
    const modsRef = async (role, name) =>
        (await modsLines()).find((line) => line.role === role && line.name === name)?.ref;
    // The ids of the mods the Mods window lists, in order: a seat reads each item's button by its mod's name.
    const modsListed = async () => {
        if (!modsSeat) return (await allMods?.evaluate(gridIds)) || [];
        const lines = await modsLines();
        return lines
            .filter((line, at) => line.role === 'button' && lines[at - 1]?.role === 'listitem')
            .map(({ name }) => Object.keys(modNames).find((id) => modNames[id] === name) ?? name);
    };
    const grid = await until(async () => {
        const listed = await modsListed();
        return listed.length && listed;
    });
    check(
        'the Mods mod lists every app, and no accessory',
        Array.isArray(grid) &&
            ['region-parent', 'window-probe', 'editor'].every((id) => grid.includes(id)) &&
            !['region-child', 'switcher'].some((id) => grid.includes(id)),
        JSON.stringify(grid)
    );
    if (modsSeat) {
        modsSeat.as('press', await modsRef('textbox', 'Search'));
        modsSeat.as('type', 'probe');
    } else
        await allMods?.evaluate(`(() => {
            const field = document.querySelector('.mods-search input');
            field.value = 'probe';
            field.dispatchEvent(new Event('input'));
        })()`);
    const searched = modsSeat
        ? (await until(async () => ((await modsListed()).includes('editor') ? false : modsListed()), 4000)) ||
          (await modsListed())
        : await allMods?.evaluate(gridIds);
    check(
        'the Mods mod finds a mod by its name, best first',
        searched?.[0] === 'window-probe' && !searched.includes('editor'),
        JSON.stringify(searched)
    );
    await allMods?.shot('mods');
    if (modsSeat) {
        modsSeat.as('press', await modsRef('button', 'Clear'));
        const item = await until(() => modsRef('button', modNames['region-parent']), 4000);
        modsSeat.as('press', item);
        await modsSeat.rises();
    } else {
        await allMods?.evaluate(`document.querySelector('.mods-search .deckit-field-clear')?.click()`);
        await local.openFromMods('region-parent');
    }
    await until(() => page('deckit://region-parent.mod'), 4000);
    await sleep(300);
    const parentRuns = await until(async () => (await appsNow()).find(({ id }) => id === 'region-parent')?.open, 4000);
    check('a mod opened from the Mods mod runs, its app marked open', parentRuns, JSON.stringify(await appsNow()));
    // The test's mods that no work asks for are opened as a person opens such a mod, from the window probe's page;
    // the owners of the interfaces they use launch with them.
    const probePage = await until(() => page('deckit://window-probe.mod'), 4000);
    await probePage?.evaluate(
        `document.dispatchEvent(new CustomEvent('test-load', { detail: ${JSON.stringify(OPENED)} }))`
    );
    const loaded = await until(
        async () => (await probePage?.evaluate('document.documentElement.dataset.loaded')) || false,
        8000
    );
    check(
        'a mod runs as the person opens it, with the owners of the interfaces it uses',
        loaded === OPENED.join() && !!(await page('deckit://broker-provider.mod')),
        loaded
    );
    // A mod's own page asks nothing of a seat: its dialog is refused at once, and one that waited loses the race.
    const confirmed = await Promise.race([probePage?.evaluate('confirm("x")'), sleep(2000).then(() => 'waited')]);
    check("a mod's own page's confirm answers false at once", confirmed === false, String(confirmed));
    await show('editor');
    await until(async () => (await keyMod()) === 'editor', 6000);
    await sleep(3000);
    for (const target of await targets()) if (target.url.startsWith('deckit://')) await page(target.url);
    try {
        const editorPage = await page('deckit://editor.mod');
        const editor = await windowOf('editor');
        check('editor view up', editorPage && editor);
        const windowsAtStart = await windowsNow();
        check(
            "the Editor's window is in front as the key window",
            windowsAtStart.at(-1)?.mod === 'editor' &&
                windowsAtStart.filter(({ key }) => key).length === 1 &&
                windowsAtStart.at(-1).key,
            JSON.stringify(windowsAtStart.map(({ mod, key }) => mod + (key ? ' key' : '')))
        );
        // Every app mod, the shipped ones and the test's, the surface probe among them on the native host, open or not,
        // and no accessory, each open marked.
        const apps = await appsNow();
        const ids = apps.map(({ id }) => id);
        check(
            `the apps are the ${SHIPPED.length} shipped and the ${TEST_APPS} of the test's, and no accessory`,
            ids.length === SHIPPED.length + TEST_APPS + (host === 'swift' ? 1 : 0) &&
                [...SHIPPED, PROBE, 'region-parent', 'window-user', 'web-user', PARTS, BROKEN].every((id) =>
                    ids.includes(id)
                ) &&
                !['deckit', 'switcher', 'notifications', 'region-child'].some((id) => ids.includes(id)),
            JSON.stringify(ids)
        );
        check(
            'each app with a window open is marked open',
            ['editor', 'finder', 'note', 'region-parent'].every((id) => apps.find((app) => app.id === id)?.open),
            JSON.stringify(apps)
        );

        // A running app opened again brings its window front as the key window; the others stay open behind it.
        await show('finder');
        const finderFront = await windowsNow();
        check(
            'picking Finder in the Switcher brings its window front as the key window',
            finderFront.at(-1)?.mod === 'finder' && finderFront.at(-1).key,
            JSON.stringify(finderFront.map(({ mod, key }) => mod + (key ? ' key' : '')))
        );
        check(
            "picking Finder leaves the Editor's window open behind it",
            finderFront.some(({ mod, key }) => mod === 'editor' && !key),
            ''
        );
        // A press in a window behind brings it front as the key window.
        await editor.press('.cm-content');
        const pressedFront = await until(async () => (await keyMod()) === 'editor', 3000);
        check(
            'a press in a window behind brings it front as the key window',
            pressedFront && (await windowsNow()).at(-1)?.mod === 'editor',
            await keyMod()
        );

        // What has the keyboard, for a check of the switcher to say as it fails: the time, the rows `list` shows, the
        // windows of the host app's the switcher's page is laid in, which window of the app's is key, `desktop`,
        // `switcher`, another's id, or `none` where the app has none and another app has the keyboard, and the mod of
        // the desktop's key window.
        const keyboardNow = async (list) => {
            const [laid, key] = [await laidNow(), await keyWindow()];
            const holding = (test) =>
                laid.filter(({ stages }) => stages.some(({ pages: each }) => each.some(test))).map(({ id }) => id);
            const own = holding(({ opener }) => opener.startsWith('deckit://switcher.mod'));
            const where = holding(({ url }) => url.startsWith('deckit://desktop')).includes(key) ? 'desktop' : key;
            return {
                at: new Date().toISOString(),
                rows:
                    (await list?.evaluate(`document.querySelectorAll('.switcher-row, .switcher-cell').length`)) ?? null,
                windows: own,
                key: key === null ? 'none' : own.includes(key) ? 'switcher' : where,
                mod: await keyMod(),
            };
        };
        // On the native host the chord is the local seat's keys and the list is read as a seat reads it, then put
        // away; the checks of its page are the web's.
        const chordOpens = async () => {
            await desktopKey(' ', 'Space', ALT);
            const read = await until(async () =>
                (await local.switcherRead())?.rows.some(({ name }) => name === 'More')
            );
            await local.switcherAway();
            return !!read;
        };
        const opensOnChord = host === 'swift' && (await chordOpens());
        if (host !== 'swift') await editor.key(' ', 'Space', ALT, 32);
        const switcherPage = host === 'swift' ? null : await until(() => page('deckit://switcher.mod'));
        // The switcher is a quick pick, a layer: drawn in its page's overlay, which has the keys while it is open.
        const switcher = switcherPage && (await until(() => overlayOf(switcherPage)));
        await until(async () => /Notes/.test((await switcher?.evaluate('document.body.innerText')) || ''));
        check('switcher opens on its chord', switcher || opensOnChord);
        if (switcher) {
            // Its window is an overlay one, a window of the host app's of its own, never on the desktop.
            const floating = await until(async () => {
                const host = (await laidNow()).filter(({ stages }) =>
                    stages.some(({ pages: laid }) =>
                        laid.some(({ opener }) => opener.startsWith('deckit://switcher.mod'))
                    )
                );
                return host.length && host;
            }, 2000);
            const desktopWindow = (await laidNow()).find(({ stages }) =>
                stages.some(({ pages: laid }) => laid.some(({ url }) => url.startsWith('deckit://desktop')))
            );
            check(
                "the switcher's window is an overlay one, in a window of the host app's of its own",
                floating &&
                    floating.every(({ id }) => id !== desktopWindow?.id) &&
                    !(await windowsNow()).some(({ mod }) => mod === 'switcher'),
                JSON.stringify(floating && floating.map(({ id, width, height }) => ({ id, width, height })))
            );
            const items = await switcher.evaluate(`document.body.innerText`);
            check('switcher lists mods', /Notes/.test(items || ''), String(items).slice(0, 200));
            // The row of apps over the list: its first five apps, each a mod's cell, and the cell that turns it.
            const appsRow = await switcher.evaluate(`[...document.querySelectorAll('.switcher-apps-row .switcher-cell')]
                .map((cell) => cell.dataset.modId ?? cell.textContent.trim())`);
            check(
                "the switcher's apps row lays five apps and the cell that turns it, More",
                appsRow?.length === 6 && appsRow.indexOf('More') === 5 && new Set(appsRow).size === 6,
                JSON.stringify(appsRow)
            );
            // An app's cell in the row over the list shows its app icon; an action that gives no icon, under its
            // mod's heading, leads with the Switcher's own action glyph.
            const leads = await switcher.evaluate(`(() => {
                const rows = [...document.querySelectorAll('.switcher-row')];
                const bare = rows.find((row) => row.querySelector('.switcher-glyph[data-action] svg'));
                const glyph = bare?.querySelector('.switcher-glyph');
                return {
                    bare: !!bare && !glyph.querySelector('.deckit-app-icon'),
                    cell: !!document.querySelector('.switcher-cell[data-mod-id] .deckit-app-icon'),
                };
            })()`);
            check(
                "an action with no icon leads with the Switcher's action glyph, an app's cell with its app icon",
                leads?.bare && leads.cell,
                JSON.stringify(leads)
            );
            await switcher.shot('switcher');
            const activeLabel = `document.querySelector('[data-active] .switcher-label')?.textContent`;
            const first = await switcher.evaluate(activeLabel);
            await switcher.key('ArrowDown', 'ArrowDown', 0, 40);
            await sleep(200);
            const second = await switcher.evaluate(activeLabel);
            await switcher.key('ArrowUp', 'ArrowUp', 0, 38);
            await sleep(200);
            const third = await switcher.evaluate(activeLabel);
            check(
                'arrows move the active row',
                first && second && first !== second && third === first,
                `${first} -> ${second} -> ${third}`
            );
            // Command's own key down alone shows the number it takes each of the first rows by, and up hides them.
            const numbersNow = `[...document.querySelectorAll('.switcher-row[data-numbers] .switcher-number')]
                .filter((one) => one.getClientRects().length).map((one) => one.textContent)`;
            await switcher.key('', 'MetaLeft', 0, 'down');
            const held = await until(async () => {
                const numbers = (await switcher.evaluate(numbersNow)) ?? [];
                return numbers.length > 0 && numbers;
            }, 2000);
            await switcher.key('', 'MetaLeft', 0, 'up');
            const letGo = !!(await until(async () => (await switcher.evaluate(numbersNow))?.length === 0, 2000));
            check(
                "the switcher's rows show the numbers Command takes them by while it is held, not once let go",
                !!held && held[0] === '⌘1' && letGo,
                JSON.stringify({ held, letGo })
            );
            const heading = await switcher.evaluate(`(() => {
                const made = document.querySelector('.switcher-heading');
                const bottom = made?.getBoundingClientRect().bottom;
                const rows = [...document.querySelectorAll('.switcher-row')];
                return made && {
                    label: made.textContent.trim(),
                    over: rows.some((row) => row.getBoundingClientRect().top >= bottom - 1),
                };
            })()`);
            check(
                "the switcher's list lays a heading over the rows under it",
                !!heading?.label && heading.over,
                JSON.stringify(heading)
            );
            // After the arrows, as the seat's last move lands on the list and points a row's cell there. Its field is
            // its drag region: a seat's press on it, moved and let go, drags its window live, by what
            // the pointer went from the press; a double click on it leaves the window where it is, an overlay having
            // no title bar. The page tells the drag after the press, so the moves go on until the window follows.
            {
                const frameNow = async () =>
                    (await panels()).find(({ kind, mod }) => kind === 'overlay' && mod === 'switcher')?.rect ?? null;
                const field = await switcher.evaluate(`(() => {
                    const rect = document.querySelector('.deckit-quick-pick-field')?.getBoundingClientRect();
                    return rect && { x: Math.round(rect.x + rect.width / 2), y: Math.round(rect.y + rect.height / 2) };
                })()`);
                const pointer = (type, at, more = {}) =>
                    putInput(switcher.id, { event: 'pointer', type, ...at, source: 'seat-a', ...more });
                const movedFrom = (from, by) => async () => {
                    const frame = await frameNow();
                    const off = frame && { x: frame.x - from.x, y: frame.y - from.y };
                    return off && (by ? Math.abs(off.x - by.x) + Math.abs(off.y - by.y) <= 2 : off.x || off.y) && off;
                };
                const drag = async (step) => {
                    const from = await frameNow();
                    const at = (count) => ({ x: field.x + step.x * count, y: field.y + step.y * count });
                    await pointer('down', field);
                    let live = null;
                    for (let count = 1; count <= 20 && !live; count++) {
                        await pointer('move', at(count), { buttons: [0] });
                        live = await until(movedFrom(from), 150);
                    }
                    await pointer('move', at(25), { buttons: [0] });
                    await pointer('up', at(25));
                    const by = { x: step.x * 25, y: step.y * 25 };
                    return { from, live, by, end: await until(movedFrom(from, by), 2000), frame: await frameNow() };
                };
                const there = field && (await frameNow()) && (await drag({ x: 4, y: 3 }));
                check(
                    "the switcher's field drags its window by a seat's press, live, by the pointer's way",
                    there && there.live && there.end,
                    JSON.stringify({ field, there })
                );
                if (there) {
                    const before = await frameNow();
                    for (const count of [1, 2]) {
                        await pointer('down', field, { count });
                        await pointer('up', field, { count });
                    }
                    const moved = await until(movedFrom(before), 400);
                    check(
                        "a double click on the switcher's field leaves its window where it is",
                        before &&
                            !moved &&
                            (await switcher.evaluate(
                                `document.querySelectorAll('.switcher-row, .switcher-cell').length`
                            )),
                        JSON.stringify({ before, moved, after: await frameNow() })
                    );
                    const back = await drag({ x: -4, y: -3 });
                    check(
                        "the switcher's field drags its window back",
                        back.end && Math.abs(back.frame.x - there.from.x) + Math.abs(back.frame.y - there.from.y) <= 2,
                        JSON.stringify({ was: there.from, back })
                    );
                }
            }
            const asOpen = await keyboardNow(switcher);
            await switcher.type('Notes');
            // The cell of the app typed is the one picked once the row ranked the apps by it.
            const picked = await until(
                () =>
                    switcher.evaluate(
                        `document.querySelector('.switcher-cell[data-active]')?.dataset.modId === 'note'`
                    ),
                4000
            );
            const asTyped = picked ? null : await keyboardNow(switcher);
            await switcher.shot('switcher-typed');
            await switcher.key('Enter', 'Enter', 0, 13);
            await until(async () => (await keyMod()) === 'note', 4000);
            check(
                'switcher shows Notes',
                (await keyMod()) === 'note',
                `${picked}: ${await keyMod()} key ${JSON.stringify({ asOpen, asTyped })}`
            );
            // It goes as the mod it showed takes the keyboard, which no page of an app in the background has: put
            // away by its key here.
            const rows = `document.querySelectorAll('.switcher-row, .switcher-cell').length`;
            if (await switcher.evaluate(rows)) await switcher.key('Escape', 'Escape', 0, 27);
            await until(async () => (await switcher.evaluate(rows)) === 0, 3000);

            // Opened by the machine's press on the bar's item, the switcher has the keyboard, and goes as it does
            // from its chord: by Escape, and as its window resigns key to a press on the desktop where no window lies.
            const machinePress = async (at) => {
                for (const type of ['down', 'up']) await mouseAt(type, at);
            };
            const listed = async () => (await (await overlayOf(switcherPage))?.evaluate(rows)) ?? 0;
            const openedByBar = async () => {
                const { bar, items } = await capsuleNow();
                const item = items.find(({ id }) => id === 'switcher');
                const at = bar && item && { x: bar.x + item.x + item.width / 2, y: bar.y + item.y + item.height / 2 };
                if (at) await machinePress(at);
                const shown = !!(await until(async () => (await listed()) > 0, 5000));
                const keyed = await until(
                    async () => (await keyboardNow(await overlayOf(switcherPage))).key === 'switcher',
                    3000
                );
                return { at, shown, keyed: !!keyed, keyboard: await keyboardNow(await overlayOf(switcherPage)) };
            };
            const byBar = await openedByBar();
            check(
                "the switcher opened by the machine's press on the bar's item has the keyboard",
                byBar.shown && byBar.keyed,
                JSON.stringify(byBar)
            );
            if (byBar.keyed) await (await overlayOf(switcherPage))?.key('Escape', 'Escape', 0, 27);
            const escaped = !!(await until(async () => (await listed()) === 0, 3000));
            check('the switcher opened from the bar goes by Escape', byBar.keyed && escaped, String(await listed()));
            // A point of the desktop no window or panel window lies on, under the bar.
            const bare = async () => {
                const { rect } = await desktopLaid();
                const taken = [...(await windowsNow()), ...(await panels())].map((one) => one.rect).filter(Boolean);
                const inside = (x, y) =>
                    taken.some((one) => x >= one.x && x < one.x + one.width && y >= one.y && y < one.y + one.height);
                for (let y = rect.height - 40; y > 60; y -= 40)
                    for (let x = 40; x < rect.width - 40; x += 40) if (!inside(x, y)) return { x, y };
                return null;
            };
            const again = await openedByBar();
            const outside = await bare();
            if (again.keyed && outside) await machinePress(outside);
            const pressedAway = !!(await until(async () => (await listed()) === 0, 3000));
            check(
                'the switcher opened from the bar goes as the machine presses the desktop outside it',
                again.keyed && outside && pressedAway,
                JSON.stringify({ again, outside, rows: await listed(), keyboard: await keyboardNow(null) })
            );
            if (await listed()) await (await overlayOf(switcherPage))?.key('Escape', 'Escape', 0, 27);
            await until(async () => (await listed()) === 0, 3000);
            // Its item toggles it: pressed again while it is open puts it away, the release does not show it again,
            // and pressed once more shows it. Opened a moment past the press outside, which put it away.
            await sleep(500);
            const onceMore = await openedByBar();
            if (onceMore.keyed) await machinePress(onceMore.at);
            const pressedShut = !!(await until(async () => (await listed()) === 0, 3000));
            await sleep(1000);
            const stays = (await listed()) === 0;
            const reopened = onceMore.keyed && stays ? await openedByBar() : null;
            check(
                "the switcher opened from the bar goes as the bar's item is pressed again, and shows on the next",
                onceMore.keyed && pressedShut && stays && !!reopened?.keyed,
                JSON.stringify({ onceMore, pressedShut, stays, reopened, keyboard: await keyboardNow(null) })
            );
            // Another item of the bar pressed while it is open takes the keyboard from it, which puts it away; what
            // that item shows goes by a press on the desktop.
            const { bar: capsule, items: laid } = await capsuleNow();
            const other = laid.find(({ id, width }) => id !== 'switcher' && width > 0);
            const otherAt = capsule &&
                other && { x: capsule.x + other.x + other.width / 2, y: capsule.y + other.y + other.height / 2 };
            if (reopened?.keyed && otherAt) await machinePress(otherAt);
            const byOther = !!(await until(async () => (await listed()) === 0, 3000));
            check(
                "the switcher opened from the bar goes as another of the bar's items is pressed",
                !!reopened?.keyed && !!otherAt && byOther,
                JSON.stringify({ other: other?.id, otherAt, rows: await listed(), keyboard: await keyboardNow(null) })
            );
            const away = await bare();
            if (away) await machinePress(away);
            if (await listed()) await (await overlayOf(switcherPage))?.key('Escape', 'Escape', 0, 27);
            await until(async () => (await listed()) === 0, 3000);
            await show('note');
            await until(async () => (await keyMod()) === 'note', 3000);
        }

        // On the native host the same, as a seat reads the Switcher's windows and the local seat acts: its keys, and
        // the machine's presses on the desktop and the bar.
        if (host === 'swift') {
            const read = () => local.switcherRead();
            const shown = async () => !!(await read());
            const named = (rows, name) => rows?.find(({ selected }) => selected)?.name ?? name;
            const desktopLine = async (id) =>
                (await (await seated()).as('read', 'desktop')).split('\n').find((each) => each.includes(` ${id} `));
            const keyed = async () => / \[[^\]]*\bkey local\b/.test((await desktopLine((await read())?.id)) || '');
            const opened = async () => {
                await desktopKey(' ', 'Space', ALT);
                // The row of apps over the list is laid: its first apps and the cell that turns it, "More".
                return until(async () => (await read())?.rows.some(({ name }) => name === 'More') && read(), 5000);
            };
            const list = await opened();
            check(
                "the switcher's window is an overlay one, in a window of the host app's of its own",
                !!list && !(await windowsNow()).some(({ mod }) => mod === 'switcher'),
                JSON.stringify({ line: list && (await desktopLine(list.id)), windows: await windowsNow() }).slice(
                    0,
                    200
                )
            );
            const names = (list?.rows ?? []).map(({ name }) => name);
            // The web's list reads a mod's heading; a seat reads the mods as the apps row lays them, five and "More".
            check('switcher lists mods', names.indexOf('More') === 5, names.join(', ').slice(0, 200));
            // The seat reads the row's cells as the list's first options, each by its name: five apps, then "More".
            const appsRow = names.slice(0, 6);
            check(
                "the switcher's apps row lays five apps and the cell that turns it, More",
                appsRow.indexOf('More') === 5 && appsRow.every(Boolean) && new Set(appsRow).size === 6,
                JSON.stringify(appsRow)
            );
            // A seat reads only the rows laid in the window: the action is found as a person finds it, by its name.
            const treeNow = async () =>
                (await read()) ? (await seated()).as('read', 'window', (await read()).id) : '';
            // A cell's icon is decorative, unread as the web's is: it is seen in the picture of the Switcher's window,
            // the square of its first cell's icon, laid at the cell's top, drawn and not blank.
            const cellDrawn = async () => {
                const now = await read();
                const ref = (await treeNow())
                    .split('\n')
                    .find((each) => each.trim().startsWith('option '))
                    ?.trim()
                    .split(' ')
                    .at(-1);
                const picture = now && ref && (await surfacePicture(`deckit-window-${now.id.slice(1)}`));
                if (typeof picture !== 'string') return { error: picture?.error ?? 'no picture', ref };
                const [, left, top, wide] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(
                    (await (await seated()).as('read', 'node', ref)).split('\n')[0]
                ) ?? ['', 0, 0, 0];
                const { width, height, pixels } = readPng(Buffer.from(picture, 'base64'));
                const scale = width / now.rect.width;
                const at = (x, y) => [...pixels.subarray((y * width + x) * 4, (y * width + x) * 4 + 4)];
                const cell = { x: (+left - now.rect.x) * scale, y: (+top - now.rect.y) * scale, width: +wide * scale };
                const ground = at(Math.round(cell.x + 2 * scale), Math.round(cell.y + 4 * scale));
                const side = Math.round(34 * scale);
                const from = { x: Math.round(cell.x + cell.width / 2 - side / 2), y: Math.round(cell.y + 21 * scale) };
                let inked = 0;
                for (let y = from.y; y < Math.min(from.y + side, height); y++)
                    for (let x = from.x; x < Math.min(from.x + side, width); x++)
                        if (at(x, y).some((byte, index) => Math.abs(byte - ground[index]) > 32)) inked++;
                return { inked: Math.round((100 * inked) / (side * side)), cell, ground };
            };
            const drawnCell = list ? await cellDrawn() : null;
            const cellLead = drawnCell?.inked >= 30;
            if (list) await local.typed('open folder');
            const folder = async () => (await read())?.rows.some(({ name }) => /Open Folder/.test(name));
            const bareLead = !!list && !!(await until(folder, 3000)) && /^\s*img "Action"/m.test(await treeNow());
            const leads = { bare: bareLead, cell: cellLead, drawn: drawnCell };
            if (list) {
                await local.switcherAway();
                await opened();
            }
            check(
                "an action with no icon leads with the Switcher's action glyph, an app's cell with its app icon",
                leads.bare && leads.cell,
                JSON.stringify(leads)
            );
            const first = named((await read())?.rows, null);
            await desktopKey('ArrowDown', 'ArrowDown');
            await sleep(200);
            const second = named((await read())?.rows, null);
            await desktopKey('ArrowUp', 'ArrowUp');
            await sleep(200);
            const third = named((await read())?.rows, null);
            check(
                'arrows move the active row',
                first && second && first !== second && third === first,
                `${first} -> ${second} -> ${third}`
            );
            // Command's own key down alone shows the number it takes each of the first rows by, read as its text, and
            // up hides them: the local seat's keyboard sends a modifier's key as the machine's does.
            const numbersRead = async () =>
                [...(await treeNow()).matchAll(/^\s*text "(⌘\d)"/gm)].map(([, number]) => number);
            await desktopKey('', 'MetaLeft', 0, 'down');
            const held = await until(async () => {
                const numbers = await numbersRead();
                return numbers.length > 0 && numbers;
            }, 2000);
            await desktopKey('', 'MetaLeft', 0, 'up');
            const letGo = !!(await until(async () => (await numbersRead()).length === 0, 2000));
            check(
                "the switcher's rows show the numbers Command takes them by while it is held, not once let go",
                !!held && held[0] === '⌘1' && letGo,
                JSON.stringify({ held, letGo })
            );
            // A heading is unread, as the web's is a line of its own no seat reads: it is seen in the picture of the
            // Switcher's window, drawn in the room between the row of apps and the first row under it. Each line of
            // that room is told from its own ground at its right end, where a heading's words never reach.
            const headingDrawn = async () => {
                const now = await read();
                const refs = (await treeNow())
                    .split('\n')
                    .filter((each) => each.trim().startsWith('option '))
                    .map((each) => each.trim().split(' ').at(-1));
                if (!now || refs.length < 7) return { error: 'no row under the apps', options: refs.length };
                const rectOf = async (ref) => {
                    const [, x, y, wide, high] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(
                        (await (await seated()).as('read', 'node', ref)).split('\n')[0]
                    ) ?? ['', 0, 0, 0, 0];
                    return { x: +x - now.rect.x, y: +y - now.rect.y, width: +wide, height: +high };
                };
                const cell = await rectOf(refs[5]);
                const row = await rectOf(refs[6]);
                const picture = await surfacePicture(`deckit-window-${now.id.slice(1)}`);
                if (typeof picture !== 'string') return { error: picture?.error ?? 'no picture', cell, row };
                const { width, height, pixels } = readPng(Buffer.from(picture, 'base64'));
                const scale = width / now.rect.width;
                const at = (x, y) => [...pixels.subarray((y * width + x) * 4, (y * width + x) * 4 + 4)];
                const room = {
                    top: Math.round((cell.y + cell.height) * scale),
                    bottom: Math.min(Math.round(row.y * scale), height),
                    left: Math.round(row.x * scale),
                    right: Math.min(Math.round((row.x + row.width - 4) * scale), width - 1),
                };
                let inked = 0;
                for (let y = room.top; y < room.bottom; y++) {
                    const ground = at(room.right, y);
                    for (let x = room.left; x < room.right; x++)
                        if (at(x, y).some((byte, index) => Math.abs(byte - ground[index]) > 32)) inked++;
                }
                return { gap: row.y - cell.y - cell.height, inked, room };
            };
            const heading = await headingDrawn();
            check(
                "the switcher's list lays a heading over the rows under it",
                heading.gap >= 12 && heading.inked >= 20,
                JSON.stringify(heading)
            );
            // Its field is its drag region: the machine's press on it, moved and let go, drags its window live.
            {
                const frameNow = async () => (await read())?.rect ?? null;
                const fieldAt = async () => {
                    const { id, rect } = (await read()) ?? {};
                    const ref = id && /^\s*combobox\b.* (\S+)$/m.exec(await (await seated()).as('read', 'window', id));
                    const node = ref && (await (await seated()).as('read', 'node', ref[1])).split('\n')[0];
                    const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(node || '') ?? [];
                    if (x === undefined) return null;
                    const center = { x: Math.round(+x + width / 2), y: Math.round(+y + height / 2) };
                    const within = center.x < rect.width && center.y < rect.height;
                    return within ? { x: rect.x + center.x, y: rect.y + center.y } : center;
                };
                const field = await fieldAt();
                const movedFrom = (from, by) => async () => {
                    const frame = await frameNow();
                    const off = frame && { x: frame.x - from.x, y: frame.y - from.y };
                    return off && (by ? Math.abs(off.x - by.x) + Math.abs(off.y - by.y) <= 2 : off.x || off.y) && off;
                };
                const drag = async (step) => {
                    const from = await frameNow();
                    const start = await fieldAt();
                    const at = (count) => ({ x: start.x + step.x * count, y: start.y + step.y * count });
                    await mouseAt('down', start);
                    let live = null;
                    for (let count = 1; count <= 20 && !live; count++) {
                        await mouseAt('dragged', at(count));
                        live = await until(movedFrom(from), 150);
                    }
                    await mouseAt('dragged', at(25));
                    await mouseAt('up', at(25));
                    const by = { x: step.x * 25, y: step.y * 25 };
                    return { from, live, by, end: await until(movedFrom(from, by), 2000), frame: await frameNow() };
                };
                const there = field && (await drag({ x: 4, y: 3 }));
                check(
                    "the switcher's field drags its window by a seat's press, live, by the pointer's way",
                    there && there.live && there.end,
                    JSON.stringify({ field, there })
                );
                const before = await frameNow();
                const twice = await fieldAt();
                if (twice)
                    for (const clicks of [1, 2]) for (const type of ['down', 'up']) await mouseAt(type, twice, clicks);
                const moved = before && (await until(movedFrom(before), 400));
                check(
                    "a double click on the switcher's field leaves its window where it is",
                    !!twice && !moved && (await shown()),
                    JSON.stringify({ before, moved, after: await frameNow() })
                );
                const back = there && (await shown()) ? await drag({ x: -4, y: -3 }) : null;
                check(
                    "the switcher's field drags its window back",
                    back?.end && Math.abs(back.frame.x - there.from.x) + Math.abs(back.frame.y - there.from.y) <= 2,
                    JSON.stringify({ was: there?.from, back })
                );
            }
            if (!(await shown())) await opened();
            for (const char of 'Notes') await desktopKey(char, `Key${char.toUpperCase()}`);
            const picked = await until(async () => named((await read())?.rows, null) === 'Notes', 4000);
            await desktopKey('Enter', 'Enter');
            await until(async () => (await keyMod()) === 'note', 4000);
            check('switcher shows Notes', (await keyMod()) === 'note', `${picked}: ${await keyMod()}`);
            await local.switcherAway();

            // Opened by the machine's press on the bar's item, it has the keyboard, and goes by Escape, by a press on
            // the desktop outside it, by its item pressed again, and by another item of the bar pressed.
            const gone = async () => !!(await until(async () => !(await shown()), 3000));
            const openedByBar = async () => {
                const at = await itemAt('switcher');
                await pressItem('switcher');
                const isShown = !!(await until(shown, 5000));
                const isKeyed = !!(await until(keyed, 3000));
                return { at, shown: isShown, keyed: isKeyed, line: await desktopLine((await read())?.id) };
            };
            const byBar = await openedByBar();
            check(
                "the switcher opened by the machine's press on the bar's item has the keyboard",
                byBar.shown && byBar.keyed,
                JSON.stringify(byBar)
            );
            if (byBar.keyed) await desktopKey('Escape', 'Escape');
            const escaped = await gone();
            check('the switcher opened from the bar goes by Escape', byBar.keyed && escaped, String(await shown()));
            const bare = async () => {
                const { rect } = await desktopLaid();
                const taken = [...(await windowsNow()), ...(await panels())].map((one) => one.rect).filter(Boolean);
                const listRect = (await read())?.rect;
                const inside = (x, y) =>
                    [...taken, listRect]
                        .filter(Boolean)
                        .some((one) => x >= one.x && x < one.x + one.width && y >= one.y && y < one.y + one.height);
                for (let y = rect.height - 40; y > 60; y -= 40)
                    for (let x = 40; x < rect.width - 40; x += 40) if (!inside(x, y)) return { x, y };
                return null;
            };
            const again = await openedByBar();
            const outside = await bare();
            if (again.keyed && outside) await local.pressAt(outside);
            const pressedAway = await gone();
            check(
                'the switcher opened from the bar goes as the machine presses the desktop outside it',
                again.keyed && outside && pressedAway,
                JSON.stringify({ again, outside, shown: await shown(), mod: await keyMod() })
            );
            await local.switcherAway();
            await sleep(500);
            const onceMore = await openedByBar();
            if (onceMore.keyed) await pressItem('switcher');
            const pressedShut = await gone();
            await sleep(1000);
            const stays = !(await shown());
            const reopened = onceMore.keyed && stays ? await openedByBar() : null;
            check(
                "the switcher opened from the bar goes as the bar's item is pressed again, and shows on the next",
                onceMore.keyed && pressedShut && stays && !!reopened?.keyed,
                JSON.stringify({ onceMore, pressedShut, stays, reopened })
            );
            const { items: laid } = await capsuleNow();
            const other = laid.find(({ id, width }) => id !== 'switcher' && width > 0);
            if (reopened?.keyed && other) await pressItem(other.id);
            const byOther = await gone();
            check(
                "the switcher opened from the bar goes as another of the bar's items is pressed",
                !!reopened?.keyed && !!other && byOther,
                JSON.stringify({ other: other?.id, shown: await shown(), mod: await keyMod() })
            );
            const away = await bare();
            if (away) await local.pressAt(away);
            await local.switcherAway();
            await show('note');
            await until(async () => (await keyMod()) === 'note', 3000);
        }

        // Option-Tab, the Switcher's, goes through the apps by when they were last in front. Each key is the app's
        // own, sent to the page that has the keyboard: Tab with Option held, then Option let go, its own key.
        {
            const tab = (shift) => ({ code: 'Tab', key: 'Tab', alt: true, shift: !!shift });
            const letGo = { code: 'AltLeft', key: '' };
            // On the native host the local seat presses them, as the machine's keys go, a modifier by its own key.
            const sent = async (id, keys) => {
                const session = host === 'swift' ? null : await pageById(id);
                for (const { key, code, alt, ctrl, meta, shift } of keys) {
                    const modifiers = (alt ? ALT : 0) | (ctrl ? CTRL : 0) | (meta ? META : 0) | (shift ? SHIFT : 0);
                    if (host === 'swift') await desktopKey(key, code, modifiers);
                    else await session?.key(key, code, modifiers);
                }
            };
            const keyPage = async () => (await windowOf(await until(keyMod, 3000)))?.id;
            const tapped = async () => {
                const was = await keyMod();
                await sent(await keyPage(), [tab(), letGo]);
                await until(async () => ![was, null].includes(await keyMod()), 3000);
                return keyMod();
            };
            const front = await keyMod();
            const before = await tapped();
            check('a tap of Option-Tab goes to the app before', before && before !== front, `${front} -> ${before}`);
            const again = await tapped();
            check('a second tap of Option-Tab comes back', again === front, `${before} -> ${again}`);

            // On the native host the row is read as a seat reads it, its cells options, a handle with no page.
            const row = async () =>
                host === 'swift'
                    ? local.switcherRowRead().then((read) => read && { id: read.id, evaluate: rowPick, shot: () => {} })
                    : overlayOf(await page('deckit://switcher.mod'));
            const rowPick = async () => {
                const apps = (await local.switcherRowRead())?.apps ?? [];
                const at = apps.findIndex(({ selected }) => selected);
                return apps.length > 1 ? `${at} ${apps.map(({ mod }) => mod).join()}` : null;
            };
            const pick = `(() => { const cells = [...document.querySelectorAll('.switcher-app')]; return cells.length > 1 ? cells.findIndex((cell) => cell.hasAttribute('data-active')) + ' ' + cells.map((cell) => cell.dataset.modId).join() : null; })()`;
            const picked = async (session) => {
                const [at, ids] = ((await session?.evaluate(pick)) || ' ').split(' ');
                return ids ? ids.split(',')[Number(at)] : null;
            };
            await sent(await keyPage(), [tab()]);
            const held = await until(async () => (await row())?.evaluate(pick), 3000);
            const overlay = await row();
            const first = await picked(overlay);
            await overlay?.shot('switcher-apps');
            check(
                'Option-Tab held brings the row of apps, the app before marked',
                held && first === before,
                `${held} ${first}`
            );
            // Measured once the card has come, as it grows into place.
            await until(() => overlay?.evaluate('!document.getAnimations().length'), 2000);
            // On the native host each cell's place is its node's as a seat reads it, and the cells the row scrolls
            // by are those its window does not hold.
            const fitsRead = async () => {
                const { rect, apps } = (await local.switcherRowRead()) ?? { apps: [] };
                if (!apps.length) return null;
                const cells = apps.map((each) => each.rect);
                const most = Math.min(cells.length, 9);
                const left = cells[0].x - rect.x;
                const right = rect.x + rect.width - (cells[most - 1].x + cells[most - 1].width);
                const held = cells.filter(({ x, width }) => x + width <= rect.x + rect.width - left).length;
                return {
                    left,
                    right,
                    scrolls: cells.length - held,
                    past: cells.length - most,
                };
            };
            const fits =
                host === 'swift'
                    ? await fitsRead()
                    : await overlay?.evaluate(`(() => {
                const list = document.querySelector('.switcher-apps');
                const cells = [...list.querySelectorAll('.switcher-app')].map((cell) => cell.getBoundingClientRect());
                const most = Math.min(cells.length, 9);
                return {
                    left: Math.round(cells[0].left),
                    right: Math.round(window.innerWidth - cells[most - 1].right),
                    scrolls: list.scrollWidth - list.clientWidth,
                    past: Math.round(cells.at(-1).right - cells[most - 1].right),
                };
            })()`);
            check(
                'the row is as wide as its apps, nine at most, as far from its left edge as from its right, and ' +
                    'scrolls by the apps past them alone',
                fits && fits.left === fits.right && fits.scrolls === fits.past,
                JSON.stringify(fits)
            );
            await sent(overlay?.id, [tab()]);
            const second = await until(async () => {
                const now = await picked(overlay);
                return now !== first && now;
            }, 3000);
            await sent(overlay?.id, [tab(true)]);
            const third = await until(async () => {
                const now = await picked(overlay);
                return now === first && now;
            }, 3000);
            check(
                'a further press moves the pick, and with Shift back',
                second && second !== front && third === first,
                `${first} -> ${second} -> ${third}`
            );
            await sent(overlay?.id, [letGo]);
            const opened = await until(async () => (await keyMod()) === first, 3000);
            const gone = await until(async () => !(await overlay?.evaluate(pick)), 3000);
            check('Option let go opens the pick and the row goes', opened && gone, `${await keyMod()} ${first}`);

            await sent(await keyPage(), [tab()]);
            const shown = await until(async () => (await row())?.evaluate(pick), 3000);
            await sent((await row())?.id, [{ code: 'Escape', key: 'Escape', alt: true }]);
            const away = await until(async () => !(await (await row())?.evaluate(pick)), 3000);
            await sent(await keyPage(), [letGo]);
            await sleep(300);
            check(
                'Escape puts the row away and opens none',
                shown && away && (await keyMod()) === first,
                `${shown} ${away} ${await keyMod()}`
            );
            // The row's window goes with it, and no stage of it is left over a window.
            const laid = async () =>
                (await laidNow()).flatMap(({ id, stages }) =>
                    stages
                        .filter(
                            ({ shown, pages: each }) =>
                                each.some(({ opener }) => opener.startsWith('deckit://switcher.mod')) ||
                                (shown && !each.length)
                        )
                        .map(({ shown }) => ({ id, shown }))
                );
            const left = await until(async () => !(await laid()).length, 3000);
            check("the row put away leaves no window of the Switcher's", left, JSON.stringify(await laid()));
        }

        await show('note');
        const notePage = await page('deckit://note.mod');
        const note = await windowOf('note');
        // The window's content is told where its buttons stand over its top, the title bar area past them.
        const guide = await note?.evaluate(`(() => {
            const style = document.documentElement.style;
            const insets = ['top', 'right', 'bottom', 'left'].map((side) => style.getPropertyValue('--deckit-safe-area-inset-' + side));
            return [document.documentElement.hasAttribute('data-deckit-title-bar'), style.getPropertyValue('--deckit-title-bar-area-height'), style.getPropertyValue('--deckit-title-bar-area-x'), ...insets].join(' ');
        })()`);
        check(
            "a window's content is told where its buttons stand over its top, and its safe area",
            guide === 'true 48px 78px 48px 0px 0px 0px',
            guide
        );
        const notesKept = path.join(home, 'data', 'note');
        const notesMade = await until(() => fs.existsSync(notesKept), 3000);
        check("a main process module keeps what it keeps in its mod's data folder", notesMade, notesKept);
        const left = () =>
            [`records/${REMOVED}`, `data/${REMOVED}`].filter((kept) => fs.existsSync(path.join(home, kept)));
        const uncleared = () =>
            JSON.stringify(JSON.parse(fs.readFileSync(path.join(home, 'deck.json'), 'utf8')).uncleared ?? []);
        const erased = await until(() => !left().length && uncleared() === '[]', 4000);
        check('what a mod removed with its data left is erased at start', erased, `${left()} ${uncleared()}`);
        // The Mods and Playground readers, risen, are removed once that is read: a user removed is noted to erase at
        // the next start.
        await modsSeat?.leaves();
        await playgroundSeat.leaves();
        await note?.shot('note');
        const noteOverlay = await overlayOf(notePage);
        check(
            'nothing is left floating in a view',
            noteOverlay && !(await noteOverlay.evaluate(`document.body.childElementCount`)),
            await noteOverlay?.evaluate(`[...document.body.children].map((element) => element.className).join(' | ')`)
        );
        await show('settings');
        const settingsPage = await page('deckit://settings.mod');
        const settings = await windowOf('settings');
        // Settings as a person meets it, read by a seat and pressed by the local seat on both hosts: its sidebar a
        // `navigation` holding a listbox, an option for each section; a section a `group` named for it.
        // The reader leaves once the Settings checks are done, and sits again for the restarts from Settings.
        let settingsSeat = await sitting(home, 'settings-reader', 'Settings Reader');
        const settingsLines = async () => {
            const id = (await windowsNow()).find(({ mod }) => mod === 'settings')?.id;
            if (id === undefined) return [];
            return seatLines(settingsSeat.as('read', 'window', `w${id}`));
        };
        // The web page's text where it has one: a seat reads a row's version there with no name of its own.
        const settingsText = async () =>
            settings
                ? (await settings.evaluate('document.body.innerText')) || ''
                : (await settingsLines()).map(({ name }) => name).join('\n');
        // `line`'s rect as a seat reads it; null where it is not read.
        const settingsRect = (line) => {
            const read = line ? settingsSeat.as('read', 'node', line.ref).split('\n')[0] : '';
            const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(read) ?? [];
            return x === undefined ? null : { x: +x, y: +y, width: +width, height: +height };
        };
        // `line` pressed at the middle of its rect by the local seat; false where it is not read.
        const settingsPress = async (line) => {
            const rect = settingsRect(line);
            if (!rect) return false;
            await local.pressAt({ x: rect.x + Math.round(rect.width / 2), y: rect.y + Math.round(rect.height / 2) });
            return true;
        };
        // The lines of `lines` in the row of the mod `name`, up to the next row; none where it is not read.
        const settingsRow = (lines, name) => {
            const at = lines.findIndex((line) => line.role === 'group' && line.name === name);
            const row = at < 0 ? [] : lines.slice(at + 1);
            const end = row.findIndex((line) => line.role === 'group');
            return row.slice(0, end < 0 ? row.length : end);
        };
        // On the native host the button whose name starts `button` in the row of the mod `name` in the Mods section,
        // pressed by the local seat; false where it is not read.
        // A row pressed a moment before is given a moment to read its new button. A seat reads the rows in view alone,
        // so the section is then scrolled by the settings reader's wheel, over the window's content, down and then up,
        // until the row's button is read.
        // What the last press read at its first two turns: where the wheel went, the Settings window's id, the rows
        // read before and after.
        // The settings reader's wheel turned by `delta` at `point`, over the Settings window: where another window lies
        // over it there, Settings is brought front, as a person brings it before turning, and turned again. What the
        // wheel said, with the mod of a window it went over that is not Settings.
        const settingsWheel = async (point, delta) => {
            const said = settingsSeat.as('scroll', point, delta);
            const windows = await windowsNow();
            const id = windows.find(({ mod }) => mod === 'settings')?.id;
            if (id === undefined || said === `over ${id}`) return said;
            const over = windows.find((window) => said === `over ${window.id}`)?.mod ?? '';
            await show('settings');
            return `${said} ${over}, then ${settingsSeat.as('scroll', point, delta)}`;
        };
        let settingsTurns = [];
        const settingsGroups = (lines) => lines.filter((line) => line.role === 'group').map(({ name }) => name);
        const settingsRowPress = async (name, button) => {
            let lines = await settingsSection('Mods');
            settingsTurns = [];
            const buttonOf = (read) =>
                settingsRow(read, name).find((line) => line.role === 'button' && line.name.startsWith(button));
            await until(async () => !!buttonOf((lines = await settingsLines())), 1500);
            for (let turn = 0; turn < 24; turn += 1) {
                const pressed = buttonOf(lines);
                if (pressed) return settingsPress(pressed);
                const window = lines.find((line) => line.role === 'window')?.states ?? '';
                const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(window) ?? [];
                if (x === undefined) return false;
                const point = `${+x + Math.round((width * 3) / 4)},${+y + Math.round(height / 2)}`;
                const said = await settingsWheel(point, turn < 12 ? '0,240' : '0,-240');
                await sleep(200);
                const before = settingsGroups(lines);
                lines = await settingsLines();
                if (turn < 2) {
                    const settingsId = (await windowsNow()).find(({ mod }) => mod === 'settings')?.id;
                    settingsTurns.push({ point, said, settingsId, before, after: settingsGroups(lines) });
                }
            }
            return false;
        };
        // The lines of the row of the mod `name` read whole. A seat reads the lines in view alone, so the section is
        // scrolled down by the settings reader's wheel a little at a time; each read's lines after the last lines kept
        // (found anywhere in the read, as the row's name scrolls out of view first) are joined to them up to the next
        // row, until the next row is read or a turn reads nothing new. The section is then scrolled back as far, so a
        // read again starts where this one did.
        const settingsRowWhole = async (name) => {
            let lines = await settingsLines();
            const row = settingsRow(lines, name);
            const key = ({ role, name: lineName }) => `${role} ${lineName}`;
            const at = lines.findIndex((line) => line.role === 'group' && line.name === name);
            const ended = at < 0 || lines.slice(at + 1).some((line) => line.role === 'group');
            const window = lines.find((line) => line.role === 'window')?.states ?? '';
            const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(window) ?? [];
            const point = x === undefined ? '' : `${+x + Math.round((width * 3) / 4)},${+y + Math.round(height / 2)}`;
            let turns = 0;
            while (point && turns < 24 && row.length && !ended) {
                await settingsWheel(point, '0,120');
                turns += 1;
                await sleep(200);
                lines = await settingsLines();
                const read = lines.map(key);
                const kept = row.map(key);
                let overlap = Math.min(kept.length, 8);
                let from = -1;
                const runAt = (run) =>
                    read.findIndex((_, start) => run.every((line, index) => read[start + index] === line));
                while (overlap > 0 && (from = runAt(kept.slice(-overlap))) < 0) overlap -= 1;
                const after = from < 0 ? [] : lines.slice(from + overlap);
                const end = after.findIndex((line) => line.role === 'group');
                const more = after.slice(0, end < 0 ? after.length : end);
                row.push(...more);
                if (!more.length || end >= 0) break;
            }
            for (let turn = 0; turn < turns; turn += 1) await settingsWheel(point, '0,-120');
            if (turns) await sleep(200);
            return row;
        };
        // On the native host the cards of the section `name`, each card's lines by its title, read by a seat. A seat
        // reads the lines in view alone, so the section is scrolled down by the settings reader's wheel until `enough`
        // takes the cards, the section after it, `next`, is read, or a turn reads nothing new. A card's heading, its
        // first line where that says its title, is not one of its lines. A card read again adds the lines read after
        // the last ones it had, found again among them. A card whose text a window's reading cuts is read again as a
        // node, whose reading cuts it later, as a person sees it whole. The section is then scrolled back as far.
        // The lines `kept` read before, with those of `read` after the last of them found again in it, up to eight;
        // where none is found, the longer of the two.
        const settingsJoined = (kept, read) => {
            const key = ({ role, name: lineName }) => `${role} ${lineName}`;
            const keys = read.map(key);
            const tail = kept.map(key);
            for (let overlap = Math.min(tail.length, 8); overlap > 0; overlap -= 1) {
                const run = tail.slice(-overlap);
                const from = keys.findIndex((_, start) => run.every((line, index) => keys[start + index] === line));
                if (from >= 0) return [...kept, ...read.slice(from + overlap)];
            }
            return read.length > kept.length ? read : kept;
        };
        const settingsCards = async (name, next, enough = () => false) => {
            let lines = await settingsSection(name);
            const cards = {};
            const window = lines.find((line) => line.role === 'window')?.states ?? '';
            const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(window) ?? [];
            const point = x === undefined ? '' : `${+x + Math.round((width * 3) / 4)},${+y + Math.round(height / 2)}`;
            const at = lines.findIndex((line) => line.role === 'group' && line.name === name);
            let read = lines.slice(at + 1);
            let turns = 0;
            for (;;) {
                const end = read.findIndex((line) => line.role === 'group' && line.name === next);
                const shown = end < 0 ? read : read.slice(0, end);
                for (const title of settingsGroups(shown)) {
                    const cut = settingsRow(shown, title);
                    const ref = cut.some(({ name: line }) => line.includes('…'))
                        ? shown.find((line) => line.role === 'group' && line.name === title)?.ref
                        : undefined;
                    const whole = ref ? settingsRow(seatLines(settingsSeat.as('read', 'node', ref)), title) : [];
                    const card = whole.length ? whole : cut;
                    const heading = card[0]?.name === title ? 1 : 0;
                    cards[title] = settingsJoined(cards[title] ?? [], card.slice(heading));
                }
                if (end >= 0 || enough(cards) || !point || turns >= 24) break;
                const before = JSON.stringify(lines);
                await settingsWheel(point, '0,240');
                turns += 1;
                await sleep(200);
                lines = await settingsLines();
                if (JSON.stringify(lines) === before) break;
                read = lines;
            }
            for (let turn = 0; turn < turns; turn += 1) await settingsWheel(point, '0,-240');
            if (turns) await sleep(200);
            return cards;
        };
        // The section `name` gone to by its option in the sidebar, and the lines read then, once its option is selected.
        // The web page lays every section on one scrolled page and its checks scroll to what they read, so there it is
        // not pressed: a press scrolls the page from under the checks that follow.
        const notDrawn = 'This section is not drawn in this window yet.';
        const settingsSection = async (name) => {
            if (settings) return settingsLines();
            const option = (await settingsLines()).find((line) => line.role === 'option' && line.name === name);
            await settingsPress(option);
            await until(
                async () =>
                    (await settingsLines()).some(
                        (line) => line.role === 'option' && line.name === name && /\bselected\b/.test(line.states)
                    ),
                3000
            );
            const lines = await settingsLines();
            notYet = lines.some((line) => line.name === notDrawn) ? `the ${name} section is not native yet` : '';
            return lines;
        };
        await until(async () => (await settingsLines()).some((line) => line.role === 'option'), 4000);
        const sectionNames = (await settingsLines()).filter((line) => line.role === 'option').map(({ name }) => name);
        check(
            'settings shows its sections',
            ['Mods', 'Mod Settings', 'URL Schemes', 'Interfaces', 'Keyboard'].every((word) =>
                sectionNames.includes(word)
            ),
            sectionNames.join()
        );
        // On the native host a section's option pressed selects it and scrolls its heading up, into view where a seat
        // read none before; the Keyboard section lists the app's keys, each a key cell read as a button of its title with its chord for a value.
        if (!settings) {
            const heading = (lines) => lines.find((line) => line.role === 'group' && line.name === 'Keyboard');
            const before = settingsRect(heading(await settingsLines()));
            const keyboardLines = await settingsSection('Keyboard');
            const after = settingsRect(heading(keyboardLines));
            const picked = keyboardLines.some(
                (line) => line.role === 'option' && line.name === 'Keyboard' && /\bselected\b/.test(line.states)
            );
            check(
                "a section's option pressed selects it and scrolls its heading up",
                picked && !!after && (!before || after.y < before.y),
                JSON.stringify({ picked, before, after })
            );
            const closing = keyboardLines.find((line) => line.role === 'button' && /value "⌘W"/.test(line.states));
            check(
                "the Keyboard section lists the app's keys with their chords",
                closing?.name === 'Close Window',
                keyboardLines
                    .filter((line) => line.role === 'button')
                    .map(({ name, states }) => `${name}${states}`)
                    .join(', ')
                    .slice(0, 200)
            );
        }
        // The rows come after the section, once the list of mods is read.
        const versions = /Editor[\s\S]*1\.0\.0/;
        await settingsSection('Mods');
        await until(async () => versions.test(await settingsText()), 4000);
        const text = await settingsText();
        check('settings lists the mods with versions', versions.test(text), text.slice(0, 200));
        // On the native host a row opened by its button shows its details: what it contributes, and where its files are.
        if (!settings) {
            const opened = await settingsRowPress('Editor', 'Show details');
            const rowNames = async (name) => (await settingsRowWhole(name)).map(({ name: lineName }) => lineName);
            const shows = (names) => ['Contributes', 'Location'].every((word) => names.includes(word));
            const names =
                (await until(async () => {
                    const read = await rowNames('Editor');
                    return shows(read) && read;
                }, 3000)) || (await rowNames('Editor'));
            const contributes = names[names.indexOf('Contributes') + 1] ?? '';
            check(
                "a mod's row opened shows what it contributes and where its files are",
                opened && shows(names) && /\d+ commands?/.test(contributes),
                names.join(' | ').slice(0, 200)
            );
            // The lines of the part titled `title` of an opened row's `names`, up to the next part's title. A part has a
            // line under its title, so a title's word right under a title is that part's line, as "View" among what a
            // mod contributes, not a part's title.
            const titles = ['Contributes', 'Interfaces', 'View', 'Permissions', 'Opens', 'Keys', 'Location'];
            const partOf = (read, title) => {
                const heads = [];
                read.forEach((line, at) => {
                    if (titles.includes(line) && heads.at(-1) !== at - 1) heads.push(at);
                });
                const at = heads.find((head) => read[head] === title);
                if (at === undefined) return [];
                return read.slice(at + 1, heads.find((head) => head > at) ?? read.length);
            };
            const interfaces = partOf(names, 'Interfaces');
            check(
                "a mod's row opened shows each interface it uses, at its major, with its owner",
                ['deckit/configuration v1 · Configuration', 'deckit/urls v1 · ', 'switcher/actions v1 · '].every(
                    (start) => interfaces.some((line) => line.startsWith(start))
                ),
                interfaces.join(' | ').slice(0, 200)
            );
            const opens = partOf(names, 'Opens');
            check(
                "a mod's row opened shows each scheme it opens and where it stands in its turn",
                opens.some((line) => /^file: · (offered \w+|opens outside the app)$/.test(line)),
                opens.join(' | ').slice(0, 200)
            );
            // Editor's row is closed, so the rows below it are as near as they were. Another mod's row is opened, read
            // whole and closed again; where its button is not read, what the turns read is told.
            await settingsRowPress('Editor', 'Hide details');
            let otherTurns = [];
            const otherRow = async (name) => {
                const pressed = await settingsRowPress(name, 'Show details');
                otherTurns = pressed ? [] : settingsTurns;
                const read =
                    (await until(async () => {
                        const found = await rowNames(name);
                        return found.includes('Location') && found;
                    }, 3000)) || (await rowNames(name));
                await settingsRowPress(name, 'Hide details');
                return pressed ? read : [];
            };
            const child = await otherRow('Region Child');
            check(
                "a child's row opened shows in which mod's window its view is",
                partOf(child, 'View').includes('Shown in Region Parent'),
                (child.length ? child.join(' | ') : JSON.stringify(otherTurns)).slice(0, 400)
            );
            const keyed = await otherRow('Keys User');
            const keys = partOf(keyed, 'Keys');
            check(
                "a mod's row opened shows its shortcuts, each key before the command it runs",
                keys.indexOf('Mark') > 0 && !['', 'None'].includes(keys[keys.indexOf('Mark') - 1]),
                (keyed.length ? keyed.join(' | ') : JSON.stringify(otherTurns)).slice(0, 400)
            );
        }
        notYet = '';
        // URLs leaves out an entry beside a mod's "*", which takes every address: the mod is in each scheme's list by
        // its "*" alone, as Settings' URL Schemes lists them.
        // On the native host each scheme's card is read by a seat: a mod's row is its position, its name, then its
        // patterns.
        await settingsSection('URL Schemes');
        const starred = `[...document.querySelectorAll('.settings-handler')]
            .filter((row) => row.querySelector('.settings-handler-name')?.textContent === '${BROKEN}')
            .map((row) => row.querySelector('.settings-scheme-patterns')?.textContent)`;
        const starredOf = (cards) =>
            Object.values(cards).flatMap((card) =>
                card.flatMap((line, index) => (line.name === BROKEN ? [card[index + 1]?.name ?? null] : []))
            );
        const starredNow = async () =>
            settings ? await settings.evaluate(starred) : starredOf(await settingsCards('URL Schemes', 'Interfaces'));
        const listedBy = await until(async () => {
            const found = (await starredNow()) || [];
            return found.length > 1 && found;
        }, 3000);
        check(
            'a mod\'s addresses are judged by the URLs mod, which leaves out an entry beside its "*"',
            Array.isArray(listedBy) && listedBy.every((patterns) => patterns === 'every address'),
            JSON.stringify(listedBy || (await starredNow()))
        );
        // On the native host the settings reader tells text a person can select as `selectable`, as the kit draws a
        // mod's failure and what else it makes selectable. A seat reads the rows in view alone, so the Mods section is
        // scrolled down by its wheel until such text is read, then back as far.
        const nativeSelectable = async () => {
            let lines = await settingsSection('Mods');
            const found = (read) => read.find((line) => line.role === 'text' && /\bselectable\b/.test(line.states));
            const window = lines.find((line) => line.role === 'window')?.states ?? '';
            const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(window) ?? [];
            const point = x === undefined ? '' : `${+x + Math.round((width * 3) / 4)},${+y + Math.round(height / 2)}`;
            let turns = 0;
            while (point && !found(lines) && turns < 24) {
                await settingsWheel(point, '0,240');
                turns += 1;
                await sleep(200);
                lines = await settingsLines();
            }
            const line = found(lines);
            for (; point && turns > 0; turns -= 1) await settingsWheel(point, '0,-240');
            return line;
        };
        if (settings) await settingsSection('Mods');
        const selectableLine = settings ? null : await nativeSelectable();
        const selectable = settings
            ? await settings.evaluate(`({
            unprefixed: CSS.supports('user-select', 'text'),
            failure: getComputedStyle(document.querySelector('.settings-mod-failure')).webkitUserSelect,
        })`)
            : { failure: selectableLine ? 'text' : null, text: selectableLine?.name };
        check(
            "text made selectable can be selected, such as a mod's failure",
            selectable?.failure === 'text',
            JSON.stringify(selectable)
        );
        // How the kit's web parts draw and move is read from the test's page of them, a web mod on both hosts, opened
        // once and left behind Settings until its menus are read.
        const parts = await open(PARTS);
        const partsOverlay = await overlayOf(await page(`deckit://${PARTS}.mod`));
        await show('settings');
        // The kit's primary button stands out in the key window only: off key it draws as a plain one.
        const primaryLook = await parts?.evaluate(`(() => {
            const root = document.documentElement;
            const was = root.dataset.deckitKey;
            const made = (variant) => {
                const button = document.createElement('button');
                button.className = 'deckit-button deckit-text-button';
                if (variant) button.dataset.variant = variant;
                button.style.transition = 'none';
                document.body.append(button);
                return button;
            };
            const primary = made('primary');
            const plain = made(null);
            const look = (button) => ['backgroundColor', 'color', 'borderTopWidth']
                .map((name) => getComputedStyle(button)[name]).join(' ');
            const lookAt = (key) => {
                root.dataset.deckitKey = key;
                return { primary: look(primary), plain: look(plain) };
            };
            const seen = { key: lookAt('true'), notKey: lookAt('false') };
            if (was === undefined) delete root.dataset.deckitKey;
            else root.dataset.deckitKey = was;
            primary.remove();
            plain.remove();
            return seen;
        })()`);
        check(
            'a primary button draws as a plain one in a window that is not key, and takes the accent with the key',
            !!primaryLook &&
                primaryLook.key.primary !== primaryLook.key.plain &&
                primaryLook.notKey.primary === primaryLook.notKey.plain,
            JSON.stringify(primaryLook)
        );
        await settings?.shot('settings');
        await settingsSection('Activity');
        const activity = `[...document.querySelectorAll('.settings-section')].find((section) => section.querySelector('.settings-section-title').textContent === 'Activity')`;
        await settings?.evaluate(`${activity}.scrollIntoView({ block: 'start' })`);
        await sleep(200);
        await settings?.shot('settings-activity');
        // On the native host the two cards are read by a seat, a line each of their text.
        const activityCards = settings
            ? {}
            : await settingsCards('Activity', 'General', (cards) =>
                  (cards['In the background'] ?? []).some(({ name }) => /^Takes the notifications/.test(name))
              );
        const activityLines = (lines) => (lines ?? []).map(({ name }) => name).join('\n');
        const activityText =
            (await settings?.evaluate(`${activity}.innerText`)) ||
            `Running\n${activityLines(activityCards.Running)}\n` +
                `In the background\n${activityLines(activityCards['In the background'])}`;
        // Running: each mod that runs, a background one said so; then each background mod with its reason. A run
        // that is running says no state of its own under the Running card.
        const [running, background] = activityText.split(/\nIn the background\n/);
        const runRows = `\n${running}`.split(/\nRunning\n/)[1] || '';
        check(
            'Activity lists the running mods, the background ones said so, and the background mods with why',
            /Switcher\s+In the background/.test(runRows) &&
                /\bEditor\b/.test(runRows) &&
                !/\bRunning\b/.test(runRows) &&
                /Notifications\s+Takes the notifications mods send/.test(background || ''),
            activityText.slice(0, 600)
        );
        // On the native host the card of switcher/actions is read by a seat: its menu is a combobox whose value is
        // the owner.
        await settingsSection('Interfaces');
        const interfaces = `[...document.querySelectorAll('.settings-section')].find((section) => section.querySelector('.settings-section-title').textContent === 'Interfaces')`;
        await settings?.evaluate(`${interfaces}.scrollIntoView({ block: 'start' })`);
        await sleep(200);
        await settings?.shot('settings-interfaces');
        const actionsCard = settings
            ? []
            : ((await settingsCards('Interfaces', 'Keyboard', (cards) => !!cards['switcher/actions']))[
                  'switcher/actions'
              ] ?? []);
        const actions = settings
            ? await settings.evaluate(`[...${interfaces}.querySelectorAll('.settings-card')]
            .find((card) => card.querySelector('.settings-interface-name').textContent === 'switcher/actions')?.innerText`)
            : actionsCard.map(({ role, name, states }) => `${role} ${name}${states}`.trim()).join(' | ');
        check(
            'settings lists an interface with its owner, the first to provide it',
            /Automatic: Switcher/.test(actions || ''),
            actions || ''
        );
        // A menu is a layer, drawn in the page's overlay, which has the keys while it is open.
        const settingsOverlay = await overlayOf(settingsPage);
        const menus = `document.querySelectorAll('.deckit-menu[data-state="open"]').length`;
        // The size set in the General section is the Editor's, which leaves its own to the fonts, and is kept.
        const general = `[...document.querySelectorAll('.settings-section')].find((section) => section.querySelector('.settings-section-title').textContent === 'General')`;
        const less = `${general}.querySelector('.deckit-stepper-button[title="Less"]')`;
        const codeSize = `getComputedStyle(document.querySelector('.cm-editor')).fontSize`;
        const sizeBefore = await editor.evaluate(codeSize);
        await settings?.evaluate(`${less}.scrollIntoView({ block: 'center' })`);
        await sleep(200);
        // The sidebar's toggle stands past the window's buttons and stays there as it folds the sidebar away and brings
        // it back; folded, the content's title bar starts past it.
        const sidebarNow = `(() => {
            const rect = (selector) => document.querySelector(selector)?.getBoundingClientRect();
            const toggle = rect('.deckit-split-toggle');
            const bar = getComputedStyle(document.querySelector('.deckit-split-content .deckit-title-bar'));
            return {
                folded: document.querySelector('.deckit-split').hasAttribute('data-collapsed'),
                toggle: Math.round(toggle.left),
                past: Math.round(toggle.right),
                bar: parseFloat(bar.paddingLeft),
                divider: !!rect('.deckit-split-divider')?.width,
            };
        })()`;
        const sidebarOpen = await parts?.evaluate(sidebarNow);
        await parts?.evaluate(`document.querySelector('.deckit-split-toggle').click()`);
        const sidebarFolded = await parts?.evaluate(sidebarNow);
        await parts?.evaluate(`document.querySelector('.deckit-split-toggle').click()`);
        const sidebarBack = await parts?.evaluate(sidebarNow);
        check(
            "a sidebar's toggle stays past the window's buttons, folds the sidebar and brings it back, and the " +
                "content's title bar starts past it while the sidebar is folded, with no divider to size it by",
            sidebarOpen &&
                !sidebarOpen.folded &&
                sidebarOpen.divider &&
                sidebarFolded.folded &&
                !sidebarFolded.divider &&
                sidebarFolded.toggle === sidebarOpen.toggle &&
                sidebarFolded.bar >= sidebarFolded.past &&
                !sidebarBack.folded &&
                sidebarBack.toggle === sidebarOpen.toggle,
            JSON.stringify({ sidebarOpen, sidebarFolded, sidebarBack })
        );
        await settings?.shot('settings-general');
        // The General section's size is a spinbutton "Text size" read with its value, its step down the button
        // before it within the section: never a button of the window's.
        const sizeLine = async () =>
            (await settingsLines()).find((line) => line.role === 'spinbutton' && line.name === 'Text size');
        const sizeValue = async () => /\bvalue "([^"]*)"/.exec((await sizeLine())?.states ?? '')?.[1] ?? null;
        const pressLess = async () => {
            const lines = await settingsLines();
            const at = lines.findIndex((line) => line.role === 'spinbutton' && line.name === 'Text size');
            const from = lines.findIndex((line) => line.role === 'group' && line.name === 'General');
            const button = lines
                .slice(Math.max(from, 0), Math.max(at, 0))
                .reverse()
                .find((line) => line.role === 'button');
            return settingsPress(button);
        };
        await settingsSection('General');
        const sizeAtStart = await until(sizeValue, 3000);
        check('the text size starts at the default, 14', sizeAtStart === '14 px', String(sizeAtStart));
        await pressLess();
        await sleep(200);
        await pressLess();
        const sized = await until(async () => (await editor.evaluate(codeSize)) === '12px', 3000);
        check(
            "the fonts' size picked in Settings is the Editor's text size",
            sized,
            `${sizeBefore} -> ${await editor.evaluate(codeSize)}`
        );
        const pageSize = `getComputedStyle(document.body).fontSize`;
        check(
            "a page's text that nothing styles is in the General size",
            (await parts?.evaluate(pageSize)) === '12px',
            await parts?.evaluate(pageSize)
        );
        const fontsKept = path.join(home, 'state', 'shell', 'fonts.json');
        const sizeKept = await until(
            () => fs.existsSync(fontsKept) && JSON.parse(fs.readFileSync(fontsKept, 'utf8')).size === 12,
            2000
        );
        check(
            "the fonts are kept in the shell's state",
            sizeKept,
            fs.existsSync(fontsKept) && fs.readFileSync(fontsKept)
        );
        // The Editor's size, left unset, shows Default and follows the General one; stepped, it is the Editor's own
        // from the General one, and cleared it is unset again.
        // On the native host the Editor's card is read by a seat: its size unset is a button Default alone, which sets
        // it to the General one; Increase steps it from there, and the Default after it clears it, which the app takes.
        await settingsSection('Mod Settings');
        const editorSize = `[...document.querySelectorAll('.settings-setting-card')]
            .find((card) => card.querySelector('.settings-card-title')?.textContent === 'Editor')
            ?.querySelector('.deckit-stepper')`;
        const editorCard = async () => {
            const lines = await settingsLines();
            const from = lines.findIndex((line) => line.role === 'group' && line.name === 'Mod Settings');
            return settingsRow(lines.slice(from + 1), 'Editor');
        };
        const cardSize = (card) => card.find((line) => line.role === 'spinbutton' && line.name === 'Font size');
        const cardButton = (card, name) => card.find((line) => line.role === 'button' && line.name === name);
        const cardText = (card) => card.map(({ role, name, states }) => `${role} ${name}${states}`.trim()).join(' | ');
        const cardValue = (card) => /\bvalue "([^"]*)"/.exec(cardSize(card)?.states ?? '')?.[1] ?? '';
        const unsetCard = settings ? [] : await editorCard();
        const unsetShown = settings
            ? await settings.evaluate(`(() => {
                const input = ${editorSize}?.querySelector('input');
                return input && { value: input.value, placeholder: input.placeholder };
            })()`)
            : { value: cardValue(unsetCard), placeholder: cardButton(unsetCard, 'Default') ? 'Default' : '' };
        check(
            "a mod's size left unset shows Default",
            unsetShown?.value === '' && unsetShown?.placeholder === 'Default',
            settings ? JSON.stringify(unsetShown) : cardText(unsetCard).slice(0, 200)
        );
        const steppedValue = async () =>
            settings
                ? await settings.evaluate(`${editorSize}.querySelector('input').value`)
                : cardValue(await editorCard());
        if (settings) {
            await settings.evaluate(`${editorSize}.querySelector('[title="More"]').click()`);
        } else {
            await settingsPress(cardButton(await editorCard(), 'Default'));
            await until(async () => !!cardSize(await editorCard()), 3000);
            await settingsPress(cardButton(await editorCard(), 'Increase'));
        }
        const stepped = await until(async () => (await editor.evaluate(codeSize)) === '13px', 3000);
        check(
            "a mod's size steps from the General one",
            stepped && (await steppedValue()) === '13 px',
            `${await editor.evaluate(codeSize)} ${await steppedValue()}`
        );
        if (settings) {
            await settings.evaluate(`(() => {
                const input = ${editorSize}.querySelector('input');
                input.value = '';
                input.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
            })()`);
        } else {
            await settingsPress(cardButton(await editorCard(), 'Default'));
        }
        const unsetAgain = await until(async () => (await editor.evaluate(codeSize)) === '12px', 3000);
        const clearedCard = settings
            ? []
            : await until(async () => {
                  const card = await editorCard();
                  return !cardSize(card) && cardButton(card, 'Default') && card;
              }, 3000);
        check(
            "a mod's size cleared follows the General one again",
            unsetAgain && (settings ? (await steppedValue()) === '' : !!clearedCard),
            `${await editor.evaluate(codeSize)} ${settings ? '' : cardText(await editorCard()).slice(0, 200)}`
        );
        // The General font offers every family installed, not a list of its own: its menu's rows counted in the web
        // page's overlay, or where a seat reads native Settings, the options of the listbox its combobox opens. That
        // list holds a height and scrolls past it, so it is read whole by the settings reader's wheel over it, down
        // until a turn reads no option new, then back as far; it is closed by a press on the option it shows chosen.
        // Where the wheel went and what the first two turns read are kept for the check to say as it fails.
        let fontTurns = [];
        const settingsFamilies = async () => {
            if (settings) {
                await settings.evaluate(`${general}.querySelector('.deckit-select').click()`);
                await until(() => settingsOverlay?.evaluate(menus), 2000);
                const rows = await settingsOverlay?.evaluate(
                    `document.querySelectorAll('.deckit-menu [role^="menuitem"]').length`
                );
                await settingsOverlay?.key('Escape', 'Escape', 0, 27);
                await until(async () => !(await settingsOverlay?.evaluate(menus)), 2000);
                return rows;
            }
            // Mod Settings, read last, holds a font select of its own named the same: the General one is read there.
            const generalLines = await settingsSection('General');
            const combobox = generalLines.find((line) => line.role === 'combobox' && line.name === 'Font');
            if (!combobox) return null;
            settingsSeat.as('press', combobox.ref);
            const fontList = async () => {
                const lines = await settingsLines();
                const at = lines.findIndex((line) => line.role === 'listbox' && line.name === 'Font');
                const ends = ['listbox', 'group', 'navigation', 'document', 'window'];
                const end = lines.findIndex((line, index) => index > at && ends.includes(line.role));
                const found = at < 0 ? [] : lines.slice(at + 1, end < 0 ? lines.length : end);
                return { listbox: lines[at], options: found.filter((line) => line.role === 'option') };
            };
            const options = await until(async () => {
                const { options: found } = await fontList();
                return found.length > 0 && found;
            }, 3000);
            if (!options) return 0;
            const families = new Set(options.map(({ name }) => name));
            const rect = settingsRect((await fontList()).listbox);
            const point = rect ? `${rect.x + Math.round(rect.width / 2)},${rect.y + Math.round(rect.height / 2)}` : '';
            let turns = 0;
            fontTurns = [{ point, listbox: (await fontList()).listbox?.states, count: families.size }];
            while (point && turns < 120) {
                const said = await settingsWheel(point, '0,240');
                turns += 1;
                await sleep(100);
                const before = families.size;
                const read = (await fontList()).options;
                for (const { name } of read) families.add(name);
                if (turns <= 2) fontTurns.push({ said, read: read.length, first: read[0]?.name, count: families.size });
                if (families.size === before) break;
            }
            for (let turn = 0; turn < turns; turn += 1) await settingsWheel(point, '0,-240');
            if (turns) await sleep(200);
            const shownNow = (await fontList()).options;
            const shown = shownNow.find((line) => /\bselected\b/.test(line.states)) ?? shownNow[0];
            if (shown) settingsSeat.as('press', shown.ref);
            return families.size;
        };
        const families = await settingsFamilies();
        check(
            'the General font offers every family installed',
            families > 40,
            `${families} ${JSON.stringify(fontTurns)}`.slice(0, 600)
        );
        // The page's font select, at its window's right edge, offers the same faces.
        const fontSelect = `document.querySelector('.deckit-select')`;
        await show(PARTS);
        // A scroll under a menu puts it away, so each one in the window's content from here on is kept, when on the
        // page's clock, in what and how far, for a check of the menu to say as it fails.
        await parts?.evaluate(`(() => {
            const seen = (window.scrolledUnderMenu = { from: Math.round(performance.now()), scrolls: [] });
            seen.heard = ({ target }) =>
                seen.scrolls.push({
                    at: Math.round(performance.now()),
                    in: target.className ?? target.nodeName,
                    top: target.scrollTop ?? null,
                });
            document.addEventListener('scroll', seen.heard, true);
        })()`);
        // What the window's content did while the menu was open: the scrolls kept, and whether the select still says
        // its menu is open.
        const underTheMenu = () =>
            parts?.evaluate(`(() => {
                const { from, scrolls } = window.scrolledUnderMenu;
                return {
                    from,
                    at: Math.round(performance.now()),
                    scrolls,
                    expanded: ${fontSelect}.getAttribute('aria-expanded'),
                };
            })()`);
        await parts?.evaluate(`${fontSelect}.click()`);
        await until(() => partsOverlay?.evaluate(menus), 2000);
        // A row wears its face as it nears the menu's view and the others a few each frame after, so a long list of
        // faces opens without reading them all in at once.
        const facedNow = () =>
            partsOverlay?.evaluate(`(() => {
                const labels = [...document.querySelectorAll('.deckit-menu .deckit-menu-label')];
                const worn = labels.filter((label) => label.style.fontFamily).length;
                return worn && { worn, rows: labels.length };
            })()`);
        const faced = await until(facedNow, 2000);
        // A page off screen has its timers slowed after a while, so the rest are seen going on, not ending.
        const later = await until(async () => {
            const now = await facedNow();
            return now && now.worn >= faced.worn + 40 && now;
        }, 3000);
        check(
            'a long list of faces wears those in view first, and the rest after',
            faced && faced.worn < faced.rows / 2 && !!later,
            JSON.stringify({ faced, later })
        );
        // The menu opened at the window's right edge stays 8 inside the window, as it opens and once its rows wore
        // their faces and it grew.
        const menuIn = async () => {
            const box = await partsOverlay?.evaluate(`(() => {
                const { left, right, top, bottom } = document
                    .querySelector('.deckit-menu[data-state="open"]').getBoundingClientRect();
                return { left, right, top, bottom };
            })()`);
            const laid = (await desktopLaid())?.pages || [];
            const front = (await windowsNow()).filter(({ mod }) => mod === PARTS).at(-1);
            const opener = laid.find(({ id }) => id === front?.content)?.opener;
            const at = laid.find(({ name, opener: each }) => name === 'deckit-overlay' && each === opener)?.rect;
            const inside =
                !!box &&
                !!at &&
                at.x + box.left >= front.rect.x + 8 &&
                at.x + box.right <= front.rect.x + front.rect.width - 8 &&
                at.y + box.bottom <= front.rect.y + front.rect.height - 8;
            return { inside, box, at, window: front?.rect };
        };
        const openedIn = await menuIn();
        // Every row but Default, which has no face, wore its own.
        await until(async () => {
            const now = await facedNow();
            return now && now.worn === now.rows - 1;
        }, 8000);
        await sleep(300);
        const grownIn = await menuIn();
        check(
            "a menu at a window's edge stays 8 inside it, as it opens and as it grows",
            openedIn.inside && grownIn.inside,
            JSON.stringify({
                openedIn,
                grownIn,
                under: openedIn.inside && grownIn.inside ? null : await underTheMenu(),
            })
        );
        await parts?.evaluate(`(() => {
            document.removeEventListener('scroll', window.scrolledUnderMenu.heard, true);
            delete window.scrolledUnderMenu;
        })()`);
        await partsOverlay?.key('Escape', 'Escape', 0, 27);
        await until(async () => !(await partsOverlay?.evaluate(menus)), 2000);
        // A switch's knob slides by the `move` spring: its running transition takes the token's length and curve and
        // settles at the end. With reduced motion (the token's still lengths, as the system's setting lays them) it is
        // there at once. Its state is set on the switch itself, so no setting changes. The engine writes a curve back
        // to a hundredth.
        const knobMotion = async (still) => {
            const started = await parts?.evaluate(`(() => {
                const root = document.documentElement;
                const toggle = [...document.querySelectorAll('.deckit-toggle')].find((each) => each.getClientRects().length);
                const knob = toggle?.querySelector('.deckit-toggle-knob');
                if (!knob) return null;
                const numbers = (easing) => [...easing.matchAll(/(-?[\\d.]+)(?![\\d.]*%)/g)].map((m) => Number(m[1]));
                const token = getComputedStyle(root);
                const curve = numbers(token.getPropertyValue('--deckit-move-curve'));
                const length = parseFloat(token.getPropertyValue('--deckit-move'));
                if (${still}) root.style.setProperty('--deckit-move', '0ms');
                const was = toggle.getAttribute('aria-checked');
                toggle.setAttribute('aria-checked', String(was !== 'true'));
                const [running] = knob.getAnimations();
                const timing = running?.effect.getTiming();
                // The curve is the effect's, or its first keyframe's where the engine lays a transition's there.
                const easings = running ? [timing.easing, ...running.effect.getKeyframes().map((frame) => frame.easing)] : [];
                const easing = easings.find((each) => /^linear\\(/.test(each || '')) || easings.join(' | ');
                const seen = numbers(easing);
                window.knobTried = { toggle, knob, was };
                return {
                    runs: !!running,
                    length,
                    duration: timing?.duration ?? null,
                    easing: easing.slice(0, 80),
                    curve: curve.length > 8 && seen.length === curve.length &&
                        curve.every((at, index) => Math.abs(at - seen[index]) < 0.006),
                };
            })()`);
            if (!started) return started;
            await sleep(started.length + 200);
            const end = await parts?.evaluate(`(() => {
                const { toggle, knob, was } = window.knobTried;
                const settled = !knob.getAnimations().length;
                const at = new DOMMatrix(getComputedStyle(knob).transform).m41;
                toggle.setAttribute('aria-checked', was);
                knob.getAnimations().forEach((animation) => animation.finish());
                document.documentElement.style.removeProperty('--deckit-move');
                delete window.knobTried;
                return settled && at === (was === 'true' ? 0 : 14);
            })()`);
            return { ...started, end };
        };
        const sliding = await knobMotion(false);
        check(
            "a switch's knob slides by the move spring, the token's length and curve, and settles where it goes",
            sliding?.runs && sliding.duration === sliding.length && sliding.length > 0 && sliding.curve && sliding.end,
            JSON.stringify(sliding)
        );
        const stillKnob = await knobMotion(true);
        check(
            "with reduced motion a switch's knob is where it goes at once",
            stillKnob && !stillKnob.runs && stillKnob.end,
            JSON.stringify(stillKnob)
        );
        // The overlay: a select opens its menu, keys move and pick, Escape and a press outside put a menu away. The
        // select is the page's second, a short one.
        const firstSelect = `document.querySelectorAll('.deckit-select')[1]`;
        const before = await parts?.evaluate(`${firstSelect}?.textContent`);
        // Scrolled first and clicked a frame later: a scroll that lands after a menu opened puts it away.
        await parts?.evaluate(`${firstSelect}.scrollIntoView()`);
        await sleep(200);
        await parts?.evaluate(`${firstSelect}.click()`);
        const opened = await until(() => partsOverlay?.evaluate(menus), 2000);
        check(
            'a select opens its menu',
            opened === 1,
            `${before} ${opened} ${await partsOverlay?.evaluate(`[...document.querySelectorAll('.deckit-menu')].map((m) => m.dataset.state + m.className).join()`)}`
        );
        // The menu is glass: the host lays a material under it, rounded as the menu is, at all of it once the menu is
        // still, and takes it off once the menu has closed.
        const menuMaterials = async (still = /./) =>
            ((await laidTrees()).windows || [])
                .map(({ tree }) => tree)
                .join('\n')
                .split('\n')
                .filter((line) => /^ *MaterialView .* radius 10(\.0)? material/.test(line) && still.test(line)).length;
        const laidUnder = await until(() => menuMaterials(/ material \d+$/), 2000);
        const menuTinted = await partsOverlay?.evaluate(
            `document.querySelector('.deckit-menu[data-state="open"]')?.hasAttribute('data-material')`
        );
        // A picture draws the material as the screen does: what is under the menu there blurred, not sharp, and the
        // same picture again without the material is the sharp one it was.
        const glassLaid = (await desktopLaid())?.layers ?? [];
        const glass = glassLaid.findLast(({ material, radius }) => material && radius === 10);
        const sharp = glassLaid.filter(({ material }) => !material);
        // Taken once what is under it is at rest: two sharp pictures alike.
        const resting = async () => {
            let last = null;
            for (let tries = 0; tries < 20; tries++) {
                const taken = await stagePicture(sharp, glass.rect);
                if (taken === last) return taken;
                last = taken;
                await sleep(100);
            }
            return last;
        };
        const pictured = glass && [
            await resting(),
            await stagePicture(glassLaid, glass.rect),
            await stagePicture(sharp, glass.rect),
        ];
        check(
            'a picture draws a material laid as the screen does, not the sharp pixels under it',
            !!pictured &&
                pictured.every((png) => typeof png === 'string') &&
                pictured[0] === pictured[2] &&
                pictured[1] !== pictured[0],
            JSON.stringify({
                pictured: pictured && pictured.map((png) => (typeof png === 'string' ? png.length : png)),
                same: pictured && [pictured[0] === pictured[2], pictured[1] === pictured[0]],
                glass,
                materials: glassLaid.filter(({ material }) => material),
            })
        );
        await partsOverlay?.key('ArrowDown', 'ArrowDown', 0, 40);
        await partsOverlay?.key('Enter', 'Enter', 0, 13);
        await sleep(400);
        const leftUnder = await menuMaterials();
        check(
            'an open menu has a material laid under it, rounded as it is, and none once it closes',
            laidUnder === 1 && menuTinted === true && leftUnder === 0,
            JSON.stringify({ laidUnder, menuTinted, leftUnder })
        );
        const after = await parts?.evaluate(`${firstSelect}?.textContent`);
        check(
            'the keys pick from it and close it',
            after !== before && !(await partsOverlay?.evaluate(menus)),
            `${before} -> ${after}`
        );
        // Configuration keeps the values set in its records, one record for each mod.
        const configurationFolder = path.join(home, 'records', 'configuration');
        const configurationKept = await until(
            () => fs.existsSync(configurationFolder) && fs.readdirSync(configurationFolder).length,
            2000
        );
        check("a mod's configuration set is kept in Configuration's records", configurationKept, configurationFolder);
        await parts?.evaluate(`${firstSelect}.click()`);
        await until(() => partsOverlay?.evaluate(menus), 2000);
        // A mod's menu is in its page's overlay, over everything on the desktop, at its window; the mod's page,
        // which draws nothing there, is under every window. Each read from the stage's `layers`, as both hosts lay them;
        // the seats' cursors, laid over all while the reader of Settings sits beside the local seat, are not the desktop.
        const partsFrame = async () => (await windowsNow()).find(({ mod }) => mod === PARTS)?.rect;
        const menuLaid = async () => {
            const layers = await layersNow();
            const top = layers.findLast((layer) => namesOf([layer])[0] !== 'cursors');
            const contents = await contentsAt(layers);
            const page = layers.findIndex((layer) => isModPage(layer, PARTS));
            return {
                over: isOverlay(top, PARTS),
                at: near(top?.rect, await partsFrame()),
                under: contents.length > 0 && page < Math.min(...contents),
                layers: namesOf(layers),
            };
        };
        const floated = await menuLaid();
        check(
            "a mod's menu is in its overlay, over the desktop at its window, and the mod's page is under the backdrop",
            floated.over && floated.at && floated.under,
            JSON.stringify(floated)
        );
        await partsOverlay?.key('Escape', 'Escape', 0, 27);
        await sleep(400);
        check('Escape puts a menu away', !(await partsOverlay?.evaluate(menus)), '');
        // Each window's frame and buttons are read where the host lays them as pages of their own, and the
        // desktop's page where it is one.
        const settled = await layersNow();
        const settledNames = namesOf(settled);
        const contents = await contentsAt(settled);
        const partOf = (kind, id) => settledNames.indexOf(`${kind}-${id}`);
        const windowIds = (await windowsNow()).map(({ id }) => id);
        const desktopAt = settledNames.findLastIndex((name) => name.startsWith('deckit://desktop'));
        check(
            "the backdrop is under every window, each window's frame under its content and its buttons over it, and the desktop's page over them, under the panel windows alone",
            contents.length > 3 &&
                contents.every((at, index) => at > -1 && (index === 0 || at > contents[index - 1])) &&
                settledNames.indexOf('backdrop') < contents[0] &&
                windowIds.every((id, index) => partOf('frame', id) < contents[index]) &&
                windowIds.every((id, index) => partOf('buttons', id) < 0 || partOf('buttons', id) > contents[index]) &&
                (desktopAt < 0 ||
                    (desktopAt > contents.at(-1) &&
                        settledNames.slice(desktopAt + 1).every((name) => !/^(frame|buttons)-/.test(name)))),
            JSON.stringify({ contents, layers: settledNames })
        );
        // A menu opened from a window behind the key window is drawn at that window, over all.
        await show('finder');
        await parts?.evaluate(`${firstSelect}.click()`);
        await until(() => partsOverlay?.evaluate(menus), 2000);
        const behind = await menuLaid();
        check(
            'a menu opened from a window behind the key window is drawn at that window, over all',
            behind.over && behind.at && (await keyMod()) === 'finder',
            JSON.stringify({ ...behind, key: await keyMod() })
        );
        await partsOverlay?.key('Escape', 'Escape', 0, 27);
        await until(async () => !(await partsOverlay?.evaluate(menus)), 2000);
        await show(PARTS);
        await parts?.evaluate(`${firstSelect}.click()`);
        await until(() => partsOverlay?.evaluate(menus), 2000);
        await partsOverlay?.evaluate(
            `document.body.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, button: 0 }))`
        );
        await sleep(400);
        check('a press outside puts a menu away', !(await partsOverlay?.evaluate(menus)), '');
        // The parts' window closes by its key, and Settings is the key window again.
        await parts?.key('w', 'KeyW', META, 87);
        await until(async () => !(await windowsNow()).some(({ mod }) => mod === PARTS), 3000);
        await show('settings');
        await settingsSection('Mods');
        const rowOf = (name) =>
            `[...document.querySelectorAll('.settings-mod')].find((row) => row.querySelector('.settings-mod-name')?.textContent === ${JSON.stringify(name)})`;
        await settings?.evaluate(`document.querySelector('.settings-body').scrollTo({ top: 0, behavior: 'instant' })`);
        // A mod's row, opened, tells what the mod has in each place deck keeps it, as the disk holds it.
        const filesIn = (folder) =>
            fs.existsSync(folder)
                ? fs
                      .readdirSync(folder, { withFileTypes: true })
                      .filter((entry) => !entry.name.startsWith('.'))
                      .reduce(
                          (sum, entry) => sum + (entry.isDirectory() ? filesIn(path.join(folder, entry.name)) : 1),
                          0
                      )
                : 0;
        const editorRow = `[...document.querySelectorAll('.settings-mod')].find((row) => row.querySelector('.settings-mod-name')?.textContent === 'Editor')`;
        await settings?.evaluate(`${editorRow}.querySelector('.settings-mod-row').click()`);
        const usageLine = `${editorRow}.querySelector('.settings-details-location > :last-child')?.textContent || ''`;
        // On the native host the row, closed after its details were read, is opened again by its button, so its usage
        // is read then, and the line after its folder under Location is read.
        const nativeUsage = async () => {
            const names = (await settingsRowWhole('Editor')).map(({ name }) => name);
            return names.includes('Location') ? names[names.indexOf('Location') + 2] || '' : '';
        };
        if (!settings) await settingsRowPress('Editor', 'Show details');
        const usage = await until(() => (settings ? settings.evaluate(usageLine) : nativeUsage()), 3000);
        const usageTurns = settingsTurns;
        await settings?.evaluate(`${editorRow}.querySelector('.settings-mod-row').click()`);
        if (!settings) await settingsRowPress('Editor', 'Hide details');
        const counted = (count, noun) => (count ? `${count} ${noun}${count === 1 ? '' : 's'}` : '');
        // What a layer keeps of the mod in its own state: the web engine its sessions and downloads, the shell the
        // frames of its windows.
        const stateOf = (folder, key) => {
            try {
                return JSON.parse(fs.readFileSync(path.join(home, 'state', folder, `${key}.json`), 'utf8'));
            } catch {
                return null;
            }
        };
        const layers = [
            ['web', ['web-sessions', 'web-downloads'].some((key) => stateOf('web', key)?.editor?.length > 0)],
            ['shell', Object.hasOwn(stateOf('shell', 'window-frames') ?? {}, 'editor')],
        ]
            .filter(([, keeps]) => keeps)
            .map(([name]) => name);
        // The row tells a layer's keeping by what Settings words it as, and any other name as it is.
        const keptText = { shell: 'window frames', web: 'site data and downloads' };
        const told = [
            counted(filesIn(path.join(home, 'data', 'editor')), 'data file'),
            counted(filesIn(path.join(home, 'records', 'editor')), 'record'),
            ...[
                ...layers,
                ...(fs.existsSync(path.join(home, 'principal-state'))
                    ? fs.readdirSync(path.join(home, 'principal-state'))
                    : []
                )
                    .filter((name) => fs.existsSync(path.join(home, 'principal-state', name, 'editor.json')))
                    .filter((name) => !layers.includes(name))
                    .sort(),
            ].map((name) => (Object.hasOwn(keptText, name) ? keptText[name] : name)),
        ].filter(Boolean);
        check(
            "a mod's row tells what it has where deck keeps it",
            usage === (told.length ? told : ['Nothing stored']).join(' · '),
            `${usage} (the disk holds ${JSON.stringify(told)})${settings ? '' : ` turns ${JSON.stringify(usageTurns)}`}`
        );

        // A folder dropped on the Mods section is asked about as a picked one is: one install refuses is told. While it
        // is over the section, the section says what a drop does there.
        const notMod = path.join(home, '..', 'not-a-mod');
        fs.mkdirSync(notMod, { recursive: true });
        const settingsId = (await windowsNow()).find(({ mod }) => mod === 'settings')?.content;
        // On the native host the Settings window's content rect on the desktop, and the name of the first line the
        // settings reader reads that `pattern` matches, or null.
        const settingsContent = async () => (await windowsNow()).find(({ mod }) => mod === 'settings')?.rect;
        const settingsSaid = async (pattern) =>
            (await settingsLines()).find((line) => pattern.test(line.name))?.name ?? null;
        // The Mods section's head, from the content's top left: on the native host its "Install Mod…" button or else
        // its first row, as the settings reader reads them.
        const nativeModsHead = async () => {
            const lines = await settingsSection('Mods');
            const rect = settingsRect(
                lines.find((line) => line.role === 'button' && line.name === 'Install Mod…') ??
                    lines.find((line) => line.role === 'group')
            );
            const content = await settingsContent();
            return rect && content && { x: rect.x - content.x + 20, y: rect.y - content.y + 10 };
        };
        const modsHead = settings
            ? await settings.evaluate(`(() => {
            const head = document.querySelector('.settings-mods .settings-section-head');
            head.scrollIntoView();
            const box = head.getBoundingClientRect();
            return { x: box.left + 20, y: box.top + 10 };
        })()`)
            : await nativeModsHead();
        // Files dropped at the Mods section's head, where it is read. On the native host the driver holds them over the
        // head first, as the web page's drop does before it lets go.
        const dropOnMods = (files) => (modsHead ? drop(settingsId, files) : Promise.resolve(null));
        const dropped = { files: [fs.realpathSync(notMod)], ...modsHead };
        if (!settings && modsHead) await drag(settingsId, modsHead);
        const dropping = settings ? dropOnMods(dropped) : null;
        const covered = await until(
            () =>
                settings
                    ? settings.evaluate(`getComputedStyle(document.querySelector('.settings-drop')).opacity === '1'`)
                    : settingsSaid(/^Drop to install mods$/),
            1000
        );
        // On the native host how many texts the settings reader reads, then those of drops and refusals, for a check
        // that fails.
        const textsRead = async () => {
            if (settings) return [];
            const texts = (await settingsLines()).filter((line) => line.role === 'text').map(({ name }) => name);
            return [texts.length, ...texts.filter((name) => /drop|mod folder|could not/i.test(name))];
        };
        check(
            'files dragged over the Mods section show where they install',
            covered,
            JSON.stringify({ modsHead, texts: (await textsRead()).slice(0, 8) })
        );
        await (dropping ?? dropOnMods(dropped));
        const toastText = `document.querySelector('.deckit-toast')?.textContent || ''`;
        const toastNow = async () =>
            settings ? settingsOverlay?.evaluate(toastText) : ((await settingsSaid(/ is not a mod folder: /)) ?? '');
        const refusedDrop = await until(async () => /^not-a-mod is not a mod folder: /.test(await toastNow()), 4000);
        check(
            'a folder dropped on the Mods section is installed as a dry run, as a picked one is, and one install refuses is told',
            refusedDrop,
            settings ? await toastNow() : JSON.stringify((await textsRead()).slice(0, 8))
        );
        // A second refusal stacks on the first, at the bottom right of the page, clear of its title bar.
        if (!settings && modsHead) await drag(settingsId, modsHead);
        await dropOnMods(dropped);
        const stackOf = `(() => {
            const toasts = [...document.querySelectorAll('.deckit-toast')];
            const stack = document.querySelector('.deckit-toasts')?.getBoundingClientRect();
            return stack && { count: toasts.length, right: innerWidth - stack.right, bottom: innerHeight - stack.bottom, top: stack.top };
        })()`;
        // On the native host the stack is the toasts the settings reader reads as alerts, their rects in the content's.
        const nativeStack = async () => {
            const rects = (await settingsLines()).filter((line) => line.role === 'alert').map(settingsRect);
            const content = await settingsContent();
            if (!content || !rects.length || rects.includes(null)) return null;
            return {
                count: rects.length,
                right: Math.round(content.x + content.width - Math.max(...rects.map((one) => one.x + one.width))),
                bottom: Math.round(content.y + content.height - Math.max(...rects.map((one) => one.y + one.height))),
                top: Math.round(Math.min(...rects.map((one) => one.y)) - content.y),
            };
        };
        const toastStackNow = () => (settings ? settingsOverlay?.evaluate(stackOf) : nativeStack());
        const stacked = await until(async () => (await toastStackNow())?.count === 2, 4000);
        const stackSeen = await toastStackNow();
        const nativeBar = async () => {
            const bar = settingsRect(
                (await settingsLines()).find((line) => line.role === 'toolbar' && line.name === 'Settings')
            );
            const content = await settingsContent();
            return bar && content ? bar.y + bar.height - content.y : null;
        };
        const titleBottom = settings
            ? await settings.evaluate(`document.querySelector('.deckit-title-bar').getBoundingClientRect().bottom`)
            : await nativeBar();
        // A seat reads whole points: a native edge may be a point off.
        const atEdge = (value) => Math.abs(value - 12) <= (settings ? 0 : 1);
        check(
            'toasts stack at the bottom right of the page, clear of its title bar',
            stacked && atEdge(stackSeen.right) && atEdge(stackSeen.bottom) && stackSeen.top >= titleBottom,
            JSON.stringify({ stackSeen, titleBottom })
        );
        // A failure stays until it is closed: closed here, so its overlay is off the page for what follows. On the
        // native host each toast's Close is pressed by the local seat.
        await settingsOverlay?.evaluate(
            `document.querySelectorAll('.deckit-toast button[title="Close"]').forEach((close) => close.click())`
        );
        const toastsLeft = async () =>
            settings
                ? settingsOverlay?.evaluate(`document.querySelectorAll('.deckit-toast').length`)
                : (await settingsLines()).filter((line) => line.role === 'alert').length;
        // A toast's own Close, after its alert: the window's title bar has one too.
        for (let left = await toastsLeft(); !settings && left > 0; left = await toastsLeft()) {
            const lines = await settingsLines();
            const close = lines
                .slice(lines.findIndex((line) => line.role === 'alert') + 1)
                .find((line) => line.role === 'button' && line.name === 'Close');
            if (!(await settingsPress(close))) break;
            if (!(await until(async () => (await toastsLeft()) < left, 2000))) break;
        }
        await until(async () => !(await toastsLeft()), 3000);
        // A folder whose package file names a mod not installed is dry run through deckit/packages: the Mods section
        // says so in place, naming each mod missing with the version it needs, with a way to pick again, and no sheet.
        const needsAbsent = path.join(home, '..', 'needs-absent');
        fs.mkdirSync(needsAbsent, { recursive: true });
        fs.writeFileSync(
            path.join(needsAbsent, 'manifest.toml'),
            'id = "needs-absent"\nname = "Needs Absent"\nversion = "1.0.0"\napi = "1.0.0"\nmain = "main.js"\n'
        );
        fs.writeFileSync(path.join(needsAbsent, 'main.js'), 'module.exports = class { start() {} };\n');
        fs.writeFileSync(path.join(needsAbsent, 'package.toml'), '[dependencies]\nabsent-mod = "1.2"\n');
        const droppedNeeds = { files: [fs.realpathSync(needsAbsent)], ...modsHead };
        if (!settings && modsHead) await drag(settingsId, modsHead);
        await dropOnMods(droppedNeeds);
        const unmetOf = `(() => {
            const notice = document.querySelector('.settings-mods .deckit-notice');
            return notice && !notice.hidden && {
                text: notice.querySelector('.deckit-notice-text').textContent,
                role: notice.getAttribute('role'),
                buttons: [...notice.querySelectorAll('button')].map((one) => one.textContent),
            };
        })()`;
        // On the native host the notice is the alert the settings reader reads over the list: its text and buttons.
        const nativeUnmet = async () => {
            const lines = await settingsLines();
            const at = lines.findIndex((line) => line.role === 'text' && line.name.startsWith('Could not install '));
            if (at < 0) return null;
            const after = lines.slice(at + 1);
            const end = after.findIndex((line) => line.role !== 'button');
            // A text a seat cuts with `…` is read whole from its alert's node.
            const alert = lines[at - 1];
            const whole =
                lines[at].name.endsWith('…') && alert?.ref
                    ? seatLines(settingsSeat.as('read', 'node', alert.ref)).find(
                          (line) => line.role === 'text' && line.name.startsWith('Could not install ')
                      )?.name
                    : undefined;
            return {
                text: whole ?? lines[at].name,
                role: lines[at - 1]?.role,
                buttons: after.slice(0, end < 0 ? after.length : end).map((line) => line.name),
            };
        };
        const unmetShown = await until(() => (settings ? settings.evaluate(unmetOf) : nativeUnmet()), 4000);
        const sheetShown = settings
            ? await settingsOverlay?.evaluate(`!!document.querySelector('.deckit-modal')`)
            : (await settingsLines()).some((line) => line.role === 'dialog');
        check(
            'a folder whose dependency is not installed is said over the list, naming it and its version, with no sheet',
            unmetShown?.text ===
                'Could not install Needs Absent: it needs absent-mod 1.2 (not installed). Install it first.' &&
                unmetShown.role === 'alert' &&
                JSON.stringify(unmetShown.buttons) === '["Choose Another Folder…"]' &&
                !sheetShown,
            JSON.stringify({ unmetShown, sheetShown, texts: unmetShown ? undefined : (await textsRead()).slice(0, 8) })
        );
        await settingsSeat.leaves();
        const browserPage = await page('deckit://browser.mod');
        const browser = await windowOf('browser');
        // A tab's page is reached through its element, which names it once main has given it its id.
        const shownPage = `[...document.querySelectorAll('[data-web-page]')].find((element) => element.style.visibility === 'visible')?.dataset.webPage`;
        const front = webPage(await until(() => browser?.evaluate(shownPage), 3000));
        const store = (await front.state())?.store;
        check(
            'browser web page is in its own session',
            store === storeOf(path.dirname(home), `persist:${appId}:browser:web`),
            store
        );
        const pagesShown = `document.querySelectorAll('[data-web-page]').length`;
        const asleep = await browser?.evaluate(pagesShown);
        check('a tab brought back sleeps until it comes to the front', asleep === 1, asleep);
        // A tab's row is found by its address, which its label carries: its title changes as its page loads.
        const pressTab = (url) =>
            browser?.evaluate(
                `[...document.querySelectorAll('.browser-row-label')].find((label) => label.title === '${url}')?.click()`
            );
        await pressTab(BEHIND_TAB);
        const woken = await until(async () => (await browser?.evaluate(pagesShown)) === 2, 3000);
        check('a tab asleep wakes as it comes to the front', woken, await browser?.evaluate(pagesShown));
        await pressTab(FRONT_TAB);
        const shownAt = async () => (await webPage(await browser?.evaluate(shownPage)).state())?.url;
        const frontAgain = await until(async () => (await shownAt()) === FRONT_TAB, 3000);
        check('a tab woken before comes back to the front', frontAgain, await shownAt());
        // A tab's icon stays drawn as its page tells a new title and as it loads again: its row and the icon in it
        // are the same elements throughout, and nothing in the icon's box changes.
        const frontRow = `[...document.querySelectorAll('.browser-tab')].find((row) =>
            row.querySelector('.browser-row-label').title === '${FRONT_TAB}')`;
        const iconDrawn = await until(
            () =>
                browser?.evaluate(`(() => {
                    const box = ${frontRow}?.querySelector('.deckit-row-glyph > span');
                    if (!box?.firstElementChild || box.querySelector('.deckit-spinner')) return false;
                    const held = (window.iconHeld = { row: ${frontRow}, drawn: box.firstElementChild, changes: 0 });
                    new MutationObserver((records) => (held.changes += records.length)).observe(box, {
                        childList: true,
                        subtree: true,
                        attributes: true,
                    });
                    return true;
                })()`),
            3000
        );
        const frontPage = webPage(await browser?.evaluate(shownPage));
        const labelled = (title) =>
            until(
                () => browser?.evaluate(`${frontRow}?.querySelector('.browser-row-label').textContent === '${title}'`),
                3000
            );
        await frontPage.evaluate(`(document.title = 'Retitled', true)`);
        const tabRetitled = await labelled('Retitled');
        await frontPage.evaluate(`(location.reload(), true)`);
        // The title the page had again says it loaded again; the sidebar has drawn the end of the load a moment after.
        const tabReloaded = await labelled('Example Domain');
        await until(async () => (await frontPage.state())?.loading === false, 8000);
        await sleep(300);
        const iconHeld = await browser?.evaluate(`(() => {
            const row = ${frontRow};
            return {
                row: row === window.iconHeld.row,
                icon: row?.querySelector('.deckit-row-glyph > span').firstElementChild === window.iconHeld.drawn,
                changes: window.iconHeld.changes,
            };
        })()`);
        check(
            "a tab's icon stays drawn, untouched, as its page tells a new title and loads again",
            iconDrawn && tabRetitled && tabReloaded && iconHeld?.row && iconHeld.icon && iconHeld.changes === 0,
            JSON.stringify({ iconDrawn, tabRetitled, tabReloaded, iconHeld })
        );
        // What a site is told the browser is: the Safari whose WebKit shows it, and nothing of deckit's in its world.
        const identity = await front.evaluate(
            `({ agent: navigator.userAgent, hints: 'userAgentData' in navigator, webkit: typeof window.webkit })`
        );
        check(
            'a web page is told the Safari it runs on, with no name the app adds',
            /Version\/[\d.]+ Safari\/605\.1\.15$/.test(identity?.agent || '') &&
                !/Electron|Deckit|Chrome/.test(identity.agent) &&
                !identity.hints,
            JSON.stringify(identity)
        );
        check(
            "a web page's own world has no way to deckit",
            identity?.webkit === 'undefined',
            JSON.stringify(identity)
        );
        const toolbar = await browser?.evaluate(`(() => {
            const bar = document.querySelector('.browser-toolbar');
            const shown = [...document.querySelectorAll('[data-web-page]')].find((element) => element.style.visibility === 'visible');
            return {
                bar: Math.round(bar.getBoundingClientRect().bottom),
                page: Math.round(shown.getBoundingClientRect().top),
                field: !!bar.querySelector('.browser-address-field'),
                titled: document.documentElement.hasAttribute('data-deckit-title-bar'),
            };
        })()`);
        check(
            "the browser's page starts under its toolbar, which holds the address in the window's title bar",
            toolbar?.bar > 0 && toolbar.page >= toolbar.bar && toolbar.field && toolbar.titled,
            JSON.stringify(toolbar)
        );
        // WebKit's view of the front tab, in the Browser's page's view, where the tab's element is, while the Browser
        // is on screen.
        const onScreen = await keyMod();
        await show('browser');
        // A press on the toolbar in the window's title bar, on nothing in it, and a drag move the Browser's window with
        // the pointer, and the frame it is left at is kept in the shell's state, by its mod and its window's name. It is
        // moved half a cascade step off the windows that open cascaded, so it lands on no edge of theirs.
        const browserFrame = async () => (await windowsNow()).find(({ mod }) => mod === 'browser')?.rect;
        const dragFrom = await browser?.evaluate(`(() => {
            const toolbar = document.querySelector('.browser-toolbar');
            const bar = toolbar.getBoundingClientRect();
            const y = Math.round(bar.top + bar.height / 2);
            for (let x = Math.round(bar.right) - 8; x > bar.left; x -= 4) {
                if (document.elementFromPoint(x, y) === toolbar) return { x, y };
            }
            return null;
        })()`);
        const movedFrom = await browserFrame();
        const movedBy = (rect) => rect?.x === movedFrom?.x + 36 && rect.y === movedFrom.y + 12;
        if (dragFrom && movedFrom) {
            const contentId = (await windowsNow()).find(({ mod }) => mod === 'browser').content;
            const mouse = (type, { x, y }) => mouseIn(contentId, { type, x, y });
            await mouse('down', dragFrom);
            await mouse('dragged', { x: dragFrom.x + 36, y: dragFrom.y + 12 });
            // The window has moved under the pointer: the point it is let go at is where it was pressed in the page.
            await until(async () => movedBy(await browserFrame()), 2000);
            await mouse('up', dragFrom);
        }
        const movedTo = await until(async () => {
            const at = await browserFrame();
            return movedBy(at) && at;
        }, 2000);
        check(
            "a drag of a window's title bar over its content moves the window with the pointer",
            !!movedTo,
            JSON.stringify({ dragFrom, movedFrom, now: await browserFrame() })
        );
        const framesKept = path.join(home, 'state', 'shell', 'window-frames.json');
        const keptFrame = () => {
            try {
                return JSON.parse(fs.readFileSync(framesKept, 'utf8'));
            } catch {
                return null;
            }
        };
        check(
            "the frame a window is left at is kept in the shell's state, by its mod and its window's name",
            await until(() => near(keptFrame()?.browser?.main, movedTo), 2000),
            JSON.stringify(keptFrame()?.browser)
        );
        // What a site hands over as a file to keep is written to the Downloads folder under its name once the Browser's
        // question is answered, and the tab stays on its page. One refused is not written and not listed.
        const server = require('http').createServer((_request, response) => {
            response.writeHead(200, {
                'Content-Type': 'text/csv',
                'Content-Disposition': 'attachment; filename="report.csv"',
            });
            response.end('a,b\n1,2\n');
        });
        await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
        const shownPageId = await browser?.evaluate(shownPage);
        const download = () => load(shownPageId, `http://127.0.0.1:${server.address().port}/`);
        const answerDownload = (label) =>
            until(async () => {
                const overlay = await overlayOf(browserPage);
                return overlay?.evaluate(`(() => {
                    const title = document.querySelector('.deckit-modal-title');
                    const button = [...document.querySelectorAll('.deckit-modal-actions button')].find(
                        (button) => button.textContent === ${JSON.stringify(label)}
                    );
                    if (!title || !button) return '';
                    button.click();
                    return title.textContent;
                })()`);
            }, 5000);
        await download();
        const refusedTitle = await answerDownload('Cancel');
        await until(
            async () => !(await (await overlayOf(browserPage))?.evaluate(`!!document.querySelector('.deckit-modal')`)),
            2000
        );
        await download();
        const askedTitle = await answerDownload('Download');
        check(
            'the Browser asks before a download is saved',
            refusedTitle === 'Download “report.csv”?' && askedTitle === refusedTitle,
            [refusedTitle, askedTitle]
        );
        const report = await until(() => downloaded('report.csv'), 5000);
        server.close();
        const refusedWritten = (await downloaded('report (2).csv')) !== null;
        check(
            'a file a site hands over is downloaded under its name, and one refused is not',
            report === 'a,b\n1,2\n' && refusedWritten === false,
            [report, refusedWritten]
        );
        check('the tab that downloaded stays on its page', (await shownAt()) === FRONT_TAB, await shownAt());
        // A window a tab's page opens is a tab after it that is the site's window: the page holds it and the window
        // knows its opener. Opened again by its name, the same tab is reused.
        {
            const site = require('http').createServer((request, response) => {
                response.writeHead(200, { 'Content-Type': 'text/html' });
                if (request.url === '/child') {
                    return response.end('<script>window.opener && window.opener.postMessage("hello", "*")</script>');
                }
                response.end(`<button style="position:fixed;inset:0" onclick="
                    held = window.open('/child', 'named') ? 'held' : 'lost';
                    pressed++;
                    show();
                ">open</button><script>
                    let held = '', pressed = 0, heard = 0;
                    const show = () => (document.title = held + ' ' + pressed + ' ' + heard);
                    addEventListener('message', () => (heard++, show()));
                </script>`);
            });
            await new Promise((resolve) => site.listen(0, '127.0.0.1', resolve));
            const openerPage = `http://127.0.0.1:${site.address().port}/`;
            const tabs = `document.querySelectorAll('.browser-row-label').length`;
            const tabsBefore = await browser?.evaluate(tabs);
            const openerId = await browser?.evaluate(shownPage);
            await load(openerId, openerPage);
            await until(
                async () => (await shownAt()) === openerPage && !(await webPage(openerId).state())?.loading,
                5000
            );
            // A dialog the browser's content asks, or the site laid in it, is drawn in the browser's window and
            // answered by a press on its part there; while the site's waits, the rest of the window takes a press. A
            // seat reads it by its refs in the window's reading, presses its parts and types into its field, as
            // reading.js's seat does. Each is started so the call that asks it returns at once, as a page that waits
            // runs nothing.
            {
                const own = (await windowsNow()).filter(({ mod }) => mod === 'browser').at(-1);
                const reader = await sitting(home, 'dialog-reader', 'Dialog Reader');
                const at = `w${own?.id}.dialog`;
                const up = (kind) =>
                    until(() => {
                        const read = reader.as('read', 'window', `w${own?.id}`);
                        return read.includes(` ${at}.ok`) && (kind === 'prompt') === read.includes(` ${at}.field`);
                    }, 4000);
                const asks = (call) => browser?.evaluate(`setTimeout(() => (window.deckitAnswer = ${call})), true`);
                const answer = () => until(async () => (await browser?.evaluate('window.deckitAnswer')) ?? null, 4000);
                await asks(`confirm('Keep the tabs?')`);
                if (await up('confirm')) reader.as('press', `${at}.ok`);
                const confirmAnswer = await answer();
                check(
                    "a window's content's confirm is drawn in its window and answered true by a press on OK",
                    confirmAnswer === true,
                    String(confirmAnswer)
                );
                await browser?.evaluate('delete window.deckitAnswer');
                await asks(`prompt('Name the tab', '')`);
                if (await up('prompt')) {
                    reader.as('press', `${at}.field`);
                    reader.as('type', 'Reading');
                    await sleep(300);
                    reader.as('press', `${at}.ok`);
                }
                const promptAnswer = await answer();
                check(
                    "a window's content's prompt is answered by the text typed in its field",
                    promptAnswer === 'Reading',
                    JSON.stringify(promptAnswer)
                );
                await browser?.evaluate(`delete window.deckitAnswer; window.deckitPressed = 0;
                    addEventListener('pointerdown', () => window.deckitPressed++, { capture: true })`);
                const site = webPage(openerId);
                await site.evaluate(`setTimeout(() => (alert('Saved'), (window.deckitAlerted = true))), true`);
                const alertUp = await up('alert');
                await browser?.press('.browser-toolbar');
                const pressedBeside = await until(
                    async () => (await browser?.evaluate('window.deckitPressed')) > 0,
                    3000
                );
                const waits = await Promise.race([site.evaluate('1'), sleep(1500).then(() => 'waits')]);
                reader.as('press', `${at}.ok`);
                const alerted = await until(async () => (await site.evaluate('window.deckitAlerted')) === true, 4000);
                await reader.leaves();
                check(
                    "a laid page's alert waits in its window while the rest of the window takes a press, until OK",
                    !!alertUp && !!pressedBeside && waits === 'waits' && !!alerted,
                    JSON.stringify({ drawn: !!alertUp, pressedBeside, waits, alerted })
                );
            }
            // What the page's press answered, down and up: `{ error }` for one refused.
            const press = async () => {
                const answers = [];
                for (const type of ['down', 'up']) answers.push(await mouseIn(openerId, { type, x: 40, y: 40 }));
                return answers;
            };
            await press();
            const titled = async () => (await webPage(openerId).state())?.title;
            const heard = await until(async () => (await titled()) === 'held 1 1', 5000);
            const added = await until(async () => (await browser?.evaluate(tabs)) === tabsBefore + 1, 3000);
            const beside = await browser?.evaluate(`(() => {
                const labels = [...document.querySelectorAll('.browser-row-label')].map((label) => label.title);
                return labels.indexOf('${openerPage}child') === labels.indexOf('${openerPage}') + 1;
            })()`);
            check(
                "a tab's window is a tab after it, held by the page, which hears from it",
                heard && added && beside,
                JSON.stringify({ title: await titled(), tabs: await browser?.evaluate(tabs), beside })
            );
            await pressTab(openerPage);
            await until(async () => (await shownAt()) === openerPage, 3000);
            // The Browser shows the tab before its page is back in the window: it is pressed once it is on screen.
            const visible = `document.visibilityState`;
            const onScreen = await until(async () => (await webPage(openerId).evaluate(visible)) === 'visible', 3000);
            const pressedAgain = await press();
            await until(async () => (await titled()) === 'held 2 2', 8000);
            check(
                'a window opened again by its name is the same tab',
                (await titled()) === 'held 2 2' && (await browser?.evaluate(tabs)) === tabsBefore + 1,
                JSON.stringify({ title: await titled(), tabs: await browser?.evaluate(tabs), onScreen, pressedAgain })
            );
            await pressTab(`${openerPage}child`);
            const windowId = await until(async () => {
                const id = await browser?.evaluate(shownPage);
                return id !== openerId && id;
            }, 3000);
            await load(windowId, `${openerPage}moved`);
            const moved = await until(
                async () => (await webPage(windowId).state())?.url === `${openerPage}moved`,
                5000
            );
            check(
                "a tab's window loads an address as any tab does",
                moved,
                JSON.stringify(await webPage(windowId).state())
            );
            // The tabs this made go, so the tab the next opens a tab from is the one in front.
            const made = `[...document.querySelectorAll('.browser-row-label')]
                .map((label) => label.title)
                .find((title) => title.startsWith('${openerPage}') && title !== '${openerPage}')`;
            for (let left = await browser?.evaluate(made); left; left = await browser?.evaluate(made)) {
                const count = await browser?.evaluate(tabs);
                await pressTab(left);
                await browser?.key('w', 'KeyW', META, 87);
                if (!(await until(async () => (await browser?.evaluate(tabs)) < count, 2000))) break;
            }
            site.close();
            await pressTab(openerPage);
            await load(openerId, FRONT_TAB);
            await until(async () => (await shownAt()) === FRONT_TAB, 5000);
        }
        // A link to a file that opens a tab: the tab, which shows no page, closes once the download is asked about, and
        // the tab the link is in stays.
        {
            let goneAsked = false;
            const site = require('http').createServer((request, response) => {
                if (request.url === '/gone.csv') {
                    goneAsked = true;
                    return request.socket.destroy();
                }
                if (request.url === '/file') {
                    response.writeHead(200, {
                        'Content-Type': 'text/csv',
                        'Content-Disposition': 'attachment; filename="opened.csv"',
                    });
                    return response.end('c,d\n3,4\n');
                }
                response.writeHead(200, { 'Content-Type': 'text/html' });
                const link = request.url === '/failing' ? 'href="/gone.csv" download' : 'href="/file" target="_blank"';
                response.end(`<a ${link} style="position:fixed;inset:0;display:block">a file</a>`);
            });
            await new Promise((resolve) => site.listen(0, '127.0.0.1', resolve));
            const linkPage = `http://127.0.0.1:${site.address().port}/`;
            const tabs = `document.querySelectorAll('.browser-row-label').length`;
            const tabsBefore = await browser?.evaluate(tabs);
            const linkPageId = await browser?.evaluate(shownPage);
            await load(linkPageId, linkPage);
            await until(
                async () => (await shownAt()) === linkPage && !(await webPage(linkPageId).state())?.loading,
                5000
            );
            for (const type of ['down', 'up']) await mouseIn(linkPageId, { type, x: 40, y: 40 });
            const opened = await until(async () => (await browser?.evaluate(tabs)) === tabsBefore + 1, 3000);
            const asked = await answerDownload('Download');
            const closed = await until(async () => (await browser?.evaluate(tabs)) === tabsBefore, 3000);
            const saved = await until(() => downloaded('opened.csv'), 5000);
            check(
                'a tab a link opened for a file closes once the download is asked, and the file is saved',
                opened && asked === 'Download “opened.csv”?' && closed && saved === 'c,d\n3,4\n',
                JSON.stringify({ opened, asked, closed, saved, tabs: await browser?.evaluate(tabs) })
            );
            check('the tab with the link stays on its page', (await shownAt()) === linkPage, await shownAt());
            // A link to a file that fails before it is answered is listed as failed, and its tab stays on its page.
            const failingPage = `${linkPage}failing`;
            await load(linkPageId, failingPage);
            await until(
                async () => (await shownAt()) === failingPage && !(await webPage(linkPageId).state())?.loading,
                5000
            );
            for (const type of ['down', 'up']) await mouseIn(linkPageId, { type, x: 40, y: 40 });
            // The site is asked for the file before the tab leaves its page: a load before that drops the download.
            const goneAskedNow = await until(() => goneAsked, 3000);
            check(
                'the tab whose file failed stays on its page',
                goneAskedNow && (await shownAt()) === failingPage,
                JSON.stringify({ asked: goneAskedNow, at: await shownAt() })
            );
            site.close();
            await load(linkPageId, FRONT_TAB);
            await until(async () => (await shownAt()) === FRONT_TAB, 5000);
        }
        // A load refused at its address shows the Browser's failure page in the page's place, at the address that
        // failed, with its game at rest; Try Again loads the address again, which shows the page once it answers.
        {
            const held = require('net').createServer();
            await new Promise((resolve) => held.listen(0, '127.0.0.1', resolve));
            const port = held.address().port;
            await new Promise((resolve) => held.close(resolve));
            const refused = `http://127.0.0.1:${port}/`;
            const tabId = await browser?.evaluate(shownPage);
            await load(tabId, refused);
            const failureOf = `(() => {
                const page = document.querySelector('.browser-failure[data-shown]');
                const tab = document.querySelector('[data-web-page="${tabId}"]');
                return page && {
                    title: page.querySelector('.browser-failure-title').textContent,
                    address: page.querySelector('.browser-failure-address').textContent,
                    retry: [...page.querySelectorAll('button')].map((one) => one.textContent).join(),
                    game: !!page.querySelector('.browser-game canvas'),
                    said: page.querySelector('.browser-game-line span').textContent,
                    hidden: tab.style.visibility === 'hidden',
                    place: document.querySelector('.browser-address-place')?.textContent,
                };
            })()`;
            const failure = await until(() => browser?.evaluate(failureOf), 5000);
            check(
                "a load refused shows the Browser's failure page at the address, with Try Again and the game at rest",
                failure?.title === 'The site refused to connect' &&
                    failure.address === refused &&
                    failure.retry === 'Try Again' &&
                    failure.game &&
                    failure.said === 'Press Space to start' &&
                    failure.hidden &&
                    String(failure.place).includes('127.0.0.1'),
                JSON.stringify(failure)
            );
            const site = require('http').createServer((_request, response) => {
                response.writeHead(200, { 'Content-Type': 'text/html' });
                response.end('<title>Back</title><p>back</p>');
            });
            await new Promise((resolve) => site.listen(port, '127.0.0.1', resolve));
            await browser?.evaluate(`[...document.querySelectorAll('.browser-failure button')]
                .find((one) => one.textContent === 'Try Again')?.click()`);
            const answered = await until(
                async () =>
                    (await shownAt()) === refused &&
                    !(await browser?.evaluate(`!!document.querySelector('.browser-failure[data-shown]')`)),
                5000
            );
            check(
                'Try Again loads the address that failed, and the page shows once it answers',
                answered,
                JSON.stringify({ at: await shownAt(), failure: await browser?.evaluate(failureOf) })
            );
            site.close();
            await load(tabId, FRONT_TAB);
            await until(async () => (await shownAt()) === FRONT_TAB, 5000);
        }
        // A site that focuses a field of its own as it loads does not take the keyboard from the address being edited;
        // an address typed and gone to gives the page the keyboard.
        {
            const site = require('http').createServer((_request, response) => {
                response.writeHead(200, { 'Content-Type': 'text/html' });
                response.end('<input autofocus>');
            });
            await new Promise((resolve) => site.listen(0, '127.0.0.1', resolve));
            const focusing = `http://127.0.0.1:${site.address().port}/`;
            const tabId = await browser?.evaluate(shownPage);
            const holder = `(() => {
                const held = document.activeElement;
                return held?.dataset.webPage ? 'page ' + held.dataset.webPage : held?.className || '';
            })()`;
            await browser?.key('l', 'KeyL', META, 76);
            await load(tabId, focusing);
            await until(async () => (await shownAt()) === focusing && !(await webPage(tabId).state())?.loading, 5000);
            await sleep(600);
            const kept = await browser?.evaluate(holder);
            check(
                'a site focusing its own field leaves the address being edited the keyboard',
                kept === 'browser-address-input',
                kept
            );
            await browser?.type(FRONT_TAB);
            await browser?.key('Enter', 'Enter', 0, 13);
            await until(async () => (await shownAt()) === FRONT_TAB, 5000);
            const given = await browser?.evaluate(holder);
            check('an address gone to gives the page the keyboard', given === `page ${tabId}`, given);
            site.close();
        }
        // A page visited is offered under the address as part of its title is typed, and Down and Return open it.
        {
            const site = require('http').createServer((_request, response) => {
                response.writeHead(200, { 'Content-Type': 'text/html' });
                response.end('<title>Visited Offer</title><p>visited</p>');
            });
            await new Promise((resolve) => site.listen(0, '127.0.0.1', resolve));
            const visitedAt = `http://127.0.0.1:${site.address().port}/`;
            const tabId = await browser?.evaluate(shownPage);
            await load(tabId, visitedAt);
            await until(async () => (await shownAt()) === visitedAt && !(await webPage(tabId).state())?.loading, 5000);
            await load(tabId, FRONT_TAB);
            await until(async () => (await shownAt()) === FRONT_TAB, 5000);
            const browserLayers = await overlayOf(browserPage);
            await browser?.key('l', 'KeyL', META, 76);
            await browser?.type('visited off');
            const rowsOffered = `(() => {
                const rows = [...document.querySelectorAll('.deckit-menu-row')].map((row) => ({
                    label: row.querySelector('.deckit-menu-label')?.textContent,
                    hint: row.querySelector('.deckit-menu-hint')?.textContent,
                    icon: !!row.querySelector('.deckit-menu-icon > span'),
                    active: row.hasAttribute('data-active'),
                }));
                return rows.length ? rows : null;
            })()`;
            const offered = await until(() => browserLayers?.evaluate(rowsOffered), 3000);
            check(
                'a page visited is offered under the address being typed, with its icon, none picked',
                offered?.length === 1 &&
                    offered[0].label === 'Visited Offer' &&
                    offered[0].hint === visitedAt.replace('http://', '') &&
                    offered[0].icon &&
                    !offered[0].active,
                offered
            );
            await browser?.key('ArrowDown', 'ArrowDown', 0, 40);
            await browser?.key('Enter', 'Enter', 0, 13);
            const opened = await until(async () => (await shownAt()) === visitedAt, 5000);
            const closed = await browserLayers?.evaluate(`!document.querySelector('.deckit-menu-row')`);
            check('Down and Return open the page offered', opened && closed, { at: await shownAt(), closed });
            site.close();
            await load(tabId, FRONT_TAB);
            await until(async () => (await shownAt()) === FRONT_TAB, 5000);
        }
        // A new tab shows the start page, with no web page shown over it, and its address being edited.
        {
            const tabCount = `document.querySelectorAll('.browser-row-label').length`;
            const before = await browser?.evaluate(tabCount);
            await browser?.key('t', 'KeyT', META, 84);
            const opened = await until(async () => (await browser?.evaluate(tabCount)) === before + 1, 3000);
            await sleep(300);
            const started = await browser?.evaluate(`({
                start: !!document.querySelector('.browser-start[data-shown]'),
                held: document.activeElement?.className || '',
                shown: [...document.querySelectorAll('[data-web-page]')].some((element) => element.style.visibility === 'visible'),
            })`);
            check(
                'a new tab shows the start page and has its address being edited',
                opened && started?.start && !started.shown && started.held === 'browser-address-input',
                JSON.stringify({ opened, ...started })
            );
            const recent = await browser?.evaluate(`(() => {
                const group = [...document.querySelectorAll('.browser-start-group')]
                    .find((each) => each.querySelector('.browser-start-heading').textContent === 'Recently Visited');
                return group && [...group.querySelectorAll('.browser-start-tile')].map((tile) => ({
                    name: tile.querySelector('.browser-start-title').textContent,
                    icon: !!tile.querySelector('.browser-start-favicon'),
                }));
            })()`);
            check(
                'the start page shows the sites visited last, the latest first, each with its icon',
                recent?.[0]?.name === 'Example Domain' &&
                    recent.some(({ name }) => name === 'Visited Offer') &&
                    recent.every(({ icon }) => icon),
                JSON.stringify(recent)
            );
            await browser?.key('w', 'KeyW', META, 87);
            const closedTab = await until(async () => (await browser?.evaluate(tabCount)) === before, 3000);
            check(
                "⌘W the Browser's window handles closes its tab, and the shell's Close Window does not run",
                closedTab && (await windowsNow()).some(({ mod }) => mod === 'browser'),
                await windowsNow()
            );
            await pressTab(FRONT_TAB);
            await until(async () => (await shownAt()) === FRONT_TAB, 3000);
        }
        // A key a tab's web page did not handle is next the Browser window's document's, where its element is: ⌘W with
        // the keyboard in the web page closes the tab, and the window stays.
        {
            const site = require('http').createServer((_request, response) => {
                response.writeHead(200, { 'Content-Type': 'text/html' });
                response.end('<p>a page</p>');
            });
            await new Promise((resolve) => site.listen(0, '127.0.0.1', resolve));
            const plain = `http://127.0.0.1:${site.address().port}/`;
            const tabCount = `document.querySelectorAll('.browser-row-label').length`;
            const before = await browser?.evaluate(tabCount);
            await browser?.key('t', 'KeyT', META, 84);
            await until(async () => (await browser?.evaluate(tabCount)) === before + 1, 3000);
            await browser?.type(plain);
            await browser?.key('Enter', 'Enter', 0, 13);
            const tabId = await until(async () => (await shownAt()) === plain && browser?.evaluate(shownPage), 5000);
            const held = `document.activeElement?.dataset.webPage`;
            await until(async () => (await browser?.evaluate(held)) === String(tabId), 3000);
            // A page takes input once it is on screen, laid in its window's stage.
            const laidPage = async () =>
                (await laidNow()).some(({ stages }) =>
                    stages.some(({ pages: laid }) => laid.some(({ id }) => String(id) === String(tabId)))
                );
            await until(laidPage, 3000);
            await (await pageById(tabId))?.key('w', 'KeyW', META);
            const closedTab = await until(async () => (await browser?.evaluate(tabCount)) === before, 3000);
            check(
                "⌘W in a tab's web page closes the tab, and the Browser's window stays",
                closedTab && (await windowsNow()).some(({ mod }) => mod === 'browser'),
                JSON.stringify({ tabs: await browser?.evaluate(tabCount), windows: await windowsNow() })
            );
            site.close();
            await pressTab(FRONT_TAB);
            await until(async () => (await shownAt()) === FRONT_TAB, 3000);
        }
        // The host's menu has the app's items, Quit among them, and the Edit items a text field copies and pastes
        // through, and none for closing or minimizing a window: those are the shell's keys, after the content.
        {
            const roles = await menuRoles();
            check(
                "the host's menu quits and edits, and does not close or minimize a window",
                ['quit', 'copy', 'paste', 'selectall'].every((role) => roles?.includes(role)) &&
                    !roles?.some((role) => ['close', 'minimize'].includes(role)),
                roles
            );
        }
        // Find is a bar on a layer over the page, in the Browser's overlay, which takes the pointer only where the bar
        // lies, and has the focus as it opens; closed, the overlay is off the page, which has the keyboard again.
        {
            const laidPages = async () =>
                (await laidNow()).flatMap(({ stages }) => stages.flatMap(({ pages: laid }) => laid));
            const overlaid = async () =>
                (await laidPages()).find(({ name, input }) => name === 'deckit-overlay' && input?.length);
            const responderIs = async (id) => (await laidPages()).some((laid) => laid.id === id && laid.responder);
            await browser?.key('f', 'KeyF', META, 70);
            const overlay = await until(() => overlayOf(browserPage), 3000);
            // Once it has shown: as it fades in, it grows to its size.
            const panelNow = () =>
                overlay?.evaluate(`(() => {
                    const found = document.querySelector('.browser-find')?.getBoundingClientRect();
                    return found && { x: found.x, y: found.y, width: found.width, height: found.height };
                })()`);
            let panel = null;
            let laid = null;
            const matched = await until(async () => {
                panel = await panelNow();
                laid = await overlaid();
                return !!panel && laid?.input.length === 1 && near(laid.input[0], panel);
            }, 3000);
            check(
                'the find bar is on a layer over the page, and its overlay takes the pointer only where it lies',
                matched,
                JSON.stringify({ panel, input: laid?.input })
            );
            // The keyboard the page has goes to the overlay only in a key window, which this app, never active, lacks.
            const held = await overlay?.evaluate(`!!document.activeElement?.closest('.browser-find')`);
            // The overlay wears the page's rules as written, so the count is in the face of the field beside it.
            await overlay?.evaluate(`(() => {
                const input = document.querySelector('.browser-find input');
                input.value = 'e';
                input.dispatchEvent(new Event('input'));
            })()`);
            const faces = await until(
                () =>
                    overlay?.evaluate(`(() => {
                        const count = document.querySelector('.deckit-find-count');
                        const face = (element) => { const { fontFamily, fontSize } = getComputedStyle(element); return fontFamily + ' ' + fontSize; };
                        return count.textContent && { count: face(count), field: face(document.querySelector('.browser-find input')) };
                    })()`),
                3000
            );
            check('the find count is in the face of its field', faces?.count === faces?.field, JSON.stringify(faces));
            const tabId = Number(await browser?.evaluate(shownPage));
            const selected = () => webPage(tabId).evaluate('String(getSelection())');
            const found = await until(async () => !!(await selected()), 3000);
            await overlay?.key('Escape', 'Escape', 0);
            const gone = await until(async () => !(await overlaid()), 3000);
            const letGo = await until(async () => (await selected()) === '', 3000);
            check(
                'closing the find bar lets go of the match it selected',
                found && letGo,
                JSON.stringify({ found, letGo })
            );
            const back = await until(() => responderIs(tabId), 2000);
            const responders = (await laidPages()).flatMap(({ id, url, name, responder, hidden }) =>
                responder || id === tabId ? [{ id, url: url.slice(0, 40), name, responder, hidden }] : []
            );
            check(
                'closing the find bar takes its overlay off and gives the page the keyboard',
                gone && back,
                JSON.stringify({ gone, back, tabId, responders })
            );
            // Shown again once its exit played out, it is drawn whole, as the first time.
            await browser?.key('f', 'KeyF', META, 70);
            const opacity = () =>
                overlay?.evaluate(`(() => {
                    const found = document.querySelector('.browser-find');
                    return found ? getComputedStyle(found).opacity : '';
                })()`);
            const whole = await until(async () => (await opacity()) === '1', 3000);
            check('the find bar shown again is drawn whole', whole, await opacity());
            await overlay?.key('Escape', 'Escape', 0);
            await until(async () => !(await overlaid()), 3000);
        }
        // Where the front tab's element is on the desktop, its window's content's origin and its place in it; and the
        // web pages laid there.
        const tabLaidOut = async () => {
            const origin = await browserFrame();
            const element = await browser?.evaluate(`(() => {
                const shown = [...document.querySelectorAll('[data-web-page]')].find((element) => element.style.visibility === 'visible');
                const { x, y, width, height } = shown.getBoundingClientRect();
                return { x, y, width, height };
            })()`);
            const at = element && origin && { ...element, x: origin.x + element.x, y: origin.y + element.y };
            const views = ((await desktopLaid())?.pages || []).filter(
                ({ url }) => !url.startsWith('deckit://') && url !== 'about:blank'
            );
            return { at, views };
        };
        const tabLaid = await until(async () => {
            const { at, views } = await tabLaidOut();
            return (views || []).some(({ rect }) => near(rect, at));
        }, 3000);
        check(
            "a tab's page is laid in the Browser's window, where its element is",
            tabLaid,
            JSON.stringify(await tabLaidOut())
        );
        // A menu over the Browser is in its overlay, over the web page, which stays shown under it as it is.
        const browserOverlay = await overlayOf(browserPage);
        await browser?.evaluate(`(() => {
            const row = document.querySelector('.browser-row-label');
            const { x, y } = row.getBoundingClientRect();
            row.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: x + 4, clientY: y + 4 }));
        })()`);
        const menuShown = await until(
            () => browserOverlay?.evaluate(`!!document.querySelector('.deckit-menu[data-state="open"]')`),
            3000
        );
        const overPage = await stackNow();
        const underMenu = await tabLaidOut();
        check(
            "a menu over a web page is in the mod's overlay, and the web page stays shown under it",
            menuShown &&
                overPage.at(-1)?.name === 'deckit-overlay' &&
                overPage.at(-1).opener.startsWith('deckit://browser.mod') &&
                (underMenu.views || []).some(({ rect }) => near(rect, underMenu.at)),
            JSON.stringify({ menuShown, top: overPage.at(-1), views: underMenu.views })
        );
        // What is presented lies on a backdrop the overlay takes every press over the page by, and has the focus there.
        const presentedOver = async () => {
            const laid = (await laidNow()).flatMap(({ stages }) => stages.flatMap(({ pages: each }) => each));
            const over = laid.find(({ name, input }) => name === 'deckit-overlay' && input?.length);
            return {
                covers: !!over?.input.some(({ x, y, width, height }) =>
                    near({ x, y, width, height }, { x: 0, y: 0, width: over.rect.width, height: over.rect.height })
                ),
                focused: await browserOverlay?.evaluate(`!!document.activeElement?.closest('.deckit-menu')`),
            };
        };
        let presented = null;
        await until(async () => {
            presented = await presentedOver();
            return presented.covers && presented.focused;
        }, 3000);
        check(
            'a menu lies on a backdrop that takes every press over the page, and holds the focus in the overlay',
            presented.covers && presented.focused,
            JSON.stringify(presented)
        );
        await browserOverlay?.key('Escape', 'Escape', 0, 27);
        await until(async () => !(await browserOverlay?.evaluate('document.body.childElementCount')), 2000);
        // What a tab downloaded is listed from the toolbar's button, which shows once there is any.
        await browser?.evaluate(`(() => {
            const button = document.querySelector('.browser-downloads-button');
            if (!button.hidden) button.click();
        })()`);
        const listedDownloads = await until(
            () =>
                browserOverlay?.evaluate(
                    `[...document.querySelectorAll('.browser-download')].map((row) => row.dataset.state + ' ' + row.querySelector('.browser-download-name').textContent).join()`
                ),
            3000
        );
        check(
            'the Browser lists what its tabs downloaded',
            listedDownloads === 'failed gone.csv,finished opened.csv,finished report.csv',
            listedDownloads
        );
        await browserOverlay?.key('Escape', 'Escape', 0, 27);
        await until(async () => !(await browserOverlay?.evaluate('document.body.childElementCount')), 2000);
        await show(onScreen);
        const ran = await editorPage.evaluate(`new Promise((resolve) => {
            const image = document.createElement('img');
            image.setAttribute('onerror', 'window.ranInPage = true');
            image.src = 'deckit://editor.mod/missing';
            document.body.appendChild(image);
            setTimeout(() => {
                image.remove();
                resolve(!!window.ranInPage);
            }, 1500);
        })`);
        check("nothing runs in a view's page world", ran === false, ran);
        const notices = await editorPage.evaluate(`Notification.requestPermission()`);
        check("a mod's page gets no web permission", notices === 'denied', notices);
        await editorPage.evaluate(`location.href = 'deckit://finder.mod/'`);
        await sleep(1500);
        const stayed = (await targets()).filter((target) => target.url.startsWith('deckit://finder.mod')).length;
        check("a mod's view cannot move to another mod's origin", stayed === 1, stayed + ' finder pages');
        // On the native host the chord is the local seat's keys and the Switcher's rows are read as a seat reads them.
        await show('editor');
        if (host === 'swift') await desktopKey(' ', 'Space', ALT);
        else await editor.key(' ', 'Space', ALT, 32);
        const again = host === 'swift' ? null : await overlayOf(await page('deckit://switcher.mod'));
        const switcherText = async () =>
            host === 'swift'
                ? ((await local.switcherRead())?.rows.map(({ name }) => name).join('\n') ?? '')
                : (await again?.evaluate('document.body.innerText')) || '';
        // A seat reads only the rows laid in the list: the row is found as a person finds it, by its name.
        if (host === 'swift' && (await until(local.switcherRead, 3000))) await local.typed('open folder');
        const listed = await until(async () => /Open Folder/.test(await switcherText()), 5000);
        check('a refused navigation leaves the page its keys', listed, '');
        if (host === 'swift') await local.switcherAway();
        else await again?.key('Escape', 'Escape', 0, 27);
        // A stage shown with no page shown on it draws nothing and still takes the window's clicks: the switcher's
        // window goes with it.
        const stagesNow = async () =>
            (await laidNow()).flatMap(({ stages }) =>
                stages.map(({ shown, pages: laid }) => ({ shown, pages: laid.map(({ url, opener }) => opener || url) }))
            );
        const shows = (stage, url) => stage.pages.some((shown) => shown.startsWith(url));
        const putAway = await until(async () => {
            const stages = await stagesNow();
            return stages.length && !stages.some((stage) => shows(stage, 'deckit://switcher.mod')) && stages;
        }, 3000);
        check(
            'the switcher put away leaves no window of its own, and no stage over a window',
            putAway && !putAway.some(({ shown, pages }) => shown && !pages.length),
            JSON.stringify(putAway || (await stagesNow()))
        );
        await show('editor');
        // The cursor's line in the editor that has the page's keyboard. The app under test is never the active one, so
        // no page has the system's focus and CodeMirror never marks itself focused.
        const activeLine = `document.activeElement?.closest('.cm-editor')?.querySelector('.cm-activeLine')?.textContent`;
        await until(async () => (await editor.evaluate(activeLine)) === 'line 1', 4000);
        await editor.key('l', 'KeyL', META, 76);
        // A quick pick is a layer, drawn in the page's overlay, which has the keys while it is open.
        const editorOverlay = await overlayOf(editorPage);
        const lineField = await until(() =>
            editorOverlay?.evaluate(`!!document.querySelector('.deckit-quick-pick-field')`)
        );
        check('Go to Line opens as a panel', lineField, '');
        await editorOverlay?.type('12');
        await sleep(200);
        await editorOverlay?.shot('go-to-line');
        await editorOverlay?.key('Enter', 'Enter', 0, 13);
        await until(async () => (await editor.evaluate(activeLine)) === 'line 12', 2000);
        check(
            'Go to Line moves the cursor',
            (await editor.evaluate(activeLine)) === 'line 12',
            await editor.evaluate(activeLine)
        );
        await editor.key('p', 'KeyP', META, 80);
        await until(() => editorOverlay?.evaluate(`!!document.querySelector('.deckit-quick-pick-field')`));
        await editorOverlay?.type('target');
        const names = `[...document.querySelectorAll('.editor-quick-open-name')].map((name) => name.textContent).join()`;
        const found = await until(
            async () => /quick-open-target\.js/.test((await editorOverlay?.evaluate(names)) || ''),
            4000
        );
        await editorOverlay?.shot('open-quickly');
        check(
            'Open Quickly finds a file by part of its name',
            found,
            await editorOverlay?.evaluate(`document.querySelector('.deckit-quick-pick-message')?.textContent`)
        );
        await editorOverlay?.key('Escape', 'Escape', 0, 27);
        // Every mod's screen, drawn: what the test does not drive is still seen.
        for (const id of ['editor', 'finder', 'browser', 'note', 'bot']) {
            await show(id);
            await sleep(800);
            await (await windowOf(id))?.shot('screen-' + id);
            await desktopShot('desktop-' + id);
        }
        // Bot draws its instances from forge/instances, which Forge provides.
        check('Bot shows, using the interface Forge provides', (await keyMod()) === 'bot', `${await keyMod()} key`);

        // What mods give each other over a connection, judged by the core: the exports a mod opened in start for an
        // interface, in its user's start; functions handed either way, each called on the page that handed it; the
        // exports a mod opened in attach, in its user's attach as they connect; and a signal its owner sends of it.
        const provider = await page('deckit://broker-provider.mod');
        const user = await page('deckit://broker-user.mod');
        // The screen is launched for the connection the user listens for as its attach runs.
        const screen = await until(() => page('deckit://broker-screen.mod'), 4000);
        const mark = (session, name) => session?.evaluate(`document.documentElement.dataset.${name}`);
        const asked = await until(async () => (await mark(user, 'asked')) === '42 broker-user', 4000);
        check(
            'a call reaches the exports a mod opened in start for an interface, made for the mod that connected',
            asked,
            await mark(user, 'asked')
        );
        const calledBack = await until(async () => (await mark(user, 'counted')) === '1,2,3', 4000);
        check(
            'a function handed over is called back on the page that handed it',
            calledBack,
            await mark(user, 'counted')
        );
        const thing = await until(async () => (await mark(user, 'thing')) === '7: 7 hello provider', 4000);
        check(
            "an object handed over crosses with its data, and its class's methods are called on it",
            thing,
            await mark(user, 'thing')
        );
        const same = await until(async () => (await mark(user, 'same')) === 'false true', 4000);
        check(
            'a function handed twice on one connection is the same function on the other end',
            same,
            await mark(user, 'same')
        );
        const rejected = await until(async () => (await mark(user, 'refused')) === 'call LATER not now', 4000);
        check(
            'what a function handed over throws reaches its caller as a refusal at call, with its kind and message',
            rejected,
            await mark(user, 'refused')
        );
        check(
            'a mod runs while no mod provides an interface it uses, connected to the one provided alone',
            asked && (await mark(user, 'lasting')) === 'broker-provider/broker',
            await mark(user, 'lasting')
        );
        const pinged = await until(async () => (await mark(user, 'pinged')) === '7', 4000);
        check('a signal of an interface reaches the mod that uses it and listens', pinged, await mark(user, 'pinged'));
        const screened = await until(
            async () =>
                (await mark(screen, 'connected')) === 'broker-user' &&
                (await mark(user, 'wrapped')) === '2 broker-user',
            4000
        );
        check(
            "the exports a mod opened in attach reach its user's attach as they connect, made for the mod that connected",
            screened,
            `${await mark(screen, 'connected')} ${await mark(user, 'wrapped')}`
        );
        const handedOn = await mark(user, 'handedOn');
        check(
            'a function another mod handed over is not handed on to a third',
            /is not handed on/.test(handedOn || ''),
            handedOn
        );
        // On the native host a mod's row in the Mods section is read by a seat: its lines, up to the next row's. The
        // settings reader sits again for these reads, with Settings brought front, and leaves once they are done.
        if (!settings) {
            settingsSeat = await sitting(home, 'settings-reader', 'Settings Reader');
            await show('settings');
            await settingsSection('Mods');
        }
        const modRowText = async (name) => {
            const cards = await settingsCards('Mods', 'Activity', (read) => {
                const names = Object.keys(read);
                return names.includes(name) && names.indexOf(name) < names.length - 1;
            });
            return (cards[name] ?? []).map(({ name: lineName }) => lineName).join('\n');
        };
        const refusedFailure = `${rowOf('Broker Refused')}?.querySelector('.settings-mod-failure')?.textContent || ''`;
        const refusedText = async () =>
            settings ? await settings.evaluate(refusedFailure) : await modRowText('Broker Refused');
        const refusedRow = await until(
            async () => /broker-refuser\/refusals did not connect: .*no connections here/.test(await refusedText()),
            4000
        );
        // Using an interface is never required: the user starts without the connection refused, and hears the refusal.
        const refusedPage = await page('deckit://broker-refused.mod');
        check(
            'a connection the owner of an interface refuses is heard by its user, which starts without it',
            refusedRow &&
                (await mark(refusedPage, 'started')) === '1' &&
                (await mark(refusedPage, 'refused')) === 'call REFUSED',
            `${await refusedText()} started: ${await mark(refusedPage, 'started')} ` +
                `refused: ${await mark(refusedPage, 'refused')}`
        );
        const failureBoxes = `(() => {
            const row = ${rowOf('Broker Refused')};
            const box = (selector) => row?.querySelector(selector)?.getBoundingClientRect().toJSON();
            return { failure: box('.settings-mod-failure'), row: box('.settings-mod-row') };
        })()`;
        const { failure, row } = (await settings?.evaluate(failureBoxes)) ?? {};
        // A seat reads a row's lines up to the next row's: the failure read among them is inside the row.
        const refusedLines = settings ? '' : await refusedText();
        check(
            'what is wrong with a mod is said inside its row, which the pointer washes and a press opens',
            settings
                ? failure?.height > 0 && failure.top >= row.top && failure.bottom <= row.bottom
                : /did not connect/.test(refusedLines),
            settings ? JSON.stringify({ failure, row }) : refusedLines.slice(0, 300)
        );

        const screenNoteOf = `${rowOf('Broker Screen')}?.querySelector('.settings-mod-note')?.textContent || ''`;
        const screenNote = async () =>
            settings ? await settings.evaluate(screenNoteOf) : await modRowText('Broker Screen');
        const mismatched = await until(
            async () =>
                ((await screenNote()) ?? '').includes(
                    'uses broker-provider/broker 2, and its owner broker-provider provides it at 1, so it reaches no one'
                ),
            4000
        );
        check(
            'an interface used at a major its owner does not provide reaches no one, and the row says why, quietly',
            mismatched,
            await screenNote()
        );
        if (!settings) await settingsSeat.leaves();

        // Keys, as Keymap runs them: a mod's key that works anywhere in the app, declared to run its command,
        // launching its mod as it is pressed, and bound again by the window probe, a system mod, through deckit/keys.
        await show('editor');
        check(
            'a mod with a declared key does not run before the key is pressed',
            !(await page('deckit://keys-user.mod')),
            ''
        );
        await editor.key('9', 'Digit9', META | SHIFT, 57);
        const keys = await until(() => page('deckit://keys-user.mod'), 4000);
        const pressed = await until(async () => (await mark(keys, 'pressed')) === '1', 3000);
        check(
            "a mod's declared key that reaches the app launches its mod and runs from another mod's page",
            pressed,
            await mark(keys, 'pressed')
        );
        const services = await page(`deckit://${PROBE}.mod`);
        const keystroke = { code: 'Digit8', meta: true, control: false, alt: false, shift: true };
        const binding = { mod: 'keys-user', command: 'mark', keystroke };
        await services?.evaluate(
            `document.dispatchEvent(new CustomEvent('test-bind', { detail: ${JSON.stringify(binding)} }))`
        );
        const bound = await until(async () => (await mark(services, 'bound')) === '⇧⌘8', 3000);
        await keys?.evaluate(`document.dispatchEvent(new CustomEvent('test-chord'))`);
        const chordRead = await until(async () => (await mark(keys, 'chord')) === '⇧⌘8', 3000);
        await editor.key('8', 'Digit8', META | SHIFT, 56);
        const moved = await until(async () => (await mark(keys, 'pressed')) === '2', 3000);
        check(
            'a key bound again runs on its new chord, which its mod reads',
            bound && chordRead && moved,
            `${await mark(services, 'bound')} ${await mark(keys, 'chord')} ${await mark(keys, 'pressed')}`
        );

        // Addresses and queries, as URLs routes them: an address of a scheme a mod declares reaches it, one under a
        // path another mod declares reaches that one first, and what a mod resolves is in the switcher and runs.
        const opener = await page('deckit://open-user.mod');
        const openFrom = (url) =>
            opener?.evaluate(
                `delete document.documentElement.dataset.answered; document.dispatchEvent(new CustomEvent('test-open', { detail: ${JSON.stringify(url)} }))`
            );
        await openFrom(' TEST-OPEN:hello ');
        const reached = await until(
            async () =>
                (await mark(opener, 'opened')) === 'TEST-OPEN:hello' && (await mark(opener, 'answered')) === 'true',
            3000
        );
        check('an address of a scheme a mod asks for reaches it', reached, await mark(opener, 'opened'));
        const deep = 'test-open://probe/deep/1';
        await openFrom(deep);
        // The mod that asks for the path is launched as its turn for the address comes.
        const pathOpener = await until(() => page('deckit://open-user-path.mod'), 4000);
        const narrower = await until(
            async () => (await mark(pathOpener, 'opened')) === deep && (await mark(opener, 'answered')) === 'true',
            3000
        );
        check(
            'an address under a path a mod asks for is offered to it before the mod that asks for its whole scheme',
            narrower && (await mark(opener, 'opened')) === 'TEST-OPEN:hello',
            `${await mark(pathOpener, 'opened')} ${await mark(opener, 'opened')}`
        );
        const elsewhere = 'test-open://probe/elsewhere';
        await openFrom(elsewhere);
        const wider = await until(async () => (await mark(opener, 'opened')) === elsewhere, 3000);
        check(
            'an address outside the path a mod asks for goes to the mod that asks for its scheme',
            wider && (await mark(pathOpener, 'opened')) === deep,
            `${await mark(pathOpener, 'opened')} ${await mark(opener, 'opened')}`
        );
        // On the native host the chord, what is typed and the keys are the local seat's, and the list is read as a
        // seat reads it.
        let query = null;
        let resolved = false;
        let picked = false;
        let ranMark = false;
        if (host === 'swift') {
            await desktopKey(' ', 'Space', ALT);
            // Keys go on only to the list open, or they reach the app that has the keyboard.
            const opened = await until(async () =>
                (await local.switcherRead())?.rows.some(({ name }) => name === 'More')
            );
            if (opened) await local.typed('probe open user');
            const named = async () =>
                (await local.switcherRead())?.rows.some(({ name }) => /Open User Probe/.test(name));
            resolved = !!opened && !!(await until(named, 4000));
            // An app whose name matches what is typed holds the pick, under the answers: the keys go up or down to
            // what the mod resolved.
            for (let step = 0; resolved && step < 9; step++) {
                const rows = (await local.switcherRead())?.rows ?? [];
                const at = rows.findIndex(({ selected }) => selected);
                const aim = rows.findIndex(({ name }) => /Open User Probe/.test(name));
                if (at === aim) break;
                const key = aim < at ? 'ArrowUp' : 'ArrowDown';
                await desktopKey(key, key);
            }
            if (resolved) await desktopKey('Enter', 'Enter');
            picked = resolved && !!(await until(async () => (await mark(opener, 'ran')) === '1', 3000));
            const tree = async () => (await seated()).as('read', 'window', (await local.switcherRead())?.id);
            ranMark = picked && !!(await until(async () => /^\s*img "Done"/m.test(await tree()), 3000));
            await local.switcherAway();
        } else {
            await editor.key(' ', 'Space', ALT, 32);
            query = await until(async () => overlayOf(await page('deckit://switcher.mod')));
            await until(async () => /Notes/.test((await query?.evaluate('document.body.innerText')) || ''));
            await query?.type('probe open user');
            resolved = await until(
                async () => /Open User Probe/.test((await query?.evaluate('document.body.innerText')) || ''),
                4000
            );
            // An app whose name matches what is typed holds the pick in the row over the list: Down goes to the
            // list's first row, what the mod resolved.
            if (await query?.evaluate(`!!document.querySelector('.switcher-cell[data-active]')`))
                await query.key('ArrowDown', 'ArrowDown', 0, 40);
            await query?.key('Enter', 'Enter', 0, 13);
            picked = await until(async () => (await mark(opener, 'ran')) === '1', 3000);
            const status = `document.querySelector('.switcher-status')?.dataset.status`;
            ranMark = !!picked && !!(await until(async () => (await query?.evaluate(status)) === 'done', 3000));
        }
        check('what a mod resolves is in the switcher and runs', resolved && picked, `${resolved} ${picked}`);
        // The list stays open as the action runs, and its row ends with its run's mark, done.
        check("a picked action's row in the switcher, still open, marks its run done", ranMark, String(ranMark));

        // The switcher opens by its command too, run by the window probe, a system mod, through deckit/commands, and a
        // mod's own window holds its page at the size the mod gives.
        const rowsOf = async () =>
            host === 'swift'
                ? ((await local.switcherRead())?.rows.length ?? 0)
                : query?.evaluate(`document.querySelectorAll('.switcher-row, .switcher-cell').length`);
        const escaped = async () => (host === 'swift' ? local.switcherAway() : query?.key('Escape', 'Escape', 0, 27));
        await escaped();
        await until(async () => (await rowsOf()) === 0, 3000);
        const windowed = await page('deckit://window-user.mod');
        await services?.evaluate(`document.dispatchEvent(new CustomEvent('test-switcher'))`);
        const asAsked = await keyboardNow(query);
        const byCommand = await until(async () => (await rowsOf()) > 0, 3000);
        check(
            'the switcher opens by its command',
            byCommand,
            JSON.stringify(byCommand ? {} : { asAsked, after: await keyboardNow(query) })
        );
        await escaped();
        await until(async () => (await rowsOf()) === 0, 3000);
        // A mod's windows on the desktop, as the window user opens them by name: the first, opened on its own while
        // another mod's window is key, right behind the key window, not key, its app asking for attention until the
        // app opened as the person opens it brings the window front as the key window; the next, opened as the active
        // mod, in front as the key window, cascaded from it; each at the size it gives, told as it appears and becomes
        // key. ⌘` brings the other in front, ⌘M takes the key window off the desktop and the app opened brings it back,
        // zoom fills the tile area and the page sees its content resized, ⌘W closes the key window, and the mod runs on
        // with none until the app opened calls its open(), which finds the window where it was left.
        {
            // A part of a window's title bar, `w<id>.<part>`, as the seat reads it: `{ line, rect }`, its line in the
            // window's reading and its place on the desktop, or null.
            const partOf = (id, part) => {
                const ref = `w${id}.${part}`;
                const line = reader
                    .as('read', 'window', `w${id}`)
                    .split('\n')
                    .find((each) => each.endsWith(` ${ref}`));
                try {
                    return line
                        ? { line: line.trim(), rect: JSON.parse(reader.as('read', 'node', ref, '--json')).rect }
                        : null;
                } catch {
                    return null;
                }
            };
            const send = (type, detail) =>
                windowed?.evaluate(
                    `document.dispatchEvent(new CustomEvent('${type}', { detail: ${JSON.stringify(detail)} }))`
                );
            const userWindows = async () => (await windowsNow()).filter(({ mod }) => mod === 'window-user');
            // A window of window-user's is titled where the test gives no style: its content lies under the bar.
            const BAR = 48;
            const underBar = (frame) => ({ ...frame, y: frame.y + BAR, height: frame.height - BAR });
            const toldNow = async () => (await mark(windowed, 'told')) || '';
            const keyContent = async () => pageById((await windowsNow()).find(({ key }) => key)?.content);
            // The pages of a window on the desktop, its content's, and those a press reaches at the middle and the
            // corners of `rect`, 6 in.
            const pagesOfWindow = async (id) =>
                (await windowsNow())
                    .filter((window) => window.id === id && window.content)
                    .map(({ content }) => content);
            const reachedIn = async ({ x, y, width, height }) => {
                const reached = [];
                for (const [across, down] of [
                    [0.5, 0.5],
                    [0, 0],
                    [1, 0],
                    [0, 1],
                    [1, 1],
                ]) {
                    const at = {
                        x: Math.round(x + 6 + across * (width - 12)),
                        y: Math.round(y + 6 + down * (height - 12)),
                    };
                    reached.push(await pageAt(at));
                }
                return reached;
            };
            const listedWindows = async () => {
                await windowed?.evaluate(`delete document.documentElement.dataset.windows`);
                await send('test-windows', null);
                return mark(windowed, 'windows');
            };
            const keyBefore = await keyMod();
            await send('test-window-open', { name: 'one', width: 420, height: 300 });
            const opened = await until(async () => (await userWindows())[0], 4000);
            await sleep(300);
            const held = await windowsNow();
            const keyAt = held.findIndex(({ key }) => key);
            check(
                "a window a mod opens on its own while another mod's window is key opens right behind the key window, " +
                    'not key, its app asking for attention',
                !!keyBefore &&
                    keyBefore !== 'window-user' &&
                    held[keyAt]?.mod === keyBefore &&
                    held[keyAt - 1]?.id === opened?.id &&
                    !held[keyAt - 1].key &&
                    (await asksAttention('window-user')),
                JSON.stringify({
                    windows: held.map(({ mod, key }) => mod + (key ? ' key' : '')),
                    app: (await appsNow()).find(({ id }) => id === 'window-user'),
                })
            );
            await show('window-user');
            const one = await atRest(async () => {
                const [first] = await userWindows();
                return first?.key ? first : null;
            }, 4000);
            check(
                'an app opened as the person opens it brings its window front as the key window and puts its mark ' +
                    'for attention away',
                one?.id === opened?.id &&
                    (await windowsNow()).at(-1)?.mod === 'window-user' &&
                    (await keyMod()) === 'window-user' &&
                    !(await asksAttention('window-user')),
                JSON.stringify({ one, app: (await appsNow()).find(({ id }) => id === 'window-user') })
            );
            check(
                "a mod's window opens at the size it gives",
                one?.rect.width === 420 && one.rect.height === 300 - BAR,
                JSON.stringify(one?.rect)
            );
            check(
                'a window is told it appeared, then that it became key',
                await until(async () => (await toldNow()) === 'one didAppear,one didBecomeKey,', 2000),
                await toldNow()
            );
            await send('test-window-open', { name: 'two', width: 420, height: 300 });
            const two = await atRest(async () => {
                const found = (await userWindows()).find(({ id }) => id !== one?.id);
                return found?.key ? found : null;
            }, 4000);
            await sleep(300);
            const toldTwo = await toldNow();
            check(
                'a new window cascades from the key window, which resigns key as the new one becomes key',
                two?.rect.x === one?.rect.x + 24 &&
                    two.rect.y === one.rect.y + 24 &&
                    toldTwo.includes('one didResignKey,') &&
                    toldTwo.indexOf('two didAppear,') < toldTwo.indexOf('two didBecomeKey,'),
                JSON.stringify({ one: one?.rect, two: two?.rect, told: toldTwo })
            );
            check(
                "a mod's windows are listed by name, the key one said so",
                (await listedWindows()) === 'one,two key',
                await listedWindows()
            );
            await send('test-window-open', { name: 'one' });
            const frontedOne = await until(
                async () => (await userWindows()).at(-1)?.id === one?.id && (await keyMod()) === 'window-user',
                3000
            );
            check(
                'opening a window by the name of one open brings that one front as the key window',
                frontedOne && (await userWindows()).length === 2,
                JSON.stringify(await userWindows())
            );
            await (await keyContent())?.key('`', 'Backquote', META, 192);
            const cycled = await until(async () => {
                const front = (await windowsNow()).at(-1);
                return front?.id === two?.id && front.key;
            }, 3000);
            check(
                "⌘` brings the active mod's next window front as the key window",
                cycled,
                JSON.stringify(await userWindows())
            );
            const goingIn = (await userWindows()).find(({ id }) => id === two?.id);
            const goingPages = await pagesOfWindow(two?.id);
            // A window is shown while a seat in its space has not minimized it: the bar's reader leaves first, so the
            // window minimized is off every screen.
            await leaves();
            await (await keyContent())?.key('m', 'KeyM', META, 77);
            const minimized = await until(async () => {
                const left = await userWindows();
                return left.length === 1 && left[0].id === one?.id && left[0].key;
            }, 3000);
            const afterIn = goingIn ? await reachedIn(goingIn.rect) : [];
            check(
                'a window minimized takes no press where it stood',
                minimized && goingPages.length > 0 && afterIn.length && !afterIn.some((id) => goingPages.includes(id)),
                JSON.stringify({ goingPages, afterIn })
            );
            check(
                "⌘M takes the key window off the desktop, and the mod's next window becomes key",
                minimized && (await toldNow()).includes('two didDisappear,'),
                JSON.stringify({ windows: await userWindows(), told: await toldNow() })
            );
            await show('window-user');
            const restored = await until(async () => {
                const back = await userWindows();
                return back.length === 2 && back.at(-1).key && back;
            }, 3000);
            check(
                'a running app opened brings its windows front, the minimized one too, the front one key',
                !!restored,
                JSON.stringify(await userWindows())
            );
            // A seat sits once every window of the mod is back, so the ones minimized above were minimized for all.
            const reader = await sitting(home, 'window-reader', 'Window Reader');
            // The zoom button fills the tile area, the desktop but 8 along each side, and the page's ResizeObserver
            // sees the content so; pressed again it gives the window its frame back.
            const front = await atRest(async () => (await userWindows()).at(-1));
            const area = await desktopLaid();
            const stripHeight = (await strip())?.height;
            const sizeName = 'size' + (front?.id === one?.id ? 'one' : 'two');
            const framesBefore = Number(await mark(windowed, 'frames'));
            reader.as('press', `w${front?.id}.zoom`);
            const zoomedIn = underBar({
                x: 8,
                y: stripHeight + 8,
                width: area?.rect.width - 16,
                height: area?.rect.height - stripHeight - 16,
            });
            const zoomed = await until(async () => near((await userWindows()).at(-1)?.rect, zoomedIn), 3000);
            const seen = await until(
                async () => (await mark(windowed, sizeName)) === `${zoomedIn.width}x${zoomedIn.height}`,
                2000
            );
            check(
                'the zoom button fills the tile area',
                zoomed,
                JSON.stringify({ now: (await userWindows()).at(-1)?.rect, zoomedIn })
            );
            check(
                "a mod's window observes its content resize, and draws frames while it is open",
                seen && Number(await mark(windowed, 'frames')) > framesBefore + 5,
                `${await mark(windowed, sizeName)} ${framesBefore} -> ${await mark(windowed, 'frames')}`
            );
            reader.as('press', `w${front?.id}.zoom`);
            const unzoomed = await until(async () => near((await userWindows()).at(-1)?.rect, front?.rect), 3000);
            check(
                'zoomed again, a window has its frame back',
                unzoomed,
                JSON.stringify((await userWindows()).at(-1)?.rect)
            );
            // A shell key tiles the key window into the left half of the tile area; the one that
            // restores puts it back at its frame.
            const leftHalf = { ...zoomedIn, width: Math.round((zoomedIn.width - 8) / 2) };
            await (await keyContent())?.key('ArrowLeft', 'ArrowLeft', CTRL | ALT, 37);
            const tiled = await until(async () => near((await userWindows()).at(-1)?.rect, leftHalf), 3000);
            await (await keyContent())?.key('ArrowDown', 'ArrowDown', CTRL | ALT, 40);
            const untiled = await until(async () => near((await userWindows()).at(-1)?.rect, front?.rect), 3000);
            check(
                'a shell key tiles the key window into the left half of the tile area, and the one that restores puts ' +
                    'it back at its frame',
                tiled && untiled,
                JSON.stringify({ tiled, leftHalf, now: (await userWindows()).at(-1)?.rect, frame: front?.rect })
            );
            // The frame a mod's page resizes its window to is where the window of that name opens next.
            await send('test-window-resize', { name: 'one', width: 500, height: 320 });
            const resized = await until(async () => {
                const found = (await userWindows()).find(({ id }) => id === one?.id);
                return found?.rect.width === 500 && found.rect.height === 320 - BAR && found;
            }, 3000);
            check("a mod's page resizes its window", !!resized, JSON.stringify(await userWindows()));
            const shut = await userWindows();
            const shutPages = (await Promise.all(shut.map(({ id }) => pagesOfWindow(id)))).flat();
            await (await keyContent())?.key('w', 'KeyW', META, 87);
            await until(async () => (await userWindows()).length === 1, 3000);
            await (await keyContent())?.key('w', 'KeyW', META, 87);
            const allClosed = await until(async () => !(await userWindows()).length, 3000);
            const afterClose = [];
            for (const { rect } of shut) afterClose.push(...(await reachedIn(rect)));
            check(
                'a window closed takes no press where it stood, nor does any page of it',
                allClosed && shut.length === 2 && !afterClose.some((id) => shutPages.includes(id)),
                JSON.stringify({ shutPages, afterClose })
            );
            check(
                '⌘W closes the key window, and the mod runs on with none, its app marked not open',
                allClosed &&
                    (await toldNow()).includes('one didClose,') &&
                    (await toldNow()).includes('two didClose,') &&
                    (await targets()).some(({ url }) => url.startsWith('deckit://window-user.mod')) &&
                    (await appsNow()).find(({ id }) => id === 'window-user')?.open === false,
                JSON.stringify({ windows: await userWindows(), told: await toldNow() })
            );
            await local.pick('window-user');
            // Opening, drawn scaled up from a little smaller, the window takes no press, even at its middle, until it
            // rests: read scaled before and after the press is asked of the host, so it was all along.
            const opening = [];
            for (const end = Date.now() + 2000; Date.now() < end;) {
                const [found] = await userWindows();
                if (!found) continue;
                const middle = {
                    x: Math.round(found.rect.x + found.rect.width / 2),
                    y: Math.round(found.rect.y + found.rect.height / 2),
                };
                const reached = await pageAt(middle);
                const [after] = await userWindows();
                opening.push({ scaled: !!(found.scaled && after?.scaled), taken: reached === found.content });
                if (!found.scaled && !after?.scaled) break;
            }
            check(
                'a window opening takes no press until it rests, then takes one at its middle',
                opening.filter(({ scaled }) => scaled).every(({ taken }) => !taken) && opening.at(-1)?.taken,
                JSON.stringify(opening)
            );
            const windowOpened = await until(async () => {
                const [found] = await userWindows();
                return found?.key && found;
            }, 3000);
            await local.switcherAway();
            check(
                'a running app opened with no window open calls its open()',
                windowOpened && (await mark(windowed, 'openCalls')) === '1',
                `${await mark(windowed, 'openCalls')} ${JSON.stringify(windowOpened)}`
            );
            check(
                'a window opens where its mod left the window of its name',
                near(windowOpened?.rect, resized?.rect),
                JSON.stringify({ left: resized?.rect, opened: windowOpened?.rect })
            );
            reader.as('press', `w${windowOpened?.id}.close`);
            check(
                'the close button closes its window',
                await until(async () => !(await userWindows()).length, 3000),
                JSON.stringify(await userWindows())
            );
            // The title bar's options, as windows.open takes them: a titled window has the shell draw its bar with its
            // title, the content below it and told no bar; a taller bar with its buttons moved and two of them off
            // tells its content the bar's height, the area past the buttons and the safe area's top, draws the buttons
            // where they stand, the ones off disabled, and takes no zoom.
            const guideOf = (window) =>
                pageById(window?.content).then((content) =>
                    content?.evaluate(`(() => {
                        const style = document.documentElement.style;
                        const read = (name) => style.getPropertyValue('--deckit-' + name);
                        const insets = ['top', 'right', 'bottom', 'left'].map((side) => read('safe-area-inset-' + side));
                        return [document.documentElement.hasAttribute('data-deckit-title-bar'), read('title-bar-area-height'), read('title-bar-area-x'), ...insets].join(' ');
                    })()`)
                );
            await send('test-window-open', { name: 'titled', titleBar: 'titled', title: 'Titled' });
            const titled = await atRest(async () => (await userWindows()).at(-1), 3000);
            await send('test-window-title', { name: 'titled', title: 'Retitled' });
            const barText = async () => /^titlebar "(.*)" w\d+\.bar$/.exec(partOf(titled?.id, 'bar')?.line ?? '')?.[1];
            const retitled = await until(async () => (await barText()) === 'Retitled', 3000);
            const titledBar = partOf(titled?.id, 'bar')?.rect;
            check(
                'a titled window draws its bar with the title it is set, its content below it told no bar',
                retitled &&
                    titledBar?.height === 48 &&
                    titled.rect.y === titledBar.y + titledBar.height &&
                    (await guideOf(titled)) === 'false 0px 0px 0px 0px 0px 0px',
                JSON.stringify({
                    title: await barText(),
                    content: titled?.rect,
                    bar: titledBar,
                    guide: await guideOf(titled),
                })
            );
            await send('test-window-close', 'titled');
            await until(async () => !(await userWindows()).length, 3000);
            const style = {
                titleBar: 'unified',
                titleBarHeight: 64,
                controlsOrigin: { x: 30 },
                minimizable: false,
                resizable: false,
            };
            await send('test-window-open', { name: 'tall', ...style });
            const tall = await atRest(async () => (await userWindows()).at(-1), 3000);
            // Each button as the seat reads it: its name, its place in the window's frame and whether it is off.
            const tallBar = partOf(tall?.id, 'bar')?.rect;
            const drawn = ['close', 'minimize', 'zoom']
                .map((name) => {
                    const button = partOf(tall?.id, name);
                    const off = /\bdisabled\b/.test(button?.line ?? '');
                    return `${name} ${button?.rect.x - tallBar?.x}px ${button?.rect.y - tallBar?.y}px ${off}`;
                })
                .join(', ');
            reader.as('press', `w${tall?.id}.zoom`);
            await sleep(300);
            check(
                'a taller bar with its buttons moved and two off tells its content its height and area, and takes no zoom',
                (await guideOf(tall)) === 'true 64px 90px 64px 0px 0px 0px' &&
                    drawn === 'close 30px 26px false, minimize 50px 26px true, zoom 70px 26px true' &&
                    near((await userWindows()).at(-1)?.rect, tall?.rect),
                JSON.stringify({
                    guide: await guideOf(tall),
                    drawn,
                    before: tall?.rect,
                    now: (await userWindows()).at(-1)?.rect,
                })
            );
            await send('test-window-close', 'tall');
            await until(async () => !(await userWindows()).length, 3000);
            await reader.leaves();
        }
        // The Browser's window dragged by its toolbar with the pointer to the tile area's left side and let go there
        // takes the left half of it; the shell key that restores gives it back the size it had.
        if (dragFrom) {
            await show('browser');
            const laid = await desktopLaid();
            const top = (await strip())?.height;
            const tileArea = { x: 8, y: top + 8, width: laid?.rect.width - 16, height: laid?.rect.height - top - 16 };
            const leftHalf = { ...tileArea, width: Math.round((tileArea.width - 8) / 2) };
            const before = await atRest(browserFrame);
            const contentId = (await windowsNow()).find(({ mod }) => mod === 'browser')?.content;
            const mouse = (type, { x, y }) => mouseIn(contentId, { type, x, y });
            // The pointer on the desktop, held still as the window moves under it: where it is in the page.
            const pointer = { x: tileArea.x, y: Math.round(tileArea.y + tileArea.height / 2) };
            const inPage = (frame) => ({ x: pointer.x - frame.x, y: pointer.y - frame.y });
            await mouse('down', dragFrom);
            await mouse('dragged', inPage(before));
            await sleep(300);
            await mouse('up', inPage((await browserFrame()) ?? before));
            const dropped = await until(async () => near(await browserFrame(), leftHalf), 3000);
            await (await pageById(contentId))?.key('ArrowDown', 'ArrowDown', CTRL | ALT, 40);
            const back = await until(async () => {
                const now = await browserFrame();
                return now?.width === before?.width && now.height === before.height;
            }, 3000);
            check(
                "a window dragged to the tile area's left side and let go there takes its left half, and the key " +
                    'that restores gives it back its size',
                dropped && back,
                JSON.stringify({ dropped, leftHalf, before, now: await browserFrame() })
            );
        }
        // A file the active mod opens, the window probe through deckit/urls, which hands it to the Editor: the Editor
        // brings its window front as the key window.
        {
            await show(PROBE);
            const url = require('url').pathToFileURL(path.join(files, 'source', 'other.js')).href;
            const probeKey = await keyMod();
            await services?.evaluate(
                `delete document.documentElement.dataset.opened; document.dispatchEvent(new CustomEvent('test-open', { detail: ${JSON.stringify(url)} }))`
            );
            const fileFront = await until(async () => {
                const front = (await windowsNow()).at(-1);
                return front?.mod === 'editor' && front.key && (await mark(services, 'opened')) === 'true';
            }, 5000);
            check(
                'a file the active mod opens brings the window of the mod that opens it front as the key window',
                probeKey === PROBE && fileFront && (await keyMod()) === 'editor',
                JSON.stringify({
                    before: probeKey,
                    opened: await mark(services, 'opened'),
                    windows: (await windowsNow()).map(({ mod, key }) => mod + (key ? ' key' : '')),
                })
            );
        }
        // A mod's web window is a window on the desktop: its web page under the title bar the shell draws, which holds
        // the page's title and its site, so a page cannot pass for another, and it goes as the mod closes it.
        const webUser = await page('deckit://web-user.mod');
        await webUser?.evaluate(`document.dispatchEvent(new CustomEvent('test-web-open', { detail: '${FRONT_TAB}' }))`);
        // The desktop's web window, the window whose content is a site, and its title bar as a seat reads it:
        // `{ window, bar, title }`.
        const webReader = await sitting(home, 'web-reader', 'Web Reader');
        const webWindow = async () => {
            const window = (await windowsNow()).find(({ url }) => /^https?:/.test(url || ''));
            if (!window) return null;
            const ref = `w${window.id}.bar`;
            const line = webReader
                .as('read', 'window', `w${window.id}`)
                .split('\n')
                .find((each) => each.endsWith(` ${ref}`));
            try {
                const bar = line ? JSON.parse(webReader.as('read', 'node', ref, '--json')).rect : null;
                return { window, bar, title: /^\s*titlebar "(.*)" w\d+\.bar$/.exec(line ?? '')?.[1] };
            } catch {
                return { window, bar: null, title: undefined };
            }
        };
        const webAt = await until(async () => (await mark(webUser, 'at')) === FRONT_TAB, 8000);
        const shownIn = await until(webWindow, 3000);
        // The site shows at once; the page's title once it has read it.
        const webTitle = await until(
            async () => /^\S.* \(example\.com\)$/.test((await webWindow())?.title || '') && (await webWindow()).title,
            5000
        );
        check(
            "a mod's web window is a window on the desktop, its page under the title bar the shell draws, with its site",
            webAt &&
                !!shownIn?.bar &&
                shownIn.window.rect.x === shownIn.bar.x &&
                shownIn.window.rect.y === shownIn.bar.y + shownIn.bar.height &&
                webTitle === 'Example Domain (example.com)',
            `${await mark(webUser, 'at')} ${webTitle} ${JSON.stringify(shownIn)}`
        );
        await webUser?.evaluate(`document.dispatchEvent(new CustomEvent('test-web-close'))`);
        const webClosed = await until(async () => (await webWindow()) === null, 3000);
        check("a mod's web window goes as the mod closes it", webClosed, JSON.stringify(await webWindow()));
        await webReader.leaves();
        // What a session's page was given is the session's: read once the page is gone, the cookie it set is sent.
        {
            const site = require('http').createServer((request, response) => {
                if (request.url === '/sign-in') {
                    response.writeHead(200, { 'Set-Cookie': 'probe=kept; Path=/; Max-Age=3600' });
                    return response.end('signed in');
                }
                response.end(request.headers.cookie || 'no cookie');
            });
            await new Promise((resolve) => site.listen(0, '127.0.0.1', resolve));
            const at = `http://127.0.0.1:${site.address().port}`;
            await webUser?.evaluate(
                `document.dispatchEvent(new CustomEvent('test-web-open', { detail: '${at}/sign-in' }))`
            );
            await until(async () => (await mark(webUser, 'loaded')) === `${at}/sign-in`, 8000);
            await webUser?.evaluate(`document.dispatchEvent(new CustomEvent('test-web-close'))`);
            await until(async () => (await webWindow()) === null, 3000);
            await webUser?.evaluate(`document.dispatchEvent(new CustomEvent('test-web-fetch', {
                detail: { as: 'kept', url: '${at}/echo' },
            }))`);
            const answer = await until(() => mark(webUser, 'kept'), 5000);
            const read = Buffer.from(JSON.parse(answer || '{}').bytes || []).toString();
            site.close();
            check(
                "a session's fetch sends the cookies its page was given, once the page is gone",
                read === 'probe=kept',
                read
            );
        }

        // A session's fetch is a page's fetch sent as the session: it follows redirects, keeps the cookies answers set
        // and sends them again, sends a body and headers, reads bytes, and answers a status that is no success.
        {
            const site = require('http').createServer((request, response) => {
                const parts = [];
                request.on('data', (part) => parts.push(part));
                request.on('end', () => {
                    if (request.url === '/set') {
                        response.writeHead(302, { Location: '/echo', 'Set-Cookie': 'probe=kept; Path=/' });
                        return response.end();
                    }
                    if (request.url === '/bytes') return response.end(Buffer.from([0, 255, 1, 254]));
                    if (request.url === '/large') return response.end(Buffer.alloc(4 * 1024 * 1024 + 1));
                    if (request.url === '/none') {
                        response.writeHead(204);
                        return response.end();
                    }
                    if (request.url !== '/echo') {
                        response.writeHead(404);
                        return response.end('gone');
                    }
                    const { method, headers } = request;
                    const echo = {
                        method,
                        body: Buffer.concat(parts).toString(),
                        probe: headers['x-probe'],
                        agent: headers['user-agent'],
                    };
                    response.writeHead(200, { 'Content-Type': 'application/json' });
                    response.end(JSON.stringify({ ...echo, cookie: headers.cookie }));
                });
            });
            await new Promise((resolve) => site.listen(0, '127.0.0.1', resolve));
            const at = `http://127.0.0.1:${site.address().port}`;
            const fetched = async (as, url, init) => {
                await webUser?.evaluate(`document.dispatchEvent(new CustomEvent('test-web-fetch', {
                    detail: ${JSON.stringify({ as, url, init })},
                }))`);
                const answer = await until(() => mark(webUser, as), 5000);
                return answer ? JSON.parse(answer) : null;
            };
            const bodyOf = (answer) => Buffer.from(answer?.bytes || []).toString();
            const followed = await fetched('followed', `${at}/set`);
            const posted = await fetched('posted', `${at}/echo`, {
                method: 'POST',
                headers: [
                    ['X-Probe', 'sent'],
                    ['User-Agent', 'Probe/1'],
                ],
                body: Buffer.from('hello').toString('base64'),
            });
            const bytes = await fetched('bytes', `${at}/bytes`);
            const missing = await fetched('missing', `${at}/missing`);
            const manual = await fetched('manual', `${at}/set`, { redirect: 'manual' });
            const refused = await fetched('refused', `${at}/set`, { redirect: 'error' });
            const none = await fetched('none', `${at}/none`);
            const large = await fetched('large', `${at}/large`);
            site.close();
            const echoed = (answer) => JSON.parse(bodyOf(answer) || '{}');
            check(
                "a session's fetch follows a redirect and sends the cookie it set",
                followed?.url === `${at}/echo` && followed.redirected && echoed(followed).cookie === 'probe=kept',
                JSON.stringify(followed)
            );
            check(
                "a session's fetch sends its method, headers, user agent and body, and the session's cookies",
                JSON.stringify(echoed(posted)) ===
                    JSON.stringify({
                        method: 'POST',
                        body: 'hello',
                        probe: 'sent',
                        agent: 'Probe/1',
                        cookie: 'probe=kept',
                    }),
                JSON.stringify(posted)
            );
            check(
                "a session's fetch reads an answer's bytes, and answers a status that is no success",
                JSON.stringify(bytes?.bytes) === '[0,255,1,254]' &&
                    missing?.status === 404 &&
                    bodyOf(missing) === 'gone',
                JSON.stringify([bytes, missing])
            );
            check(
                "a session's fetch heeds the request's redirect",
                manual?.status === 302 &&
                    manual.headers.location === '/echo' &&
                    !manual.redirected &&
                    refused?.kind === 'REFUSED',
                JSON.stringify([manual, refused])
            );
            check(
                "a session's fetch answers no body for a status with none, and refuses an answer past its limit",
                none?.status === 204 && none.bytes === null && large?.kind === 'QUOTA_EXCEEDED',
                JSON.stringify([none, large])
            );
        }

        // A region in the parent's window: the child is laid over it, between the window's content and its buttons,
        // and goes as the window is minimized, back as its app opened brings it.
        await show('region-parent');
        const parent = await page('deckit://region-parent.mod');
        const parentWindow = await windowOf('region-parent');
        const child = await page('deckit://region-child.mod');
        const slot = `(() => { const r = document.getElementById('region-slot').getBoundingClientRect(); return [r.width, r.height].map(Math.round).join('x'); })()`;
        const seen = `document.documentElement.dataset.shown === 'yes' ? innerWidth + 'x' + innerHeight : 'hidden'`;
        const laid = await until(
            async () => (await child.evaluate(seen)) === (await parentWindow?.evaluate(slot)),
            3000
        );
        check(
            'a region in a window lays its child over it',
            laid,
            `${await child.evaluate(seen)} in ${await parentWindow?.evaluate(slot)}, ${await keyMod()} key`
        );
        const regionStack = await stackNow();
        const parentId = (await windowsNow()).find(({ mod }) => mod === 'region-parent')?.id;
        const at = (match) => regionStack.findIndex(match);
        const childAt = at(({ url }) => url.startsWith('deckit://region-child.mod'));
        const slotAt = await parentWindow?.evaluate(
            `(() => { const r = document.getElementById('region-slot').getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height }; })()`
        );
        const parentFrame = (await windowsNow()).find(({ id }) => id === parentId)?.rect;
        // What a press reaches at the middle of each of the parent's window's buttons, as a seat reads their places.
        const regionReader = await sitting(home, 'region-reader', 'Region Reader');
        const buttonsReached = [];
        for (const name of ['close', 'minimize', 'zoom']) {
            let rect = null;
            try {
                rect = JSON.parse(regionReader.as('read', 'node', `w${parentId}.${name}`, '--json')).rect;
            } catch {
                rect = null;
            }
            if (rect)
                buttonsReached.push(
                    await pageAt({ x: Math.round(rect.x + rect.width / 2), y: Math.round(rect.y + rect.height / 2) })
                );
        }
        await regionReader.leaves();
        check(
            "a child shown in a region is over its parent's window's content and under its buttons, where the region is",
            childAt >
                at(
                    ({ opener, name }) =>
                        opener.startsWith('deckit://region-parent.mod') && /^deckit-window-/.test(name)
                ) &&
                buttonsReached.length === 3 &&
                !buttonsReached.includes(regionStack[childAt]?.id) &&
                near(
                    regionStack[childAt]?.rect,
                    slotAt && parentFrame && { ...slotAt, x: parentFrame.x + slotAt.x, y: parentFrame.y + slotAt.y }
                ),
            JSON.stringify({
                stack: namesOf(regionStack),
                child: regionStack[childAt]?.rect,
                slotAt,
                parentFrame,
                buttonsReached,
            })
        );
        await parentWindow?.key('m', 'KeyM', META, 77);
        const gone = await until(async () => (await child.evaluate(seen)) === 'hidden', 3000);
        check("minimizing the parent's window takes its region away", gone, await child.evaluate(seen));
        await show('region-parent');
        const back = await until(
            async () => (await child.evaluate(seen)) === (await parentWindow?.evaluate(slot)),
            3000
        );
        check("the parent's window brought back brings the region back", back, await child.evaluate(seen));

        // The owner of an interface whose page loads again by itself ends its connections: the user's onConnect
        // cleanup runs, and the owner's next run connects again.
        const screens = Number(await mark(user, 'screens'));
        await screen?.evaluate('location.reload()');
        const cleaned = await until(async () => (await mark(user, 'cleaned')) === '1', 4000);
        check(
            "an owner that ends calls the cleanup its user's onConnect answered",
            cleaned,
            await mark(user, 'cleaned')
        );
        const reconnected = await until(
            async () =>
                (await mark(user, 'screens')) === String(screens + 1) &&
                (await mark(screen, 'connected')) === 'broker-user',
            6000
        );
        check('an owner that runs again connects again', reconnected, await mark(user, 'screens'));

        // A mod's page loading again by itself ends its run: a mod that uses an interface it owns runs on, as a child
        // in a region does as its parent runs again, and the owner of an interface it used hears its connection end. A
        // mod restarted from Settings runs again, in a new document.
        const started = `performance.timeOrigin`;
        const origin = await user?.evaluate(started);
        const childOrigin = await child.evaluate(started);
        const parentOrigin = await parent.evaluate(started);
        const lasting = await mark(user, 'lasting');
        await provider?.evaluate('location.reload()');
        await parent.evaluate('location.reload()');
        // The owner ran again once the user's document hears it connect again, and the parent once its page is a new
        // document that has run: each is read then.
        const heard = await until(async () => (await mark(user, 'lasting')) !== lasting, 6000);
        const parentAgain = await until(async () => {
            const now = await parent.evaluate(started);
            return typeof now === 'number' && now !== parentOrigin;
        }, 6000);
        const userNow = await user?.evaluate(started);
        const childNow = await child.evaluate(started);
        check(
            "a mod whose interface's owner ran again runs on",
            heard && userNow === origin,
            JSON.stringify({ heard, lasting: await mark(user, 'lasting'), origin, userNow })
        );
        check(
            'a child whose parent ran again runs on',
            parentAgain && childNow === childOrigin,
            JSON.stringify({ parentAgain, childOrigin, childNow })
        );
        await user?.evaluate('location.reload()');
        const disconnected = await until(async () => (await mark(screen, 'disconnected')) === 'broker-user true', 3000);
        check(
            "a user that ends is heard by its owner's disconnect, with the connection its connect was given",
            disconnected,
            await mark(screen, 'disconnected')
        );
        const providerOrigin = await (await page('deckit://broker-provider.mod'))?.evaluate(started);
        // On the native host Settings is brought front as a person brings it, so the local seat's press lands in it.
        if (!settings) {
            settingsSeat = await sitting(home, 'settings-reader', 'Settings Reader');
            await show('settings');
        }
        const providerLines = (await settingsLines()).length;
        if (settings)
            await settings.evaluate(`${rowOf('Broker Provider')}.querySelector('[title^="Restart this mod"]').click()`);
        const providerPressed = settings ? null : await settingsRowPress('Broker Provider', 'Restart this mod');
        const relaunched = await until(async () => {
            const now = await (await page('deckit://broker-provider.mod'))?.evaluate(started);
            return typeof now === 'number' && now !== providerOrigin;
        }, 6000);
        const providerRow = settings
            ? []
            : settingsRow(await settingsLines(), 'Broker Provider').map(({ role, name, states }) =>
                  `${role} ${name}${states}`.trim()
              );
        check(
            'a mod restarted from Settings runs again, in a new document',
            relaunched,
            JSON.stringify({
                providerOrigin: providerOrigin ?? null,
                now: (await (await page('deckit://broker-provider.mod'))?.evaluate(started)) ?? null,
                pressed: providerPressed,
                mods: (await windowsNow()).map(({ mod }) => mod),
                lines: providerLines,
                row: providerRow,
                turns: settingsTurns,
            }).slice(0, 1200)
        );
        notYet = '';

        // A main process module finds the window its mod's page is shown in while the mod has a window on the desktop,
        // and none once it has none.
        await show('window-probe');
        const probe = await page('deckit://window-probe.mod');
        check('a main process module finds the window its page is shown in, on the desktop', await probeFinds(), '');
        await (await windowOf('window-probe'))?.key('w', 'KeyW', META, 87);
        await until(async () => !(await windowsNow()).some(({ mod }) => mod === 'window-probe'), 3000);
        check(
            'a main process module of a mod with no window finds no window its page is shown in',
            !(await probeFinds()),
            ''
        );
        await show('window-probe');
        const probeWindow = await windowOf('window-probe');
        // A shown mod's next revision installed over it: its page is replaced while the desktop lays it, the new one
        // loads, and the desktop goes on laying it in its region.
        const was = await child.evaluate(started);
        const next = JSON.stringify(path.join(home, '..', NEXT_CHILD));
        await probe.evaluate(`document.dispatchEvent(new CustomEvent('test-install-from', { detail: ${next} }))`);
        await probeWindow.press('#install');
        const installed = await until(
            async () => (await probe.evaluate('document.documentElement.dataset.installed')) || false,
            8000
        );
        check("a mod's next revision installs over it", installed === 'region-child', installed);
        const loaded = await until(async () => {
            const now = await (await page('deckit://region-child.mod'))?.evaluate(started);
            return typeof now === 'number' && now !== was;
        }, 8000);
        check("a shown mod's next revision loads in a page of its own", loaded, '');
        // A mod with a main process module, its next revision installed while it runs and the mod restarted from
        // Settings, runs its new code: its page's and its module's, with no restart of the app.
        const versionOf = async () =>
            (await page(`deckit://${NATIVE_VERSION}.mod`))?.evaluate('document.documentElement.dataset.version');
        const nativeBefore = await until(versionOf, 6000);
        const nextNative = JSON.stringify(path.join(home, '..', NATIVE_NEXT));
        await probe.evaluate(`document.dispatchEvent(new CustomEvent('test-install-from', { detail: ${nextNative} }))`);
        await probe.evaluate('delete document.documentElement.dataset.installed');
        await probeWindow.press('#install');
        const nativeInstalled = await until(async () => (await mark(probe, 'installed')) || false, 8000);
        notYet = settings ? '' : 'the Mods section is not native yet';
        if (settings)
            await settings.evaluate(`${rowOf('Native Version')}.querySelector('[title^="Restart this mod"]').click()`);
        else {
            await show('settings');
            await settingsRowPress('Native Version', 'Restart this mod');
            await settingsSeat.leaves();
            // The probe, whose page launches what follows, brought front again as a person goes back to it.
            await show('window-probe');
        }
        const nativeAfter = await until(async () => ((await versionOf()) === '2 2' ? '2 2' : false), 8000);
        check(
            'a mod with a main process module, its next revision installed and restarted from Settings, runs its new code',
            nativeBefore === '1 1' && nativeInstalled === NATIVE_VERSION && nativeAfter === '2 2',
            JSON.stringify({
                nativeBefore: nativeBefore ?? null,
                nativeInstalled,
                nativeAfter: nativeAfter || (await versionOf()),
            })
        );
        notYet = '';
        // A native mod launched from the probe's page opens its window on the desktop, and a picture of the window's
        // surface shows its SwiftUI view: the left half one colour, the right half another. Its zoom button, pressed by a
        // seat, fills the tile area with it, and a picture at its new size shows the halves at that size.
        // Electron runs no native mod (the seed ships none to it): the check runs on the native host only.
        if (host === 'swift') {
            const nativeWindow = async () => (await windowsNow()).find(({ mod }) => mod === SURFACE_PROBE);
            await probe.evaluate(
                `delete document.documentElement.dataset.loaded; document.dispatchEvent(new CustomEvent('test-load', { detail: ['${SURFACE_PROBE}'] }))`
            );
            const nativeOpened = await until(nativeWindow, 8000);
            check(
                'a native mod launched opens its window on the desktop',
                !!nativeOpened,
                JSON.stringify({ loaded: await mark(probe, 'loaded'), windows: await windowsNow() })
            );
            const halvesAt = async (rect, id = nativeOpened?.id) => {
                const picture = await surfacePicture(`deckit-window-${id}`);
                if (typeof picture !== 'string') return { error: picture?.error };
                const { width, height, pixels } = readPng(Buffer.from(picture, 'base64'));
                const at = (x, y) => [...pixels.subarray((y * width + x) * 4, (y * width + x) * 4 + 3)];
                const scale = width / rect.width;
                const middle = Math.round(height / 2);
                const colours = [width / 4, width / 2 - 3, width / 2 + 2, (width * 3) / 4].map((x) =>
                    at(Math.round(x), middle)
                );
                const like = (colour, expected) => colour.every((byte, index) => Math.abs(byte - expected[index]) <= 4);
                const halves =
                    like(colours[0], [0x20, 0x60, 0xc0]) &&
                    like(colours[1], [0x20, 0x60, 0xc0]) &&
                    like(colours[2], [0xe0, 0xa0, 0x20]) &&
                    like(colours[3], [0xe0, 0xa0, 0x20]);
                const sized = scale >= 1 && Math.abs(height - rect.height * scale) <= 2;
                return { ok: halves && sized, width, height, rect, colours };
            };
            const drawn = await until(async () => {
                const halves = nativeOpened && (await halvesAt(nativeOpened.rect));
                return halves?.ok && halves;
            }, 5000);
            check(
                "a native mod's window shows its SwiftUI view, the left half one colour and the right half another",
                !!drawn,
                JSON.stringify(drawn || (nativeOpened && (await halvesAt(nativeOpened.rect))))
            );
            // The window's view and the web pages laid under it pictured at its bottom corners, the points picked from
            // the radius the layout rounds a window by: the pixel just outside each is the one the pages under it have
            // there, and the one just inside its view's. Its view is no web page: the stage lays it by its surface's
            // name, in the cuts of the views it is in, and the driver pictures it by that name.
            const { RADIUS } = await import(
                require('url').pathToFileURL(
                    path.join(__dirname, '..', '..', 'deckit', 'deckit-shell', 'shell', 'desktop', 'model', 'layout.js')
                ).href
            );
            const cornersAt = async (window) => {
                const { layers = [], hits = [] } = (await desktopLaid()) ?? {};
                const name = `deckit-window-${window.id}`;
                const content = hits.findLastIndex(({ id }) => id === name);
                if (content < 0) return { error: 'no view laid', name, ids: hits.map(({ id }) => id) };
                const under = layers.filter((layer) => !layer.material && hits.indexOf(layer) < content);
                const surface = { id: name, rect: window.rect, clips: hits[content].clips };
                const pictures = [
                    await stagePicture([...under, surface], window.rect),
                    await stagePicture(under, window.rect),
                ];
                if (!pictures.every((png) => typeof png === 'string')) return { error: pictures };
                const [whole, below] = pictures.map((png) => readPng(Buffer.from(png, 'base64')));
                const at = ({ width, pixels }, [x, y]) => [
                    ...pixels.subarray((y * width + x) * 4, (y * width + x) * 4 + 4),
                ];
                const cut = RADIUS - RADIUS / Math.SQRT2;
                const [out, into] = [Math.floor(cut - 1.5), Math.floor(cut + 1.5)];
                const [right, bottom] = [whole.width - 1, whole.height - 1];
                const outside = [
                    [out, bottom - out],
                    [right - out, bottom - out],
                ];
                const inside = [
                    [into, bottom - into],
                    [right - into, bottom - into],
                ];
                const shown = outside.map((point) => at(whole, point));
                const behind = outside.map((point) => at(below, point));
                const view = inside.map((point) => at(whole, point));
                const like = (colour, expected) => expected.every((byte, index) => Math.abs(colour[index] - byte) <= 4);
                const ok =
                    shown.every((colour, index) => colour.join() === behind[index].join()) &&
                    like(view[0], [0x20, 0x60, 0xc0, 0xff]) &&
                    like(view[1], [0xe0, 0xa0, 0x20, 0xff]);
                return { ok, rect: window.rect, clips: surface.clips, outside, inside, shown, behind, view };
            };
            const corners = nativeOpened && (await cornersAt(nativeOpened));
            check(
                "a native mod's window's rounded corners show what is under it just outside them and its view inside",
                !!corners?.ok,
                JSON.stringify(corners)
            );
            const keyBeforeZoom = await keyMod();
            const zoomer = await sitting(home, 'native-reader', 'Native Reader');
            zoomer.as('press', `w${nativeOpened?.id}.zoom`);
            const zoomedNative = await until(async () => {
                const now = await nativeWindow();
                return now && now.rect.width !== nativeOpened?.rect.width && now;
            }, 3000);
            const redrawn = await until(async () => {
                const halves = zoomedNative && (await halvesAt(zoomedNative.rect));
                return halves?.ok && halves.width !== drawn?.width && halves;
            }, 5000);
            check(
                "a native mod's window resized shows its view laid at the new size",
                !!redrawn,
                JSON.stringify({
                    key: keyBeforeZoom,
                    before: drawn,
                    after: redrawn || (zoomedNative && (await halvesAt(zoomedNative.rect))),
                    window: zoomedNative || (await nativeWindow()),
                })
            );
            await zoomer.leaves();
            // Its button and field take input, the probe titling its window `clicks <n>, text <text>`: a click of the
            // machine's pointer on the button counts and makes it key, where the tile chord moves it; a seat's press
            // put into its surface counts too, and text typed into the field, by a seat and by the machine, arrives.
            const surface = `deckit-window-${nativeOpened?.id}`;
            const titled = (title) => until(async () => (await nativeWindow())?.title === title, 3000);
            const seated = (event) => putInput(surface, { ...event, source: 'native-input' });
            const seatClick = async (x, y) => {
                await seated({ event: 'pointer', type: 'down', x, y });
                await seated({ event: 'pointer', type: 'up', x, y });
            };
            const beforeClick = await nativeWindow();
            for (const type of ['down', 'up']) {
                await mouseAt(type, { x: (beforeClick?.rect.x ?? 0) + 50, y: (beforeClick?.rect.y ?? 0) + 25 });
            }
            check(
                "a native mod's window takes a click of the machine's pointer on its button",
                await titled('clicks 1, text '),
                JSON.stringify(await nativeWindow())
            );
            const beforeTile = await nativeWindow();
            await desktopKey('ArrowLeft', 'ArrowLeft', CTRL | ALT);
            const tiled = await until(async () => {
                const now = await nativeWindow();
                return now && (now.rect.x !== beforeTile?.rect.x || now.rect.width !== beforeTile?.rect.width) && now;
            }, 3000);
            check(
                "the tile chord moves a native mod's window while it is key",
                !!tiled,
                JSON.stringify({ before: beforeTile, after: await nativeWindow() })
            );
            await seatClick(50, 25);
            check(
                "a native mod's window takes a seat's press on its button",
                await until(async () => (await nativeWindow())?.title.startsWith('clicks 2,'), 3000),
                JSON.stringify(await nativeWindow())
            );
            await seatClick(180, 25);
            await seated({ event: 'key', type: 'down', key: 'a', code: 'KeyA' });
            await seated({ event: 'key', type: 'up', key: 'a', code: 'KeyA' });
            await desktopKey('b', 'KeyB');
            check(
                "a native mod's window takes text typed into its field, by a seat and by the machine",
                await until(async () => (await nativeWindow())?.title.endsWith('text ab'), 3000),
                JSON.stringify(await nativeWindow())
            );
            // A seat reads the window's content as it reads a page's, the button and the field the probe marks each a
            // line with its name and a ref, and a press by the button's ref counts.
            const nativeReader = await sitting(home, 'native-surface-reader', 'Native Surface Reader');
            const readNative = () => nativeReader.as('read', 'window', `w${nativeOpened?.id}`);
            const lineOf = (read, pattern) => read.split('\n').find((line) => pattern.test(line));
            const nativeRead = await until(() => {
                const read = readNative();
                return lineOf(read, /\bbutton\b.*\bPress\b/) && lineOf(read, /\btextbox\b.*\bText\b/) && read;
            }, 3000);
            check(
                "a seat reads a native mod's window, its button and its field each by name",
                !!nativeRead,
                readNative()
            );
            // The probe's kit list of seats reads as the Seats screen's: a list by its name, each row a button by the
            // seat's name, the chosen one pressed and selected.
            const seatsRead = await until(() => {
                const read = readNative();
                const rows = [/\blist\b.*\bSeats\b/, /\bbutton\b.*\bAda\b.*\bpressed\b.*\bselected\b/];
                rows.push(/\bbutton\b.*\bLin\b.*\bnot pressed\b/);
                return rows.every((row) => lineOf(read, row)) && !lineOf(read, /\bLin\b.*\bselected\b/) && read;
            }, 3000);
            check("a seat reads a native mod's kit list and its rows as the web list's", !!seatsRead, readNative());
            const pressLine = nativeRead ? lineOf(nativeRead, /\bbutton\b.*\bPress\b/) : '';
            const pressRef = pressLine.trim().split(' ').at(-1);
            const pressed = nativeReader.as('press', pressRef);
            check(
                "a seat's press by the ref of a native mod's button counts",
                await until(async () => (await nativeWindow())?.title.startsWith('clicks 3,'), 3000),
                JSON.stringify({ ref: pressRef, pressed, window: await nativeWindow() })
            );
            // A seat presses the field by its ref and types: the field's node answers the typed value and its selection.
            const fieldLine = nativeRead ? lineOf(nativeRead, /\btextbox\b.*\bText\b/) : '';
            const fieldRef = fieldLine.trim().split(' ').at(-1);
            nativeReader.as('press', fieldRef);
            nativeReader.as('type', 'Seen');
            const fieldNode = () => {
                try {
                    return JSON.parse(nativeReader.as('read', 'node', fieldRef, '--json'));
                } catch {
                    return null;
                }
            };
            const typedNode = await until(() => {
                const node = fieldNode();
                const value = node?.node?.states?.find((state) => state.startsWith('value '));
                return value?.includes('Seen') && node.selection && node;
            }, 3000);
            check(
                "a seat's node of a native field it typed in answers its value and its selection",
                !!typedNode,
                JSON.stringify({ ref: fieldRef, node: fieldNode() })
            );
            // A press on the probe's menu button opens its menu over the content, past the toolbar that clips its row:
            // the menu is drawn in the content's overlay, a document of the window's listed as an overlay, numbered as
            // the seat is first told of it, where a seat reads it and its items and presses one by its ref, and the
            // menu runs it and closes.
            const readOf = (read) => read.split('\n').filter((line) => /\b(document|menu|menuitem)\b/.test(line));
            const menuLine = nativeRead ? lineOf(nativeRead, /\bbutton\b.*\bMenu\b/) : '';
            const menuRef = menuLine.trim().split(' ').at(-1);
            const menuPressed = nativeReader.as('press', menuRef);
            const menuRead = await until(() => {
                const read = readNative();
                return inOverlay(read, /\bmenu\b.*\bMenu\b/) && inOverlay(read, /\bmenuitem\b.*\bBeta\b/) && read;
            }, 3000);
            check(
                "a seat's press on a native mod's menu button opens its menu, read with its items",
                !!menuRead,
                JSON.stringify({ ref: menuRef, pressed: menuPressed, read: readOf(readNative()) })
            );
            const betaLine = menuRead ? lineOf(menuRead, /\bmenuitem\b.*\bBeta\b/) : '';
            const betaRef = betaLine.trim().split(' ').at(-1);
            const betaPressed = nativeReader.as('press', betaRef);
            const chosen = await titled('menu Beta');
            const closed = await until(() => {
                const read = readNative();
                return !lineOf(read, /\bmenuitem\b/) && read;
            }, 3000);
            check(
                "a seat's press by the ref of a native menu's item runs it and closes the menu",
                !!chosen && !!closed,
                JSON.stringify({
                    ref: betaRef,
                    pressed: betaPressed,
                    window: await nativeWindow(),
                    read: readOf(readNative()),
                })
            );
            // A seat's press on the probe's Move button moves its red block from 10 to 370 points across in three
            // seconds: its animation lays the surface's content out each frame, so pictures taken meanwhile show it
            // at places between, the last at its end, with no mark on it.
            const blockAt = async () => {
                const window = await nativeWindow();
                const picture = window && (await surfacePicture(`deckit-window-${window.id}`));
                if (typeof picture !== 'string') return null;
                const { width, height, pixels } = readPng(Buffer.from(picture, 'base64'));
                const scale = width / window.rect.width;
                const row = Math.round(270 * scale);
                if (row >= height) return null;
                for (let x = 0; x < width; x += 1) {
                    const at = (row * width + x) * 4;
                    if (pixels[at] > 200 && pixels[at + 1] < 60 && pixels[at + 2] < 60) return Math.round(x / scale);
                }
                return null;
            };
            const blockBefore = await blockAt();
            await seatClick(40, 235);
            const blockPlaces = [];
            const sweepEnd = Date.now() + 3800;
            while (Date.now() < sweepEnd) {
                blockPlaces.push(await blockAt());
                await sleep(100);
            }
            const blockBetween = new Set(blockPlaces.filter((x) => x > 10 && x < 370));
            check(
                "a native mod's animation is drawn as it runs: pictures show its block between, then at its end",
                blockBefore === 10 && blockBetween.size >= 2 && blockPlaces.at(-1) === 370,
                JSON.stringify({ before: blockBefore, places: blockPlaces })
            );
            // The window, moved by a drag of its title bar, is left at a frame. Its process killed, as a crash ends it,
            // the run crashes and the window closes, the app and its other windows going on. The mod is no background
            // mod, so whether it runs again is its asker's: launched again it runs in a new process, whose window
            // opens at the frame the one before was left at, drawn anew, and a seat's press on it counts.
            const movedFrom = await nativeWindow();
            const grip = movedFrom && { x: movedFrom.rect.x + movedFrom.rect.width - 60, y: movedFrom.rect.y - 20 };
            if (grip) {
                await mouseAt('down', grip);
                for (let step = 1; step <= 6; step++) {
                    await mouseAt('dragged', { x: grip.x - step * 10, y: grip.y + step * 6 });
                }
                await mouseAt('up', { x: grip.x - 60, y: grip.y + 36 });
            }
            const movedNative = await until(async () => {
                const now = await nativeWindow();
                return now && now.rect.y !== movedFrom?.rect.y && now;
            }, 3000);
            check(
                "a native mod's window is moved by a drag of its title bar",
                !!movedNative,
                JSON.stringify({ grip, before: movedFrom, after: await nativeWindow() })
            );
            const others = async () =>
                (await windowsNow()).filter(({ mod }) => mod !== SURFACE_PROBE).map(({ id }) => id);
            const othersBefore = await others();
            const appBefore = await probe.evaluate('location.href');
            const killed = movedNative ? await surfaceKill(`deckit-window-${movedNative.id}`) : null;
            const nativeClosed = await until(
                async () => !(await windowsNow()).some(({ id }) => id === movedNative?.id),
                3000
            );
            check(
                "a native mod's window closes when its process is killed",
                !!movedNative && nativeClosed,
                JSON.stringify({ killed, windows: await windowsNow() })
            );
            await probe.evaluate(
                `delete document.documentElement.dataset.loaded; document.dispatchEvent(new CustomEvent('test-load', { detail: ['${SURFACE_PROBE}'] }))`
            );
            const reopened = await until(async () => {
                const now = await nativeWindow();
                return now && now.id !== movedNative?.id && now;
            }, 8000);
            const othersAfter = await others();
            const appAfter = await probe.evaluate('location.href');
            const goneOn = othersBefore.every((id) => othersAfter.includes(id)) && !!appAfter && appAfter === appBefore;
            check(
                "a native mod's run whose process is killed, launched again, comes back, the app and its windows going on",
                !!reopened && goneOn,
                JSON.stringify({ reopened, othersBefore, othersAfter, appBefore, appAfter })
            );
            check(
                "a native mod's window opened again stands at the frame it was left at",
                !!reopened && near(reopened.rect, movedNative?.rect),
                JSON.stringify({ left: movedNative?.rect, now: reopened?.rect })
            );
            const drawnAgain = await until(async () => {
                const halves = reopened && (await halvesAt(reopened.rect, reopened.id));
                return halves?.ok && halves;
            }, 5000);
            check(
                "a native mod's window opened again shows its view, drawn by its new process",
                !!drawnAgain,
                JSON.stringify(drawnAgain || (reopened && (await halvesAt(reopened.rect, reopened.id))))
            );
            const readAgain = () => nativeReader.as('read', 'window', `w${reopened?.id}`);
            const againRead = await until(() => {
                const read = readAgain();
                return lineOf(read, /\bbutton\b.*\bPress\b/) && read;
            }, 3000);
            const againLine = againRead ? lineOf(againRead, /\bbutton\b.*\bPress\b/) : '';
            const againRef = againLine.trim().split(' ').at(-1);
            const againPressed = againRef ? nativeReader.as('press', againRef) : null;
            check(
                "a seat's press on a native mod's window opened again counts",
                await until(async () => (await nativeWindow())?.title.startsWith('clicks 1,'), 3000),
                JSON.stringify({ ref: againRef, pressed: againPressed, window: await nativeWindow() })
            );
            await nativeReader.leaves();
            await probe.evaluate(
                `delete document.documentElement.dataset.quit; document.dispatchEvent(new CustomEvent('test-quit', { detail: '${SURFACE_PROBE}' }))`
            );
            await until(async () => !(await nativeWindow()), 4000);
        }
        // A mod installed and launched that sets an item joins the status bar: a glyph's item left of the clock, the
        // capsule wider by it and a gap. What it sets anew is drawn and named, and an item of another shape is refused.
        const unjoined = await capsuleNow();
        await probe.evaluate(
            `document.dispatchEvent(new CustomEvent('test-install-from', { detail: ${JSON.stringify(path.join(home, '..', JOINS))} }))`
        );
        await probe.evaluate('delete document.documentElement.dataset.installed');
        await probeWindow.press('#install');
        await until(async () => (await mark(probe, 'installed')) === JOINS, 8000);
        await probe.evaluate(
            `delete document.documentElement.dataset.loaded; document.dispatchEvent(new CustomEvent('test-load', { detail: ['${JOINS}'] }))`
        );
        const joined =
            (await until(async () => {
                const now = await capsuleNow();
                return now.joined && besideClock(now)?.room === besideClock(unjoined)?.room + 36 && now;
            }, 8000)) || (await capsuleNow());
        check(
            'an item a mod sets comes into the status bar left of the clock, and the capsule grows to hold it',
            joined.joined?.width === 32 &&
                joined.joined.x === 2 &&
                joined.joined.name === 'Star' &&
                joined.fixed?.x === 38 &&
                joined.bar.x + joined.bar.width === unjoined.bar.x + unjoined.bar.width,
            JSON.stringify({ unjoined, joined })
        );
        const joinsPage = await page(`deckit://${JOINS}.mod`);
        const setItem = (item) =>
            joinsPage?.evaluate(
                `delete document.documentElement.dataset.set; document.dispatchEvent(new CustomEvent('test-item', { detail: ${JSON.stringify(item)} }))`
            );
        await setItem({ name: 'Star', icon: 'star', command: 'show', count: 120, tone: 'attention' });
        const star = await countedWide('99+');
        // The bar's window is resized after its page drew the item: the item counts once both are laid. Where no text
        // is measured, the item is as wide as it is read, wider than the glyph's alone.
        const itemCounted = await until(async () => {
            const now = await capsuleNow();
            const wide = star ?? (host === 'swift' && now.joined?.width > 32 ? now.joined.width : null);
            return (
                now.joined?.name === 'Star, 99+, attention' &&
                now.joined.width === wide &&
                besideClock(now)?.room === besideClock(unjoined)?.room + wide + 4 &&
                now
            );
        }, 4000);
        check(
            'an item set anew is named by its name, its count and its attention, and laid as wide as it draws',
            itemCounted,
            JSON.stringify({ itemCounted, star, now: await capsuleNow() })
        );
        await setItem({ name: 'Star', label: 'x'.repeat(25) });
        const refusedItem = await until(async () => await mark(joinsPage, 'set'), 4000);
        check(
            'an item of another shape is refused, and the one set before stands',
            refusedItem === 'INVALID_ARGUMENT' && (await capsuleNow()).joined?.name === 'Star, 99+, attention',
            JSON.stringify({ refusedItem, now: await capsuleNow() })
        );
        // A press on the item runs its command on its mod, which toggles a view of its own under the item's anchor:
        // their right edges in line, 8 under the bar. A second press puts it away.
        const itemView = async () =>
            (await laidNow())
                .flatMap(({ stages }) => stages.flatMap(({ pages: laid }) => laid))
                .find(({ opener, name }) => opener.startsWith(`deckit://${JOINS}.mod`) && /^deckit-window-/.test(name))
                ?.rect ?? null;
        await pressItem(JOINS);
        const viewUnder = await until(async () => {
            const [view, now, at] = [await itemView(), await capsuleNow(), await itemAt(JOINS)];
            const right = at ? at.x + at.width : now.bar && now.joined && now.bar.x + now.joined.x + now.joined.width;
            return view && near(view, { x: right - 320, y: 60, width: 320, height: 200 }) && view;
        }, 6000);
        check(
            'a press on an item runs its command, and its mod stands a view under the item',
            viewUnder && (await mark(joinsPage, 'ran')) === '1',
            JSON.stringify({ view: await itemView(), now: await capsuleNow(), ran: await mark(joinsPage, 'ran') })
        );
        await pressItem(JOINS);
        const viewAway = await until(async () => !(await itemView()) && (await mark(joinsPage, 'ran')) === '2', 6000);
        check(
            'a second press on the item puts its view away',
            viewAway,
            JSON.stringify({ view: await itemView(), ran: await mark(joinsPage, 'ran') })
        );
        // The switcher, an overlay window that holds the keyboard, stays open as an item is set anew to what it is:
        // the capsule and its anchors are as they were, so the shell is told nothing and lays nothing again. On the
        // native host the chord is the local seat's keys and the list is read as a seat reads it.
        await show('editor');
        if (host === 'swift') await desktopKey(' ', 'Space', ALT);
        else await (await windowOf('editor'))?.key(' ', 'Space', ALT, 32);
        const switcherOver =
            host === 'swift' ? null : await until(async () => overlayOf(await page('deckit://switcher.mod')), 5000);
        const switcherRows = async () =>
            host === 'swift'
                ? ((await local.switcherRead())?.rows.length ?? 0)
                : switcherOver?.evaluate(`document.querySelectorAll('.switcher-row, .switcher-cell').length`);
        const switcherListed = await until(async () => (await switcherRows()) > 0, 5000);
        await setItem({ name: 'Star', icon: 'star', command: 'show', count: 120, tone: 'attention' });
        const setAsItIs = await until(async () => (await mark(joinsPage, 'set')) === 'set', 4000);
        await sleep(1000);
        const switcherStays = (await switcherRows()) > 0;
        check(
            'an item set anew to what it is leaves the switcher open',
            switcherListed && setAsItIs && switcherStays,
            JSON.stringify({ switcherListed, setAsItIs, rows: await switcherRows() })
        );
        if (host === 'swift') await local.switcherAway();
        else if (await switcherRows()) await switcherOver?.key('Escape', 'Escape', 0, 27);
        await until(async () => (await switcherRows()) === 0, 3000);
        await show(PROBE);
        await setItem(null);
        const itemGone = await until(async () => {
            const now = await capsuleNow();
            return !now.joined && besideClock(now)?.room === besideClock(unjoined)?.room && now;
        }, 4000);
        check(
            'an item its mod removes goes, and the capsule narrows to what is left',
            itemGone && (await mark(joinsPage, 'set')) === 'removed',
            JSON.stringify({ now: await capsuleNow(), set: await mark(joinsPage, 'set') })
        );
        {
            // A press on the Notifications item runs its command, which stands the notification center under the item,
            // their right edges in line, 8 under the bar, as high as the record's two rows, and it takes the keyboard.
            // On the native host Notifications is a native mod, with no page: a seat reads its views, panel windows of
            // the mod's in its reading of the desktop, presses the item in the bar's panel window, and sends its keys
            // to the view that has its keyboard, whose line says `[key <seats>]`. The seat that presses is the one that
            // reads; the toasts are read by a seat of their own.
            let reader = host === 'swift' ? await sitting(home, 'notifications-reader', 'Notifications Reader') : null;
            const rectOf = (line) => {
                const [, x, y, width, height] = / at (-?\d+),(-?\d+) (\d+)x(\d+)/.exec(line ?? '') ?? [];
                return x === undefined ? null : { x: +x, y: +y, width: +width, height: +height };
            };
            const desktopRead = () => reader.as('read', 'desktop').split('\n');
            const you = (lines) => lines.find((line) => /^seat .*\(you\)$/.test(line)) ?? '';
            const seatKey = (lines) => /\bkey (w\d+)/.exec(you(lines))?.[1] ?? null;
            // A panel window of a mod's, its edge after the mod where it has one.
            const panelOf = (lines, mod) => {
                const line = lines.find((each) => new RegExp(`^panel w\\d+ .* ${mod}(?: \\S+)? at `).test(each));
                return line ? { id: line.split(' ')[1], rect: rectOf(line), line } : null;
            };
            // The lines of a window's reading, `{ role, name, states, ref }` each.
            const elementsOf = (id) => seatLines(reader.as('read', 'window', id));
            const viewSeen = () => {
                const lines = desktopRead();
                const view = panelOf(lines, 'notifications');
                const keyed = /\[key ([^\],]*)/.exec(view?.line ?? '')?.[1].split(' ') ?? [];
                return view && { id: view.id, rect: view.rect, responder: keyed.includes(you(lines).split(' ')[1]) };
            };
            // The ref of the Notifications item where the seat reads the bar.
            const bellRef = () => {
                const bar = panelOf(desktopRead(), 'status-bar');
                return (
                    (bar &&
                        elementsOf(bar.id).find(({ role, name }) => role === 'button' && /^Notifications\b/.test(name))
                            ?.ref) ??
                    null
                );
            };
            const centerNow = async () =>
                reader
                    ? viewSeen()
                    : ((await laidNow())
                          .flatMap(({ stages }) => stages.flatMap(({ pages: laid }) => laid))
                          .find(
                              ({ opener, name }) =>
                                  opener.startsWith('deckit://notifications.mod') && /^deckit-window-/.test(name)
                          ) ?? null);
            const centerPage = async () => {
                for (const each of await pages('about:blank'))
                    if (await each.evaluate(`!!document.querySelector('.notifications-head')`)) return each;
                return null;
            };
            const bell = async () => (await capsuleNow()).items.find(({ id }) => id === 'notifications') ?? null;
            const seatRows = () => {
                const view = viewSeen();
                const options = view ? elementsOf(view.id).filter(({ role }) => role === 'option') : null;
                return (
                    options && {
                        titles: options.map(({ name }) => name.split(', ')[0]),
                        active: options.findIndex(({ states }) => /\[[^\]]*\bselected\b/.test(states)),
                        high: options.reduce(
                            (sum, { ref }) =>
                                sum + (rectOf(reader.as('read', 'node', ref).split('\n')[0])?.height ?? 0),
                            0
                        ),
                    }
                );
            };
            // A key to the center: the seat's to its key window on the native host.
            const centerKey = async (code, modifiers, keyCode) =>
                reader
                    ? reader.as('key', modifiers === META ? `Meta+${code}` : code)
                    : (await centerPage())?.key(code, code, modifiers, keyCode);
            const pressBell = async () => (reader ? reader.as('press', bellRef()) : pressItem('notifications'));
            const rowsNow = async () =>
                reader
                    ? seatRows()
                    : (await centerPage())?.evaluate(`(() => ({
                titles: [...document.querySelectorAll('.notifications-rows .notifications-title')].map((node) => node.textContent),
                active: [...document.querySelectorAll('.notifications-rows .notifications-item')].findIndex((node) => node.hasAttribute('data-active')),
                high: [...document.querySelectorAll('.notifications-rows .notifications-item')].reduce((sum, node) => sum + node.getBoundingClientRect().height, 0),
                empty: document.querySelector('.deckit-empty')?.textContent ?? null,
            }))()`);
            const bellAt = await bell();
            await pressBell();
            const centerOpened = await until(async () => {
                const [now, bar, rows] = [await centerNow(), (await capsuleNow()).bar, await rowsNow()];
                const right = bar && bellAt && bar.x + bellAt.x + bellAt.width;
                const top = 60;
                const high = rows && 4 + 32 + 4 + rows.high + 4 + 4;
                const under = now &&
                    right &&
                    rows?.titles.length === 2 && { x: right - 360, y: top, width: 360, height: high };
                // A height a seat reads is whole: each row's is rounded.
                const close = near(now?.rect, under, reader ? 2 : 1);
                return under && close && now.responder && { rect: now.rect, under, rows };
            }, 6000);
            check(
                'a press on the Notifications item stands the center under it, as high as its rows, with the keyboard',
                centerOpened &&
                    centerOpened.rows.titles.join() === NOTED.map(([, title]) => title).join() &&
                    bellAt?.name === 'Notifications, 2',
                JSON.stringify({
                    centerOpened,
                    center: await centerNow(),
                    rows: await rowsNow(),
                    bellAt,
                    bar: (await capsuleNow()).bar,
                })
            );
            // Its keys: the arrows move along the rows from the first, Command-Delete removes the row they are on,
            // and Return runs the row's command on its sender and takes it away; the item counts what is left.
            await centerKey('ArrowDown', 0, 40);
            const onFirst = await until(async () => (await rowsNow())?.active === 0, 3000);
            await centerKey('ArrowDown', 0, 40);
            const moved = onFirst && (await until(async () => (await rowsNow())?.active === 1, 3000));
            await centerKey('Backspace', META, 8);
            const removed = await until(
                async () =>
                    (await rowsNow())?.titles.join() === NOTED[0][1] && (await bell())?.name === 'Notifications, 1',
                4000
            );
            const lower = await until(async () => {
                const [now, rows] = [await centerNow(), await rowsNow()];
                return now && rows && Math.abs(now.rect.height - (4 + 32 + 4 + rows.high + 4)) <= (reader ? 2 : 1);
            }, 4000);
            check(
                'in the center the arrows move along the rows and Command-Delete removes one: the view is as high as what is left',
                moved && removed && lower,
                JSON.stringify({
                    moved,
                    removed,
                    lower,
                    center: await centerNow(),
                    rows: await rowsNow(),
                    bell: await bell(),
                })
            );
            await centerKey('Enter', 0, 13);
            const ranNoted = await until(async () => (await mark(joinsPage, 'noted')) === 'pressed', 6000);
            const emptied = await until(
                async () => (await rowsNow())?.titles.length === 0 && (await bell())?.name === 'Notifications',
                4000
            );
            check(
                "Return runs the row's command on its sender and takes it away: the record is empty and the item has no count",
                ranNoted && emptied,
                JSON.stringify({ noted: await mark(joinsPage, 'noted'), rows: await rowsNow(), bell: await bell() })
            );
            // A second press on the item puts it away; Escape does, and a press on a normal window, by the shell's
            // rule.
            await pressBell();
            const centerAway = await until(async () => !(await centerNow()), 4000);
            await pressBell();
            const centerAgain = await until(async () => (await centerNow())?.responder, 4000);
            await centerKey('Escape', 0, 27);
            const escaped = await until(async () => !(await centerNow()), 4000);
            await pressBell();
            const centerThird = await until(async () => (await centerNow())?.responder, 4000);
            // The seat presses the middle of the probe's window, a normal window, which becomes its key window.
            const probeSeen = reader && desktopRead().find((line) => /^window w\d+ .* window-probe at /.test(line));
            const probeRect = rectOf(probeSeen);
            const probeMiddle = probeRect && [probeRect.x + probeRect.width / 2, probeRect.y + probeRect.height / 2];
            if (reader) reader.as('press', probeMiddle?.map(Math.round).join(','));
            else await probeWindow.press('#drop');
            const taken = await until(
                async () =>
                    !(await centerNow()) &&
                    (reader
                        ? seatKey(desktopRead()) === probeSeen?.split(' ')[1]
                        : (await keyMod()) === 'window-probe'),
                4000
            );
            check(
                'a second press on the item puts the center away, and so do Escape and a press on a normal window',
                centerAway && centerAgain && escaped && centerThird && taken,
                JSON.stringify({ centerAway, centerAgain, escaped, centerThird, taken, key: await keyMod() })
            );
            await reader?.leaves();
            // The clock says the time: a press on it runs nothing.
            const clockTakes = (await itemNow('clock'))?.disabled;
            check('the clock takes no press', clockTakes === true, JSON.stringify({ clockTakes }));
            // Spaces: the map's last cell adds a space, a press on its miniature goes there, which puts the map away and
            // has the item name it, and the shell's key goes back to the first.
            const spacesSays = async () => (await itemNow('spaces'))?.name;
            // On the native host a seat reads the map, a panel window of the mod's in its reading of the desktop: an
            // `option` a cell, named by its space or "Add Space".
            const spacesSeat = host === 'swift' ? await sitting(home, 'spaces-reader', 'Spaces Reader') : null;
            const spacesWindow = async () =>
                /^panel (w\d+) .* spaces at /m.exec(spacesSeat.as('read', 'desktop'))?.[1] ?? null;
            const named = (id, role) =>
                spacesSeat
                    .as('read', 'window', id)
                    .split('\n')
                    .map((line) => line.trim().match(new RegExp(`^${role} "((?:[^"\\\\]|\\\\.)*)".*? (\\S+)$`)))
                    .filter(Boolean)
                    .map(([, name, ref]) => ({ name, ref }));
            const options = async () => {
                const id = await spacesWindow();
                return id ? named(id, 'option') : [];
            };
            // The seat that reads the map is the one that opens it, by a press on the item in the bar's panel window.
            const pressBar = (item) => {
                const bar = /^panel (w\d+) .*\bstatus-bar\b/m.exec(spacesSeat.as('read', 'desktop'))?.[1];
                const button = bar && named(bar, 'button').find(({ name }) => new RegExp(`^${item}\\b`).test(name));
                return spacesSeat.as('press', button?.ref);
            };
            const pressSpaces = () => pressBar('Spaces');
            // The item names the space of the seat the host window shows, so the reader is that seat while it reads:
            // the local seat follows it, and stops, by a press on the reader's row of the Seats view, as a person
            // follows a seat. Answers whether the row says it is followed after.
            const follows = async (following) => {
                const row = async () => {
                    const id = /^panel (w\d+) .* seats at /m.exec(spacesSeat.as('read', 'desktop'))?.[1];
                    return id && named(id, 'button').find(({ name }) => /^Spaces Reader\b/.test(name));
                };
                if (!(await row())) pressBar('Seats');
                spacesSeat.as('press', (await until(row, 3000))?.ref);
                return until(async () => /\bfollowing\b/.test((await row())?.name ?? '') === following, 3000);
            };
            const mapNow = async () =>
                spacesSeat
                    ? !!(await spacesWindow())
                    : ((await desktopLaid())?.pages || []).some(
                          ({ opener, name }) => opener.startsWith('deckit://spaces.mod') && /^deckit-window-/.test(name)
                      );
            const mapPage = async () => {
                for (const each of await pages('about:blank'))
                    if (await each.evaluate(`!!document.querySelector('.spaces-add')`)) return each;
                return null;
            };
            const followed = spacesSeat ? await follows(true) : true;
            const first = await spacesSays();
            if (spacesSeat) pressSpaces();
            else await pressItem('spaces');
            const mapShown = await until(mapNow, 4000);
            // A seat's secondary press on a space opens its menu, drawn in the map's overlay, and its Escape, to the
            // map the press made its key window, closes it.
            if (spacesSeat) {
                const id = await spacesWindow();
                const space = (await options()).find(({ name }) => name !== 'Add Space');
                const readMap = () => (id ? spacesSeat.as('read', 'window', id) : '');
                const pressed = spacesSeat.as('press', space?.ref, '--button', '2');
                const opened = await until(() => inOverlay(readMap(), /\bmenuitem\b.*"Rename"/), 3000);
                const read = readMap()
                    .split('\n')
                    .filter((line) => /\b(document|menu|menuitem)\b/.test(line));
                spacesSeat.as('key', 'Escape');
                const closed = await until(() => !/\bmenuitem\b/.test(readMap()), 3000);
                check(
                    "a seat's secondary press on a space of the map opens its menu, read in the map's overlay",
                    !!opened && !!closed,
                    JSON.stringify({ space, pressed, closed, read })
                );
            }
            let added;
            if (spacesSeat) {
                const before = (await options()).map(({ name }) => name);
                spacesSeat.as('press', (await options()).find(({ name }) => name === 'Add Space')?.ref);
                const cell = await until(
                    async () => (await options()).find(({ name }) => !before.includes(name)),
                    3000
                );
                added = cell?.name;
                spacesSeat.as('press', cell?.ref);
            } else {
                const map = await mapPage();
                await map?.press('.spaces-add');
                added = await until(
                    () =>
                        map?.evaluate(
                            `document.querySelector('.spaces-cell[data-space]:not([data-here])')?.textContent`
                        ),
                    3000
                );
                await map?.press('.spaces-cell[data-space]:not([data-here])');
            }
            const went = await until(
                async () => !(await mapNow()) && (await spacesSays()) === `Spaces, ${added}`,
                3000
            );
            // A seat's key reaches only its key window, which the reader has none of: it goes back by the map.
            if (spacesSeat) {
                pressSpaces();
                const cell = await until(
                    async () => (await options()).find(({ name }) => `Spaces, ${name}` === first),
                    3000
                );
                spacesSeat.as('press', cell?.ref);
            } else await desktopKey('ArrowLeft', 'ArrowLeft', CTRL);
            const back = await until(async () => (await spacesSays()) === first, 3000);
            const unfollowed = spacesSeat ? await follows(false) : true;
            await spacesSeat?.leaves();
            check(
                'the map of spaces adds one, a press on its miniature goes there and the item names it, the key comes back',
                followed && mapShown && added && went && back && unfollowed,
                JSON.stringify({
                    followed,
                    first,
                    mapShown,
                    added,
                    went,
                    back,
                    unfollowed,
                    now: await spacesSays(),
                    map: await mapNow(),
                })
            );
            // A post of the joining mod's stands as a toast at the top right of the stage, 8 inside its right side and
            // 8 under the bar, 360 wide, in a view that takes no keyboard, while the app is not in front; the item
            // counts it. A press on it runs the command it names on its sender and takes it away, its view with it.
            // Nothing is posted where the run would raise a notification of the system's.
            const quiet = (await systemNotifications()) === false;
            check("a run raises none of the system's notifications", quiet, JSON.stringify({ quiet }));
            if (quiet) {
                reader = host === 'swift' ? await sitting(home, 'toasts-reader', 'Toasts Reader') : null;
                // The toasts a seat reads, an `alert` each in the mod's view, named by its title and body.
                const alerts = () => {
                    const view = viewSeen();
                    return view ? elementsOf(view.id).filter(({ role }) => role === 'alert') : [];
                };
                const toastsPage = async () => {
                    for (const each of await pages('about:blank'))
                        if (
                            await each.evaluate(`!!document.querySelector('.notifications-toasts .notifications-item')`)
                        )
                            return each;
                    return null;
                };
                const keyBefore = await keyMod();
                await joinsPage?.evaluate(
                    `delete document.documentElement.dataset.posted; document.dispatchEvent(new CustomEvent('test-post', { detail: ${JSON.stringify(TOAST)} }))`
                );
                const toastStood = await until(async () => {
                    const [now, toast] = [await centerNow(), reader ? alerts()[0] : await toastsPage()];
                    // The stage a seat reads is its desktop, `desktop <width>x<height>` the reading's first line.
                    const wide = reader
                        ? Number(/^desktop (\d+)x/.exec(desktopRead()[0])?.[1])
                        : (await desktopLaid())?.rect.width;
                    const right = wide && wide - 8;
                    const top = 60;
                    return (
                        now &&
                        toast &&
                        right &&
                        Math.abs(now.rect.x + now.rect.width - right) <= 1 &&
                        Math.abs(now.rect.y - top) <= 1 &&
                        now.rect.width === 360 &&
                        !now.responder && { rect: now.rect, right }
                    );
                }, 8000);
                const counted = await until(async () => /^Notifications, 1\b/.test((await bell())?.name ?? ''), 4000);
                const toastSays = reader
                    ? (alerts()[0]?.name.split(', ')[0] ?? null)
                    : await (
                          await toastsPage()
                      )?.evaluate(
                          `document.querySelector('.notifications-item .notifications-title')?.textContent ?? null`
                      );
                check(
                    'a post stands as a toast at the top right of the stage, in a view that takes no keyboard, and the item counts it',
                    toastStood && counted && toastSays === TOAST.title && (await keyMod()) === keyBefore,
                    JSON.stringify({
                        toastStood,
                        counted,
                        toastSays,
                        posted: await mark(joinsPage, 'posted'),
                        bell: await bell(),
                        view: await centerNow(),
                        key: [keyBefore, await keyMod()],
                    })
                );
                if (reader) reader.as('press', alerts()[0]?.ref);
                else await (await toastsPage())?.press('.notifications-item .notifications-title');
                const toastRan = await until(async () => (await mark(joinsPage, 'noted')) === TOAST.args.word, 6000);
                const toastGone = await until(
                    async () => !(await centerNow()) && (await bell())?.name === 'Notifications',
                    6000
                );
                check(
                    'a press on a toast runs its command on its sender and takes it away: its view closes and the item has no count',
                    toastRan && toastGone && (await keyMod()) === keyBefore,
                    JSON.stringify({
                        noted: await mark(joinsPage, 'noted'),
                        view: await centerNow(),
                        bell: await bell(),
                        key: [keyBefore, await keyMod()],
                    })
                );
            }
            await reader?.leaves();
        }
        await show('window-probe');

        // A folder and a file dragged in from outside the app and dropped on the probe's destination: it hears the drag
        // come and go, then the files by their paths at the point they landed.
        const droppedFiles = [path.join(home, '..', NEXT_CHILD), path.join(home, '..', NEXT_CHILD, 'main.js')].map(
            (file) => fs.realpathSync(file)
        );
        const probeId = (await windowsNow()).find(({ mod }) => mod === 'window-probe')?.content;
        const zone = await probeWindow.evaluate(
            `(() => { const box = document.getElementById('drop').getBoundingClientRect(); return { x: box.left + 10, y: box.top + 10 }; })()`
        );
        await drop(probeId, { files: droppedFiles, ...zone });
        const droppedAt = await until(
            async () => (await probe.evaluate('document.documentElement.dataset.dropped')) || false,
            4000
        );
        check(
            'files dropped from outside the app reach a drop destination by their paths',
            (() => {
                const { paths, at } = JSON.parse(droppedAt || '{}');
                // The point lands on a whole pixel of the window, the zone's corner wherever its layout puts it.
                const near = (value) => Math.abs(value - 10) < 1;
                return JSON.stringify(paths) === JSON.stringify(droppedFiles) && near(at?.x) && near(at?.y);
            })(),
            droppedAt
        );
        const targeted = await probe.evaluate('document.documentElement.dataset.targeted');
        check('a drop destination hears a drag of files come over it and go', targeted === 'on off ', targeted);

        // A mod with a band in the bar tells an anchor in it for itself, and its view stands under that anchor: their
        // right edges in line, 8 under the bar, its corners 12 round. The view moves as the anchor is told elsewhere,
        // goes as it is dropped and comes back as it is told again, and the mod is refused a view under an anchor its
        // band gives another mod.
        const barAlone = await capsuleNow();
        await probe.evaluate(
            `delete document.documentElement.dataset.loaded; document.dispatchEvent(new CustomEvent('test-load', { detail: ['${ANCHORS}'] }))`
        );
        const anchorPage = await until(() => page(`deckit://${ANCHORS}.mod`), 8000);
        const anchoredNow = async () => {
            const laid = (await desktopLaid())?.pages || [];
            const found = { band: null, view: null, others: 0 };
            for (const { id, opener, name, rect, clips } of laid) {
                if (!opener.startsWith(`deckit://${ANCHORS}.mod`) || !/^deckit-window-/.test(name)) continue;
                const text = await (await pageById(id))?.evaluate('document.body.textContent');
                if (text === 'Band') found.band = rect;
                else if (text === 'View') found.view = { ...rect, radius: clips.at(-1)?.radius ?? 0 };
                else found.others += 1;
            }
            return found;
        };
        const anchorTold = async () => JSON.parse((await mark(anchorPage, 'anchor')) || 'null');
        const tellAnchor = (rect) =>
            anchorPage?.evaluate(
                `document.dispatchEvent(new CustomEvent('test-anchor', { detail: ${JSON.stringify(rect)} }))`
            );
        const underOf = (band, anchor) =>
            band &&
            anchor && {
                x: Math.max(8, Math.min(band.x + anchor.x + anchor.width - 320, screenWidth - 328)),
                y: 60,
                width: 320,
                height: 200,
            };
        const standsUnder = (anchor, ms = 6000) =>
            until(async () => {
                const now = await anchoredNow();
                return near(now.view, underOf(now.band, anchor)) && now;
            }, ms);
        const first = await until(anchorTold, 6000);
        const stood = await standsUnder(first);
        check(
            'a view stands under the anchor its mod told in its band, their right edges in line, its corners round',
            stood && stood.view.radius === 12 && (await mark(anchorPage, 'told')) === 'didAppear,',
            JSON.stringify({ first, now: await anchoredNow(), told: await mark(anchorPage, 'told') })
        );
        await desktopShot('anchored-view', {
            crop: stood && { x: stood.view.x - 40, y: 0, width: stood.view.width + 80, height: 300 },
        });
        const shifted = first && { ...first, x: first.x - 60 };
        await tellAnchor(shifted);
        const followed = await standsUnder(shifted);
        check(
            'a view under an anchor moves as the anchor does',
            followed && stood && followed.view.x - followed.band.x === stood.view.x - stood.band.x - 60,
            JSON.stringify({ shifted, stood, now: await anchoredNow() })
        );
        await tellAnchor(null);
        const went = await until(async () => {
            const now = await anchoredNow();
            return now.band && !now.view && (await mark(anchorPage, 'told')) === 'didAppear,didDisappear,';
        }, 6000);
        check(
            'a view under an anchor goes as the anchor goes, its band left standing',
            went,
            JSON.stringify({ now: await anchoredNow(), told: await mark(anchorPage, 'told') })
        );
        await tellAnchor(first);
        const returned = await standsUnder(first);
        check(
            'a view under an anchor comes back as the anchor returns',
            returned && (await mark(anchorPage, 'told')) === 'didAppear,didDisappear,didAppear,',
            JSON.stringify({ first, now: await anchoredNow(), told: await mark(anchorPage, 'told') })
        );
        await anchorPage?.evaluate(`document.dispatchEvent(new CustomEvent('test-foreign'))`);
        const foreign = await until(async () => await mark(anchorPage, 'foreign'), 4000);
        check(
            'a mod is refused a view under an anchor given to another mod',
            foreign === 'NOT_PERMITTED' && (await anchoredNow()).others === 0,
            JSON.stringify({ foreign, now: await anchoredNow() })
        );
        await anchorPage?.evaluate(`document.dispatchEvent(new CustomEvent('test-close'))`);
        const barAgain = await until(async () => {
            const { band, view } = await anchoredNow();
            const now = await capsuleNow();
            return !band && !view && sameBesideClock(now, barAlone) && now;
        }, 6000);
        check(
            'a band and the view under its anchor close, and the status bar stands as before',
            barAgain,
            JSON.stringify({ barAlone, now: await capsuleNow(), anchored: await anchoredNow() })
        );
        await show('region-parent');
        const relaid = await until(async () => {
            const fresh = await page('deckit://region-child.mod');
            return (await fresh?.evaluate(seen)) === (await (await windowOf('region-parent'))?.evaluate(slot));
        }, 4000);
        check('the desktop lays the new page in its region', relaid, `${await keyMod()} key`);

        if (endDesktop) {
            // The desktop's page is loaded again once its renderer crashes, and what its console says as an error is
            // logged under its name.
            // The desktop's document, by when it began.
            const desktopNow = async () => {
                const origin = await (await page('deckit://desktop'))?.evaluate('String(performance.timeOrigin)');
                return typeof origin === 'string' ? origin : null;
            };
            const crashed = await desktopNow();
            await endDesktop();
            const reloaded = await until(async () => {
                const now = await desktopNow();
                return typeof now === 'string' && now !== crashed;
            }, 8000);
            check("a crashed desktop's page is loaded again", reloaded, crashed);
            // Its backdrop and each window's frame and buttons are opened again, once: the crashed page's are closed.
            const surfacesOpen = async () => {
                const names = [];
                for (const surface of await pages('about:blank')) names.push(await surface.evaluate('window.name'));
                return names.filter((name) => /^(backdrop|frame-\d+|buttons-\d+)$/.test(name));
            };
            const once = async () => {
                const names = await surfacesOpen();
                const windows = (await windowsNow()).length;
                return (
                    windows > 3 &&
                    new Set(names).size === names.length &&
                    names.includes('backdrop') &&
                    names.filter((name) => name.startsWith('frame-')).length === windows
                );
            };
            check(
                "a crashed desktop's page opens its backdrop and each window's frame and buttons again, once",
                await until(once, 4000),
                JSON.stringify(await surfacesOpen())
            );
            // Under and over the windows: the backdrop under them, the desktop's page over them.
            const surfacesLaid = async () => {
                const names = namesOf(await stackNow());
                const first = names.findIndex((name) => /^frame-/.test(name));
                const desktopAt = names.findIndex((name) => name.startsWith('deckit://desktop'));
                return (
                    first > 0 &&
                    names.indexOf('backdrop') < first &&
                    desktopAt > names.findLastIndex((name) => /^buttons-/.test(name))
                );
            };
            check(
                "a crashed desktop's page lays its backdrop under the windows and itself over them",
                await until(surfacesLaid, 4000),
                JSON.stringify(namesOf(await stackNow()))
            );
            // Loaded again from main, as a host app may: the new document lays its surfaces as the first did, drawn anew.
            const backdropDrawn = async () => {
                for (const surface of await pages('about:blank'))
                    if ((await surface.evaluate('window.name')) === 'backdrop')
                        return surface.evaluate('document.head.children.length + ":" + document.body.innerHTML.length');
            };
            const drawnBefore = await backdropDrawn();
            const beforeReload = await desktopNow();
            await (await page('deckit://desktop'))?.reload();
            const reloadedAgain = await until(async () => {
                const now = await desktopNow();
                return typeof now === 'string' && now !== beforeReload;
            }, 8000);
            check("a desktop's page loaded again from main is a new document", reloadedAgain, beforeReload);
            check(
                "a desktop's page loaded again lays its backdrop and the windows' frames again",
                (await until(surfacesLaid, 4000)) && (await until(once, 4000)),
                JSON.stringify(namesOf(await stackNow()))
            );
            const drawnAgain = await until(async () => (await backdropDrawn()) === drawnBefore, 3000);
            check(
                "a desktop's page loaded again draws its backdrop once, as before",
                drawnAgain,
                `${drawnBefore} -> ${await backdropDrawn()}`
            );
            await (await page('deckit://desktop'))?.evaluate(`console.error('desktop-probe')`, 'deckit');
            const named = await until(() => /desktop: desktop-probe/.test(logged()), 3000);
            check("a shell page's console errors are logged under its name", named, '');
        } else console.log("[test] left out: the desktop's page (the client ends no desktop page)");
        check('the log says which deckit runs', /deckit \d+\.\d+\.\d+ \(sources [0-9a-f]+\)/.test(logged()), '');
        if (endCore) check('the log says its core started', /core: started, pid \d+/.test(logged()), '');
        else console.log('[test] left out: the core started in the log (the client ends no core)');
    } catch (error) {
        check('scenario ran', false, error.stack);
    }
    await leaves();
    check('no page threw', !thrown.length, thrown.slice(0, 3).join(' | '));
}

// The scenario's areas in the order they run, each under the name its checks carry before a colon, where they carry
// one: what it checks, and the areas it cannot run without, which run before it. An area needs no other area's checks
// to have run beyond those. `reading` holds the Editor to what the walk left open in it, as the seats `outside` sat
// read it.
const AREAS = [
    { name: 'desktop', says: 'the desktop and the shipped apps, as a person walks through them from the start' },
    { name: 'input', says: "a seat's input, put into the pages of two windows" },
    { name: 'outside', says: 'a party attached from outside, and the seats that sit beside the local one' },
    { name: 'reading', says: 'what a seat reads of the desktop it sits at', needs: ['desktop', 'outside'] },
    { name: 'read', says: 'what a page answers of itself, its outline, its nodes and its pictures' },
    { name: 'kit', says: "the kit's parts, and the mods built of them, as a page's reader answers them" },
    { name: 'core', says: 'the core, and the app once its core ended' },
];

// The areas that run for those `named`, each with the areas it needs, in the scenario's order: all for none named.
function areasFor(named = []) {
    const wanted = new Set(named);
    for (const { name, needs = [] } of AREAS) if (wanted.has(name)) for (const need of needs) wanted.add(need);
    return AREAS.map(({ name }) => name).filter((name) => !named.length || wanted.has(name));
}

// Runs the areas `named`, with those they need, on the app as it just started: all of them for none named.
// `endCore()`, where the client offers it, kills the app's core, as a crash would; `told(check)`, where given, hears
// each check as it is made. Answers the checks, `{ name, ok, detail }` each.
async function run(app, named = []) {
    const { page, pageById, compose, endCore, logged, home, evaluateBody, materials, systemNotifications, told } = app;
    const chosen = areasFor(named);
    const runs = (name) => chosen.includes(name);
    const report = [];
    const check = (name, ok, detail = '') => {
        const made = { name, ok: !!ok, detail: String(detail ?? '') };
        report.push(made);
        told?.(made);
    };
    const local = seat(app);
    const { laidNow, desktopLaid, pageAt, windowsNow, keyMod, windowOf, show, open, desktopShot } = local;
    await sleep(9000);
    // The windows the seats sit at: one whose content is its only page, the region parent's, and the Editor's last, the
    // local seat's key window where it has none or the region parent's, which a seat from outside is to press. A seat
    // that sits sees the windows in the order they opened, so the region parent's opens after every window the walk
    // left: opened from the Mods mod, or, where it stands, closed and opened again.
    const windowsStand = async () => {
        for (const id of ['settings', 'mods']) await open(id);
        const parent = await windowOf('region-parent');
        if (!parent) await local.openFromMods('region-parent');
        else {
            await parent.key('w', 'KeyW', META, 87);
            await until(async () => !(await windowOf('region-parent')), 3000);
            await show('region-parent');
        }
        await until(async () => !!(await windowOf('region-parent')), 8000);
        await open('editor');
        if ([null, 'region-parent'].includes(await keyMod())) await show('editor');
    };

    // The page of the mod that tells anchors, launched through the window probe where it does not run yet, the probe
    // opened from the Mods mod first where it does not either.
    const anchors = async () => {
        const address = `deckit://${ANCHORS}.mod`;
        const running = await page(address);
        if (running) return running;
        if (!(await page(`deckit://${PROBE}.mod`))) await local.openFromMods(PROBE);
        const probe = await until(() => page(`deckit://${PROBE}.mod`), 8000);
        await probe?.evaluate(
            `delete document.documentElement.dataset.loaded; document.dispatchEvent(new CustomEvent('test-load', { detail: ['${ANCHORS}'] }))`
        );
        return until(() => page(address), 8000);
    };

    if (runs('desktop')) await walk({ ...app, check, local });

    if (runs('input'))
        try {
            await INPUT.run({
                check,
                putInput: app.putInput,
                pageAt: app.pageAt,
                mouse: app.mouse,
                mouseAt: app.mouseAt,
                inputTold: app.inputTold,
                laidNow,
                desktopLaid,
                windowsNow,
                open,
            });
        } catch (error) {
            check("input: a seat's input was put", false, error.stack);
        }

    if (runs('outside'))
        try {
            const { asksNow, pressAt, answer, allowed } = local;
            await windowsStand();
            await OUTSIDE.run({
                check,
                home,
                logged,
                systemNotifications,
                evaluateBody,
                windowsNow,
                desktopLaid,
                idleTime: IDLE_TIME,
                asksNow,
                pressAt,
                pageAt,
                desktopShot,
                answer,
                allowed,
                seatsView: local.seatsView,
                laidOf: local.laidOf,
                pressIn: local.pressIn,
                reads: runs('reading'),
                anchors,
                bar: runs('desktop')
                    ? {
                          ...statusBar({ pages: app.pages, desktopLaid }),
                          joins: () => page(`deckit://${JOINS}.mod`),
                          frame: () => page('deckit://status-bar.mod'),
                          overlay: async () => app.overlayOf(await page('deckit://status-bar.mod')),
                      }
                    : null,
            });
        } catch (error) {
            check('outside: a party attached', false, error.stack);
        }

    if (runs('read'))
        try {
            await READ.run({
                check,
                targets: app.targets,
                putInput: app.putInput,
                evaluateBody,
                capture: app.capture,
                open,
            });
        } catch (error) {
            check('read: a page was read', false, error.stack);
        }

    if (runs('kit'))
        try {
            await KIT.run({ check, evaluateBody, materials, open, page, show });
        } catch (error) {
            check("kit: the kit's parts were read", false, error.stack);
        }

    if (runs('kit'))
        try {
            await VIEWS.run({ check, evaluateBody, open, show, desktopLaid, pressIn: local.seatsView.pressIn });
        } catch (error) {
            check('views: the mods and the views were read', false, error.stack);
        }

    // A core that ends is not started again: what it ended of is told, asking for the app to be restarted.
    if (runs('core') && !endCore) console.log('[test] left out: the core ending (the client ends no core)');
    else if (runs('core'))
        try {
            endCore();
            const told = await until(() => /deckit's core ended \(.+\): restart the app/.test(logged()), 5000);
            check('a core that ends asks for the app to be restarted', told, '');
            const notice = `(() => { const down = document.querySelector('.deckit-desktop-down'); return down && !down.hidden ? down.textContent : ''; })()`;
            const asked = await until(
                async () => /needs a restart/.test((await (await page('deckit://desktop'))?.evaluate(notice)) || ''),
                3000
            );
            check("the desktop's page asks the person to restart once the core is down", asked, '');
            await (await page('deckit://desktop'))?.shot('desktop-down');
        } catch (error) {
            check('the core was ended', false, error.stack);
        }
    return report;
}

module.exports = { seed, run, areas: AREAS, areasFor };
