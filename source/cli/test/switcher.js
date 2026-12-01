// The Switcher's list (mods/switcher/src/switcher/switcher.js) over a stand-in for deckit, the shell and the list it
// draws: the actions mods declare to switcher/actions are listed under their mods beside those a run set, one with a
// command runs it through deckit/commands and one with none is read only, an action with no icon that runs leads with
// the Switcher's action glyph, and none is listed while the switcher does not own the interface; the row of apps over
// the list, as its view model (list/view-model.js) lays and picks it; and the apps gone through on Option-Tab, as their
// model (apps/model.js) picks them and as a press goes while the list is open. Exits 1 with a line for each check that
// failed.
const path = require('path');

const tick = () => new Promise((resolve) => setImmediate(resolve));

async function main() {
    const source = path.join(__dirname, '..', '..', 'deckit', 'mods', 'switcher', 'src');
    // The list as it is drawn: what it was opened with is kept.
    const opened = [];
    const model = { setNow: () => {}, mark: () => {}, say: () => {}, setResolved: () => {} };
    require.cache[path.join(source, 'list', 'list.js')] = {
        loaded: true,
        exports: { open: (_drawing, options) => (opened.push(options), { model, close: () => {} }) },
    };
    const { switcher } = require(path.join(source, 'switcher', 'switcher.js'));
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${JSON.stringify(seen)}`);
    };

    let owns = true;
    const ran = [];
    const contributions = [
        {
            mod: { id: 'a', name: 'A' },
            entry: { label: 'Show Log', keywords: ['log'], command: 'show-log', args: { lines: 10 } },
        },
        { mod: { id: 'a', name: 'A' }, entry: { label: 'Read Only' } },
        { mod: { id: 'b', name: 'B' }, entry: { hint: 'no label', command: 'show' } },
    ];
    const commands = { run: async (mod, id, args) => (ran.push([mod, id, args]), null) };
    const deckit = {
        storage: { records: { get: (_key, fallback) => fallback, set: () => {} } },
        mods: { list: async () => [{ id: 'a', mod: { id: 'a', name: 'A' } }] },
        exports: {
            contributions: async (name) => {
                if (!owns) throw Object.assign(new Error(`does not own ${name}`), { kind: 'NOT_OWNER' });
                return name === 'switcher/actions'
                    ? contributions.map(({ mod, entry }) => ({
                          mod: { name: mod.name },
                          credential: { mod: mod.id, permissions: [] },
                          entry,
                      }))
                    : [];
            },
        },
    };
    // The page's document and the shell's windows, each window opened answering one to close.
    global.document = { createElement: () => ({}) };
    const shell = {
        ui: {},
        theme: { float: { room: 32 } },
        iconOf: () => '',
        mods: {
            list: async () => [],
            recent: async () => [],
            icon: async () => '',
            open: async () => {},
            onChange: () => () => {},
        },
        windows: { open: () => ({ close: () => {} }) },
    };
    const connection = { mod: { name: 'A' }, credential: { mod: 'a', permissions: [] } };
    const given = new Map([[connection, { list: () => [{ label: 'Set', value: 1 }] }]]);
    const list = switcher(shell, deckit, given, { commands: () => commands });

    await list.show();
    const items = opened[0]?.items ?? [];
    const labels = items.map((item) => `${item.mod}:${item.label}`);
    check(
        'the declared actions are listed under their mod beside those its run set',
        labels.join() === 'a:Set,a:Show Log,a:Read Only',
        labels
    );
    check(
        'a declared action keeps the data it was declared with',
        items[1]?.keywords === 'log' && items[1]?.command === 'show-log' && items[1]?.args?.lines === 10,
        items[1]
    );
    check('a declared action with no command is read only', items[2]?.run === undefined, items[2]);
    const leads = items.map((item) => `${item.label}:${item.appIcon ? 'app' : item.actionGlyph ? 'action' : 'none'}`);
    check(
        "an action that gives no icon and runs leads with the Switcher's action glyph, not its mod's app icon",
        leads.join() === 'Set:action,Show Log:action,Read Only:none',
        leads
    );
    await items[1].run();
    await tick();
    check(
        'picking a declared action runs its command through deckit/commands',
        JSON.stringify(ran) === JSON.stringify([['a', 'show-log', { lines: 10 }]]),
        ran
    );

    list.putAway();
    owns = false;
    await list.show();
    const after = (opened[1]?.items ?? []).map((item) => item.label);
    check('no declared action is listed while the switcher does not own the interface', after.join() === 'Set', after);

    // Going through the apps (apps/model.js): the pick of each press, the row once held, and how a switch ends.
    const MODEL = require(path.join(source, 'apps', 'model.js'));
    const apps = MODEL.make();
    check('no app open begins no switch', !apps.begin([], false) && apps.state() === null, apps.state());
    check(
        'one app open begins a switch, that app the pick',
        apps.begin(['a'], false) && apps.state().at === 0 && apps.release().open === 'a',
        apps.state()
    );
    apps.begin(['a', 'b', 'c'], false);
    check('the first press picks the app after the one in front', apps.state()?.at === 1, apps.state());
    apps.step(false);
    apps.step(false);
    check('a press past the last app comes round to the first', apps.state()?.at === 0, apps.state());
    apps.step(true);
    check('a press with Shift goes back', apps.state()?.at === 2, apps.state());
    check('a press while a switch is under way begins no other', !apps.begin(['x', 'y'], false), apps.state());
    const tapped = apps.release();
    check(
        'let go before it is held, the pick opens and no row was up',
        tapped?.open === 'c' && !tapped.shown && apps.state() === null,
        tapped
    );
    apps.begin(['a', 'b', 'c'], true);
    check('the first press with Shift picks the last app', apps.state()?.at === 2, apps.state());
    const once = [apps.held(), apps.held()];
    check('held, the row comes once', once.join() === 'true,false' && apps.state().shown, once);
    apps.point(0);
    const pointed = apps.release();
    check('the app the pointer is on is the pick let go on', pointed?.open === 'a' && pointed.shown, pointed);
    apps.begin(['a', 'b'], false);
    const chosen = apps.choose(0);
    check('an app pressed in the row opens', chosen?.open === 'a' && apps.state() === null, chosen);
    apps.begin(['a', 'b'], false);
    const gaveUp = apps.cancel();
    check('given up, none opens', gaveUp?.open === null && apps.state() === null, gaveUp);
    check('with no switch under way, a release ends none', apps.release() === null, null);

    // Pressed while the list is open (apps/apps.js, `busy()`): a press let go at once, as a run from the list is,
    // opens its pick; one held past HOLD_MS brings no row and opens none as it is let go.
    const { apps: appsOf } = require(path.join(source, 'apps', 'apps.js'));
    const switched = [];
    const overlays = [];
    const under = appsOf(
        {
            ui: { addStyle: () => {} },
            theme: { float: { room: 32 } },
            mods: {
                recent: async () => ['a', 'b', 'c'],
                list: async () => [],
                open: async (id) => switched.push(id),
            },
            windows: { open: () => (overlays.push(true), { close: () => {} }) },
        },
        { busy: () => true }
    );
    under.press(false, Promise.resolve());
    await new Promise((done) => setTimeout(done, MODEL.HOLD_MS + 50));
    check('a press let go at once while the list is open opens its pick', switched.join() === 'b', switched);
    let letGo;
    under.press(false, new Promise((done) => (letGo = done)));
    await new Promise((done) => setTimeout(done, MODEL.HOLD_MS + 50));
    letGo();
    await tick();
    check(
        'a press held while the list is open brings no row and opens none',
        switched.join() === 'b' && !overlays.length,
        { switched, overlays }
    );

    // The row of apps: those open first, by when they were last in front, then the rest in the shell's order.
    const VIEW_MODEL = require(path.join(source, 'list', 'view-model.js'));
    const app = (id, name, open = false) => ({ id, name, icon: '', keywords: [], open, attention: false });
    const every = [app('c', 'Calendar', true), app('a', 'Notes', true)].concat(
        ['Editor', 'Browser', 'Finder', 'Settings', 'Mods'].map((name) => app(name.toLowerCase(), name))
    );
    const opens = [];
    const row = VIEW_MODEL.make({
        placeholder: '',
        items: [{ id: 'x', label: 'Set', keywords: '', run: () => {} }],
        now: [],
        apps: every,
        onOpen: (id) => opens.push(id),
    });
    const cellsOf = () => row.state().apps.cells.map((each) => (each.turns ? '+' : each.app.id));
    check(
        'the row shows five apps and the cell that turns it',
        cellsOf().join() === 'c,a,editor,browser,finder,+',
        cellsOf()
    );
    check(
        'with nothing typed the list holds the pick',
        row.state().apps.at === -1 && row.state().active === 0,
        row.state()
    );
    row.move(-1);
    row.across(1);
    check('Up from the list picks a cell, Right moves along the row', row.state().apps.at === 1, row.state().apps.at);
    row.confirm();
    check('Return on a cell opens its app', opens.join() === 'a', opens);
    row.chooseCell(5);
    const grid = row.state();
    check(
        'the turning cell turns the row to every app, and the list goes',
        grid.apps.grid && cellsOf().length === every.length + 1 && grid.rows.length === 0,
        cellsOf()
    );
    check('Escape turns the grid back to the row', row.back() && !row.state().apps.grid, row.state().apps);
    row.type('note');
    check(
        'typed, the apps that match come first and the first is picked',
        cellsOf().join() === 'a' && row.state().apps.at === 0 && row.state().active === -1,
        row.state().apps
    );
    row.setApps(every.map((each) => (each.id === 'a' ? { ...each, open: false } : each)));
    check('the row follows the apps as they change', row.state().apps.cells[0].app.open === false, cellsOf());

    for (const line of failed) console.error(line);
    if (failed.length) {
        console.error(`${failed.length} of ${count} switcher checks failed`);
        process.exit(1);
    }
    console.log(`ok: ${count} switcher checks`);
}

main().catch((error) => {
    console.error('[switcher] ' + (error.stack || error.message));
    process.exit(1);
});
