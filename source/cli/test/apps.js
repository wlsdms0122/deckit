// The apps (deckit-shell/shell/apps) over a stand-in for what connect answers: the list a mod with deckit.mods reads,
// the app mods that load in the mods' order, marked open, with a normal window open, and asking for the local seat's
// attention, and no bundle that does not load and no accessory; the icon of any mod; the apps open in the order the
// local seat had them in front; an app opened, launched when it does not run, its windows in front when it does, or
// its didOpen() with none open, once launched too, as the local seat, asked by the mod that opens it, the host window
// coming up only as the mod may activate; an app quit; any other mod refused INVALID_ARGUMENT; and a page that watches
// told once for each change of what the list or the recent apps answer, and not otherwise. Then `shell.mods` in a mod's page (deckit-sdk/shell/apps), each member
// a request refused as the shell's handle refuses one, and `onChange`, which hears each change told and answers its
// off. Exits 1 with a line for each check that failed. The packages are ES modules, so they are imported as such.
const path = require('path');
const { pathToFileURL } = require('url');

const url = (...parts) => pathToFileURL(path.join(__dirname, '..', '..', 'deckit', ...parts)).href;

async function main() {
    const { createApps } = await import(url('deckit-shell', 'shell', 'apps', 'main.js'));
    const CHANNEL = await import(url('deckit-sdk', 'deckit', 'channel', 'index.js'));
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${JSON.stringify(seen)}`);
    };
    const refusalOf = (promise) =>
        Promise.resolve()
            .then(() => promise)
            .then(
                () => 'fulfilled',
                (error) => `${error.stage} ${error.kind}`
            );

    const ids3 = ['a', 'b', 'c'];
    const apps = (more = {}) => ({ a: {}, b: {}, c: {}, ...more });

    // A bundle that does not load, as deckit lists it, between two that do: it has no manifest fields and no run.
    const broken = { id: 'broken', refusal: { stage: 'read', kind: 'NOT_LOADABLE', message: 'no main.js' } };
    const listing = appsOver(createApps, {
        mods: [...named(['b']), broken, ...named(['a', 'switcher', 'c'])],
        fields: { a: { keywords: ['first', 7, ''] }, b: {}, c: {}, switcher: { activationPolicy: 'accessory' } },
        icons: { a: '<svg viewBox="0 0 1 1"/>', switcher: '<svg viewBox="0 0 2 2"/>' },
        running: ['a', 'c', 'switcher'],
        windowed: ['c', 'switcher'],
        attention: ['a', 'switcher'],
    });
    listing.APPS.start();
    const listed = await listing.ask('list', {}, 'switcher');
    check(
        'the list holds the app mods that load, in the mods order, and no bundle that does not and no accessory',
        listed.map(({ id }) => id).join() === 'b,a,c',
        listed
    );
    check(
        'each app is listed with its name, icon and keywords, marked open as it has a window open, whether it runs ' +
            'or not, and asking for attention, and nothing more',
        JSON.stringify(listed) ===
            JSON.stringify([
                { id: 'b', name: 'B', icon: '', keywords: [], open: false, attention: false },
                {
                    id: 'a',
                    name: 'A',
                    icon: '<svg viewBox="0 0 1 1"/>',
                    keywords: ['first'],
                    open: false,
                    attention: true,
                },
                { id: 'c', name: 'C', icon: '', keywords: [], open: true, attention: false },
            ]),
        listed
    );
    const guarded = (name) => listing.guards[`deckit-shell:apps-${name}`];
    check(
        'a mod with deckit.mods reads and opens the apps, and any mod reads an icon',
        ['list', 'recent', 'open', 'quit', 'watch'].every((name) => guarded(name) === 'deckit.mods') &&
            guarded('icon') === CHANNEL.GUARD.MOD &&
            guarded('changed') === undefined &&
            Object.keys(listing.guards).length === 7,
        listing.guards
    );
    const iconsAsked = await Promise.all(['a', 'switcher', 'b', 'gone'].map((id) => listing.ask('icon', { id }, 'x')));
    check(
        'icon(id) answers any mod, app or not, with "" for none',
        iconsAsked.join('|') === '<svg viewBox="0 0 1 1"/>|<svg viewBox="0 0 2 2"/>||',
        iconsAsked
    );

    // `a` does not run, `b` runs with a window open, `c` runs with none.
    const opening = appsOver(createApps, {
        mods: named([...ids3, 'switcher']),
        fields: { ...apps(), switcher: { activationPolicy: 'accessory' } },
        running: ['b', 'c'],
        windowed: ['b'],
        active: ['switcher'],
    });
    opening.APPS.start();
    for (const id of ids3) await opening.ask('open', { id }, 'switcher');
    check(
        'an app opened launches as it does not run, its windows come in front as it does, or its didOpen() with none ' +
            'open, once launched too, as the local seat, asked by the mod that opens it, the host window coming up as ' +
            'it may activate',
        opening.launched.join() === 'a' &&
            opening.activated.join() === 'local:a,local:b,local:c' &&
            opening.didOpened.map(({ mod }) => mod).join() === 'a,c' &&
            opening.requests.join() === 'switcher>a,switcher>b,switcher>c' &&
            opening.shown.length === 3,
        opening
    );
    const quietly = appsOver(createApps, {
        mods: named([...ids3, 'switcher']),
        fields: { ...apps(), switcher: { activationPolicy: 'accessory' } },
        running: ['b'],
        windowed: ['b'],
    });
    quietly.APPS.start();
    await quietly.ask('open', { id: 'b' }, 'switcher');
    check(
        'an app opened by a mod that may not activate leaves the host window down',
        quietly.activated.join() === 'local:b' && quietly.shown.length === 0,
        quietly
    );
    await quietly.APPS.open('b', 's1');
    check(
        'an app opened by a seat has its windows in front for that seat',
        quietly.activated.join() === 'local:b,s1:b' && quietly.requests.join() === 'switcher>b',
        quietly
    );
    const refused = [];
    for (const name of ['open', 'quit'])
        for (const id of ['switcher', 'broken', 'gone'])
            refused.push(await refusalOf(opening.ask(name, { id }, 'switcher')));
    check(
        'a mod that is no app is refused at call, INVALID_ARGUMENT, opened or quit, and nothing launches or quits',
        refused.every((one) => one === 'call INVALID_ARGUMENT') &&
            opening.launched.join() === 'a' &&
            opening.quit.length === 0 &&
            opening.requests.length === 3,
        refused
    );
    const quitting = await opening.ask('quit', { id: 'b' }, 'switcher');
    check(
        'an app quit asks deckit to end its run, and answers nothing once it is asked',
        quitting === undefined && opening.quit.join() === 'b',
        { quitting, quit: opening.quit }
    );
    const failing = appsOver(createApps, { mods: named(ids3), fields: apps(), refusesLaunch: true });
    failing.APPS.start();
    const launchRefused = await refusalOf(failing.ask('open', { id: 'a' }, 'b'));
    check(
        'an app whose launch deckit refuses is refused as its launch is',
        launchRefused === 'launch NOT_LOADABLE',
        launchRefused
    );

    // The apps open as the local seat had them in front: `d` in front now, `b` before it, `switcher` no app, `a`
    // running with no window open, and `c` and `e` never in front, in the order they opened.
    const fronting = appsOver(createApps, {
        mods: named(['a', 'b', 'c', 'd', 'e', 'switcher']),
        fields: { ...apps(), d: {}, e: {}, switcher: { activationPolicy: 'accessory' } },
        running: ['a', 'b', 'c', 'd', 'e', 'switcher'],
        windowed: ['e', 'b', 'c', 'd', 'switcher'],
        fronts: ['switcher', 'd', 'a', 'b'],
    });
    fronting.APPS.start();
    const recent = await fronting.ask('recent', {}, 'switcher');
    check(
        'the apps open are answered the one in front first, each after as it was last in front, then those never ' +
            'in front as they opened, and no mod that is no app or has no window open, though it runs',
        recent.join() === 'd,b,e,c',
        recent
    );
    // The last window of `e` closes, its run going on, then one opens again: it comes after those that stayed open.
    fronting.windowed.splice(0, 1);
    const closedE = await fronting.ask('recent', {}, 'switcher');
    fronting.windowed.push('e');
    const again = await fronting.ask('recent', {}, 'switcher');
    check(
        'an app whose last window closes leaves the apps open, and one that opens again comes after those never in front',
        closedE.join() === 'd,b,c' && again.join() === 'd,b,c,e',
        { closedE, again }
    );

    // A page that watches, told on the channel `changed` as what the list or the recent apps answer changes.
    const watching = appsOver(createApps, {
        mods: named([...ids3, 'switcher']),
        fields: { ...apps(), switcher: { activationPolicy: 'accessory' } },
        running: ['a'],
        windowed: ['a'],
    });
    watching.APPS.start();
    const one = { mod: 'switcher' };
    const other = { mod: 'mods' };
    watching.changes();
    check('no page is told while none watches', watching.told.length === 0, watching.told);
    await watching.ask('watch', {}, one);
    await watching.ask('watch', {}, one);
    watching.changes();
    check(
        'a page that watches is not told of a change of nothing the list or the recent apps answer',
        watching.told.length === 0,
        watching.told
    );
    watching.runs.push(runOf('c'));
    watching.changes();
    check(
        'a page that watches is not told of an app that runs with no window open',
        !watching.told.length,
        watching.told
    );
    watching.windowed.push('b');
    watching.changes();
    watching.changes();
    check(
        'a page that watches, twice, is told once of an app that opens, with nothing said of it',
        JSON.stringify(watching.told) === '[["switcher",{}]]',
        watching.told
    );
    await watching.ask('watch', {}, other);
    watching.attention.push('c');
    watching.changes();
    check(
        'each page that watches is told of an app that asks for attention',
        watching.told.map(([mod]) => mod).join() === 'switcher,switcher,mods',
        watching.told
    );
    watching.icons.c = '<svg viewBox="0 0 3 3"/>';
    watching.iconsChanged();
    watching.windowed.push('switcher');
    watching.changes();
    check(
        "each page is told of an app's icon that changed, and not of a mod that is no app opening a window",
        watching.told.length === 5,
        watching.told
    );
    watching.fronts.push('b');
    watching.changes();
    check(
        'each page is told of the recent apps in another order',
        watching.told.length === 7 &&
            watching.told
                .slice(5)
                .map(([mod]) => mod)
                .join() === 'switcher,mods',
        watching.told
    );
    watching.ends(one);
    watching.fronts.unshift('a');
    watching.changes();
    check(
        'a page whose end came is told no more, and the others are',
        watching.told.length === 8 && watching.told.at(-1)[0] === 'mods',
        watching.told
    );

    await rendererChecks(check, refusalOf);

    if (failed.length) {
        for (const line of failed) console.error(line);
        process.exit(1);
    }
    console.log(`ok: ${count} apps checks`);
    process.exit(0);
}

// `shell.mods` in a mod's page: each member a request, refused NOT_PERMITTED without deckit.mods before its
// arguments are read, but for `icon`, then INVALID_ARGUMENT for an argument of another type; and `onChange`, which
// throws its refusal and hears each change main tells, until its off or the cut of its scope.
async function rendererChecks(check, refusalOf) {
    const { createApps } = await import(url('deckit-sdk', 'shell', 'apps', 'renderer.js'));
    const REQUEST = await import(url('deckit-sdk', 'deckit', 'request', 'index.js'));
    const { makeScope } = await import(url('deckit-shell', 'deckit', 'runner', 'model', 'scope.js'));
    const asked = [];
    const handlers = {};
    const pageChannels = {
        bind: (declared) => ({
            guard: declared.guard,
            handle: (handler) => (handlers[declared.channel] = handler),
            invoke: async (...given) =>
                asked.push([declared.channel.replace('deckit-shell:apps-', ''), ...given]) && [],
        }),
    };
    const delivered = [];
    const deliver = (name, run) => {
        delivered.push(name);
        run();
    };
    const pageApps = (granted) => {
        const made = createApps({ mod: 'a', granted, channels: pageChannels, deliver });
        const scope = makeScope();
        const request = (name, given, send) => REQUEST.requestOf(name, { ...given, mod: 'a', granted }, send);
        return { mods: made.forScope(scope, { request }), scope, made, request };
    };
    const ungranted = pageApps([]).mods;
    const granted = pageApps(['deckit.mods']);
    const { mods } = granted;
    check(
        'shell.mods holds list, icon, recent, open, quit and onChange, frozen',
        Object.keys(mods).join() === 'list,icon,recent,open,quit,onChange' &&
            Object.isFrozen(mods) &&
            Object.values(mods).every((member) => typeof member === 'function'),
        Object.keys(mods)
    );
    const refusals = [
        await refusalOf(ungranted.list()),
        await refusalOf(ungranted.recent()),
        await refusalOf(ungranted.open(5)),
        await refusalOf(ungranted.quit()),
    ];
    let throwsUngranted = '';
    try {
        ungranted.onChange(5);
    } catch (error) {
        throwsUngranted = `${error.stage} ${error.kind}`;
    }
    check(
        'shell.mods refuses a mod without deckit.mods at call with NOT_PERMITTED, before its arguments, onChange too',
        refusals.every((one) => one === 'call NOT_PERMITTED') &&
            throwsUngranted === 'call NOT_PERMITTED' &&
            !asked.length,
        { refusals, throwsUngranted, asked }
    );
    const iconUngranted = await ungranted.icon('b');
    check(
        'shell.mods answers any mod an icon, deckit.mods or not',
        Array.isArray(iconUngranted) && JSON.stringify(asked) === '[["icon",{"id":"b"}]]',
        asked
    );
    asked.length = 0;
    const wrong = [
        await refusalOf(mods.icon(5)),
        await refusalOf(mods.open(5)),
        await refusalOf(mods.open()),
        await refusalOf(mods.quit({})),
    ];
    check(
        'shell.mods refuses an argument of another type at call with INVALID_ARGUMENT',
        wrong.every((one) => one === 'call INVALID_ARGUMENT') && !asked.length,
        { wrong, asked }
    );
    const answers = [mods.list(), mods.icon('b'), mods.recent(), mods.open('b'), mods.quit('c')];
    check(
        'shell.mods answers each request with a promise and asks main',
        answers.every((one) => one instanceof Promise) &&
            (await Promise.all(answers)) &&
            JSON.stringify(asked) ===
                JSON.stringify([
                    ['list'],
                    ['icon', { id: 'b' }],
                    ['recent'],
                    ['open', { id: 'b' }],
                    ['quit', { id: 'c' }],
                ]),
        asked
    );
    asked.length = 0;
    let notFunction = '';
    try {
        mods.onChange('no');
    } catch (error) {
        notFunction = `${error.stage} ${error.kind}`;
    }
    check(
        'onChange refuses a listener that is no function at call with INVALID_ARGUMENT, and asks main nothing',
        notFunction === 'call INVALID_ARGUMENT' && !asked.length,
        { notFunction, asked }
    );
    const heard = [];
    const offFirst = mods.onChange((...given) => heard.push(['first', given.length]));
    mods.onChange(() => heard.push(['second']));
    check(
        'onChange asks main once to tell each change, however many listen, and answers its off',
        typeof offFirst === 'function' && JSON.stringify(asked) === '[["watch"]]',
        asked
    );
    const answered = await handlers['deckit-shell:apps-changed']({});
    check(
        'a change told reaches each listener as the handle runs what a mod gave, with nothing said of it',
        answered === undefined &&
            JSON.stringify(heard) === '[["first",0],["second"]]' &&
            delivered.join() === 'mods.onChange(),mods.onChange()',
        { heard, delivered }
    );
    offFirst();
    offFirst();
    await handlers['deckit-shell:apps-changed']({});
    check(
        'a listener whose off was called hears no more, and the others do',
        JSON.stringify(heard) === '[["first",0],["second"],["second"]]',
        heard
    );
    granted.scope.cut();
    await handlers['deckit-shell:apps-changed']({});
    let ended = '';
    try {
        mods.onChange(() => {});
    } catch (error) {
        ended = `${error.stage} ${error.kind}`;
    }
    check(
        'the listeners of a scope cut hear no more, and onChange then throws ENDED',
        heard.length === 3 && ended === 'call ENDED' && asked.length === 1,
        { heard, ended }
    );
    const next = granted.made.forScope(makeScope(), { request: granted.request });
    next.onChange(() => heard.push(['next']));
    await handlers['deckit-shell:apps-changed']({});
    check(
        "a lifecycle after another's hears the changes main is told of already, with no second ask",
        JSON.stringify(heard.slice(3)) === '[["next"]]' && asked.length === 1,
        { heard, asked }
    );
}

// The run of mod `id`, running, with its page, as deckit lists it.
function runOf(id) {
    return { run: { mod: { id }, state: 'running', relaunches: false }, page: { mod: id } };
}

// Mods as deckit lists them, by their ids.
function named(ids) {
    return ids.map((id) => ({ id, name: id.toUpperCase(), uses: {} }));
}

// `createApps` over stand-ins: `mods` as deckit lists them, `fields` each one's manifest fields, `icons` each mod's
// icon as the shell read it, `active` those that may activate for the local seat, `running` the mods that run, as
// `runs` lists them for a test to change, `windowed` the mods with a normal window open, for a test to change, `attention` those asking for
// the local seat's attention and `fronts` the order it had them in front, each for a test to change, and
// `refusesLaunch` deckit refusing each launch. `guards` is the guard each channel's declaration names, by its name.
// `ask(name, payload, from)` asks one of the apps' channels as the page `from`, or as a page of the mod named so;
// `changes()` and `iconsChanged()` tell what the desktop and the icons tell of a change, `ends(page)` the end of a
// page, and `told` holds each page told of a change, `[mod, payload]`.
function appsOver(
    createApps,
    {
        mods,
        fields,
        icons = {},
        running = [],
        windowed = [],
        active = [],
        fronts = [],
        attention = [],
        refusesLaunch = false,
    }
) {
    const handlers = {};
    const guards = {}; // a channel's name -> the guard its declaration names
    const requests = [];
    const handed = new Set();
    const launched = [];
    const activated = [];
    const didOpened = [];
    const shown = [];
    const quit = [];
    const told = [];
    const ending = new Map(); // a page -> what hears its end
    const heard = { desktop: [], icons: [] };
    const runs = running.map(runOf);
    const deckit = {
        channels: {
            bind: (declared) => {
                guards[declared.channel] = declared.guard;
                return {
                    handle: (handler) => (handlers[declared.channel] = handler),
                    invoke: async (page, payload) => told.push([page.mod, payload]),
                };
            },
        },
        pages: { whenEnds: (page, listener) => ending.set(page, listener) },
        mods: {
            list: () => mods,
            runs: () => runs,
            runOf: (id) => runs.find(({ run }) => run.mod.id === id)?.run ?? null,
            fieldsOf: (id) => fields[id] ?? null,
            modOf: (sender) => sender?.mod ?? null,
            launch: async (id) => {
                if (refusesLaunch)
                    throw Object.assign(new Error(`${id} does not load`), { stage: 'launch', kind: 'NOT_LOADABLE' });
                launched.push(id);
                runs.push(runOf(id));
            },
            quit: async (id) => quit.push(id) && 'quit',
        },
    };
    const APPS = createApps({
        deckit,
        DESKTOP: {
            localSeat: 'local',
            activation: {
                request: (from, to) => {
                    requests.push(`${from}>${to}`);
                    if (active.includes(from) || handed.has(from)) handed.add(to);
                },
                mayActivate: (_seat, id) => active.includes(id) || handed.has(id),
                frontsOf: (seat) => (seat === 'local' ? fronts : []),
                attentionOf: (seat) => (seat === 'local' ? attention : []),
            },
            modsOpen: () => [...windowed],
            onChange: (listener) => heard.desktop.push(listener),
        },
        WINDOWS: {
            forward: (seat, id) => activated.push(`${seat}:${id}`) > 0 && windowed.includes(id),
            didOpen: (one) => didOpened.push(one),
        },
        ICONS: {
            of: (id) => icons[id] ?? '',
            ready: async () => {},
            onChange: (listener) => heard.icons.push(listener),
        },
        host: { show: () => shown.push(true) },
    });
    const ask = async (name, payload, from) =>
        handlers[`deckit-shell:apps-${name}`](payload, typeof from === 'string' ? { mod: from } : from);
    return {
        APPS,
        guards,
        runs,
        windowed,
        icons,
        fronts,
        attention,
        launched,
        activated,
        didOpened,
        shown,
        quit,
        requests,
        told,
        ask,
        changes: () => heard.desktop.forEach((listener) => listener()),
        iconsChanged: () => heard.icons.forEach((listener) => listener()),
        ends: (page) => ending.get(page)?.(),
    };
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
