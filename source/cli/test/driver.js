// A client of the native app's driver, with the shape of devtools.js's: it listens on 127.0.0.1 at `port`, the app
// connects to it, and each call is a JSON line `{ id, kind, ... }` answered `{ id, value }` or `{ id, error }`. Mod
// pages go by their mod's id, web pages by their number.
const fs = require('fs');
const net = require('net');
const path = require('path');
const { laidOf, sleep, until, parses, THROWN, GATHER, SURFACE, ALT, CTRL, META, SHIFT } = require('./devtools.js');

const ANSWER = 15000;
const MODIFIERS = [
    [ALT, 'alt'],
    [CTRL, 'control'],
    [META, 'meta'],
    [SHIFT, 'shift'],
];
// The names of the modifiers the bits of `modifiers` hold, as the app's driver takes them.
const modifierNames = (modifiers) => MODIFIERS.filter(([bit]) => modifiers & bit).map(([, name]) => name);

const notYet = (name) => async () => {
    throw new Error(`${name}: not yet on the native app (5b2)`);
};

function connect({ port, shots }) {
    const sessions = new Map(); // page id -> session
    const thrown = [];
    const waiting = new Map(); // call id -> its answer's resolve
    let last = 0;
    let socket = null;
    let arrived;
    const connected = new Promise((resolve) => (arrived = resolve));
    const server = net.createServer((made) => {
        const before = socket;
        let stranger = false;
        socket = made;
        made.setEncoding('utf8');
        let buffered = '';
        made.on('data', (data) => {
            buffered += data;
            for (let end; !stranger && (end = buffered.indexOf('\n')) >= 0; buffered = buffered.slice(end + 1)) {
                const line = buffered.slice(0, end);
                // A line that is not JSON comes from another program on the port (a devtools probe), not the app.
                if (!line.startsWith('{')) {
                    stranger = true;
                    if (socket === made) socket = before;
                    made.destroy();
                    return;
                }
                const answer = JSON.parse(line);
                waiting.get(answer.id)?.(answer);
            }
        });
        made.on('close', () => {
            if (stranger) return;
            for (const resolve of waiting.values()) resolve({ error: 'the app has gone' });
        });
        arrived(made);
    });
    server.listen(port, '127.0.0.1');
    const gathering = setInterval(gather, GATHER);

    async function call(kind, fields = {}) {
        const to = await connected;
        if (to.destroyed) return { error: 'the app has gone' };
        const id = ++last;
        return new Promise((resolve) => {
            const timer = setTimeout(() => waiting.get(id)?.({ error: `${kind} answered nothing` }), ANSWER);
            waiting.set(id, (answer) => {
                clearTimeout(timer);
                waiting.delete(id);
                resolve(answer);
            });
            to.write(JSON.stringify({ id, kind, ...fields }) + '\n');
        });
    }

    // Every page open: { id, url }.
    async function targets() {
        const { value } = await call('pages');
        return Array.isArray(value) ? value : [];
    }

    // The session of the first page whose address starts with `match`, or null.
    async function page(match) {
        const target = (await targets()).find((candidate) => candidate.url.startsWith(match));
        return target ? sessionOf(target) : null;
    }

    // The session of the page the driver knows by `id`, or null.
    async function pageById(id) {
        const target = (await targets()).find((candidate) => String(candidate.id) === String(id));
        return target ? sessionOf(target) : null;
    }

    // The sessions of every page whose address starts with `match`.
    async function pages(match) {
        return Promise.all((await targets()).filter((candidate) => candidate.url.startsWith(match)).map(sessionOf));
    }

    // Pages laid one over another, as they are in a window, drawn into one image: `layers` from the bottom, each {
    // session, x, y, clips }, its place in the window and the rounded rects `{ rect, radius }` it is cut to there, and
    // `data` what it draws, a PNG in base64, where it is given. Each is taken clear where it draws nothing.
    // `crop`, the rect of the window drawn, is the bottom layer's if not given;
    // `under`, if given, is the source of an async function `(context, scale)` drawing first, in the window's pixels.
    async function compose(name, layers, { crop = null, under = null } = {}) {
        const images = [];
        for (const { session, data = null, x = 0, y = 0, clips = [] } of layers)
            images.push({ data: data ?? (await session.capture()), x, y, clips });
        const [bottom] = layers;
        const png = await bottom.session.evaluate(`(async (images, crop) => {
            const drawn = await Promise.all(images.map(async ({ data, x, y, clips }) => {
                const image = new Image();
                image.src = 'data:image/png;base64,' + data;
                await image.decode();
                return { image, x, y, clips };
            }));
            const scale = devicePixelRatio;
            const canvas = document.createElement('canvas');
            canvas.width = crop ? Math.round(crop.width * scale) : drawn[0].image.naturalWidth;
            canvas.height = crop ? Math.round(crop.height * scale) : drawn[0].image.naturalHeight;
            const context = canvas.getContext('2d');
            if (crop) context.translate(-crop.x * scale, -crop.y * scale);
            ${under ? `await (${under})(context, scale);` : ''}
            for (const { image, x, y, clips } of drawn) {
                context.save();
                for (const { rect, radius } of clips) {
                    context.beginPath();
                    const [left, top] = [rect.x * scale, rect.y * scale];
                    context.roundRect(left, top, rect.width * scale, rect.height * scale, radius * scale);
                    context.clip();
                }
                context.drawImage(image, x * scale, y * scale);
                context.restore();
            }
            return canvas.toDataURL('image/png').split(',')[1];
        })(${JSON.stringify(images)}, ${JSON.stringify(crop)})`);
        if (typeof png === 'string') fs.writeFileSync(path.join(shots, name + '.png'), Buffer.from(png, 'base64'));
    }

    // The session of the overlay `opener`'s page opened beside it (deckit-sdk/shell/overlay), a surface page of the
    // opener's mod, or null.
    async function overlayOf(opener) {
        if (!opener) return null;
        const [mod] = String(opener.id).split('/');
        const target = (await targets()).find(({ id }) => id === `${mod}/deckit-overlay`);
        return target ? sessionOf(target) : null;
    }

    // What `expression` comes to in page `id`'s `world`, its own (`page`) or deckit's (`deckit`), awaited, by value;
    // what it threw as `{ error }`. Statements that are no expression are run, and come to nothing.
    async function evaluateIn(id, expression, world = 'page') {
        const returned = `return await (\n${expression}\n)`;
        const body = parses(returned) ? returned : expression;
        const source = `(async () => {\ntry {\n${body}\n} catch (error) {\nreturn { error: String(error) };\n}\n})()`;
        const answer = await call('evaluate', { page: id, expression: source, world });
        return 'error' in answer ? { error: answer.error } : answer.value;
    }

    function webPage(id) {
        return {
            evaluate: (expression) => evaluateIn(Number(id), expression),
            state: async () => valueOf(await call('state', { page: Number(id) })),
        };
    }

    async function sessionOf({ id, url }) {
        if (sessions.has(id)) return sessions.get(id);
        // A page is listed before its document loads, and what is evaluated before runs in about:blank.
        const loaded = `location.href === ${JSON.stringify(url)} && document.readyState === 'complete'`;
        await until(async () => (await evaluateIn(id, loaded)) === true, 10000);
        const send = async (kind, fields) => {
            const answer = await call(kind, { page: id, ...fields });
            if (answer.error) console.error(`[test] ${kind} in ${url}: ${answer.error}`);
            return answer;
        };
        const mouse = (type, { x, y }) => send('mouse', { type, x, y, button: 0, clicks: 1 });
        const session = {
            id,
            url,
            evaluate: (expression, world) => evaluateIn(id, expression, world),
            async key(key, code, modifiers = 0) {
                await send('key', { key, code, modifiers: modifierNames(modifiers) });
            },
            // Typed into what has the keyboard in the page, as an input method enters text.
            async type(text) {
                await this.evaluate(`document.execCommand('insertText', false, ${JSON.stringify(text)})`);
            },
            // A click at the middle of what `selector` finds.
            async press(selector) {
                const at = await this.evaluate(
                    `(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 }; })()`
                );
                await mouse('down', at);
                await sleep(16);
                await mouse('up', at);
            },
            // The page's content process ended, as a crash ends it.
            crash: () => send('kill'),
            // A drag from the middle of what `from` evaluates to, an element, past the middle of what `to` does, in
            // small steps.
            async drag(from, to) {
                const middle = (expression) =>
                    this.evaluate(
                        `(() => {
                            const r = (${expression}).getBoundingClientRect();
                            return { x: r.x + r.width / 2, y: r.y + r.height / 2, height: r.height };
                        })()`
                    );
                const start = await middle(from);
                const end = await middle(to);
                await mouse('down', start);
                const steps = 12;
                const y = end.y + end.height / 3;
                for (let step = 1; step <= steps; step++) {
                    await mouse('dragged', { x: start.x, y: start.y + ((y - start.y) * step) / steps });
                    await sleep(16);
                }
                await mouse('up', { x: start.x, y });
            },
            reload: () => send('reload'),
            // What the page draws, clear where it draws nothing, a PNG in base64.
            async capture() {
                const { value } = await send('snapshot');
                return typeof value === 'string' ? value : '';
            },
            async shot(name) {
                const png = await this.capture();
                if (png) fs.writeFileSync(path.join(shots, name + '.png'), Buffer.from(png, 'base64'));
            },
        };
        sessions.set(id, session);
        await watch(session);
        return session;
    }

    // What the page throws from now on, kept in it until it is gathered; again after it loads anew.
    function watch(session) {
        return session.evaluate(`(() => {
            const kept = globalThis[${THROWN}] ??= [];
            if (kept.watched) return true;
            kept.watched = true;
            addEventListener('error', (event) => kept.push(String(event.error?.stack || event.message)));
            addEventListener('unhandledrejection', (event) => kept.push(String(event.reason?.stack || event.reason)));
            return true;
        })()`);
    }

    async function gather() {
        for (const session of sessions.values()) {
            const taken = await session.evaluate(`globalThis[${THROWN}]?.splice(0) ?? null`);
            if (Array.isArray(taken)) for (const text of taken) thrown.push(`${session.url} ${text}`.slice(0, 400));
            if (taken === null) await watch(session);
        }
    }

    // The named calls devtools.js has, each a driver kind or made of them.
    // A page's id as the driver knows it, from its text: a web page's number, or its mod's id.
    const idOf = (text) => (/^\d+$/.test(String(text)) ? Number(text) : String(text));
    const valueOf = (answer) => ('error' in answer ? { error: answer.error } : answer.value);
    const surfaces = {}; // page id -> what SURFACE told of it last
    async function laid() {
        const answer = await call('laid', {});
        if ('error' in answer) return { error: answer.error };
        const { windows, urls } = answer.value;
        const named = {};
        for (const [id, url] of Object.entries(urls)) {
            if (url !== 'about:blank') continue;
            const told = await Promise.race([evaluateIn(idOf(id), SURFACE), sleep(1000)]);
            if (Array.isArray(told)) surfaces[id] = told;
            named[id] = surfaces[id] ?? null;
        }
        return { windows, urls, named, host: answer.value.host };
    }
    const laidNow = async () => laidOf(await laid());
    // The host window's desktop, as devtools.js has it: the first stage of the window the desktop is drawn in.
    const desktopLaid = async () => {
        const found = await laid();
        const window = laidOf(found).find(({ id }) => id === found.host);
        const stage = window?.stages[0];
        return stage ? { ...stage, window: window.id, width: window.width, height: window.height } : null;
    };
    const pageAt = async (window, at) => valueOf(await call('pageAt', { window, ...at }));
    const putInput = async (page, event) => valueOf(await call('putInput', { page: idOf(page), event }));
    // A picture of `layers`, each `{ page, frame }` from the bottom, `rect` of them at `scale` pixels a point: a PNG in
    // base64.
    const capture = async (layers, { rect, scale }) => valueOf(await call('capture', { layers, rect, scale }));
    // The answer's value, or its error thrown.
    const valued = (answer) => {
        if ('error' in answer) throw new Error(answer.error);
        return answer.value;
    };
    const windows = async () => valued(await call('windows', {}));
    const panels = async () => valued(await call('panels', {}));
    const mouse = async (page, event) =>
        valueOf(await call('mouse', { page: idOf(page), button: 0, clicks: 1, ...event }));
    // The machine's `type` at a point `at` of the desktop, handed to the host window at that point of its content,
    // where the desktop's stage lies, and hit tested there.
    const mouseAt = async (type, { x, y }, clicks = 1) => {
        const { rect } = await desktopLaid();
        return valueOf(await call('mouseAt', { type, x: rect.x + x, y: rect.y + y, button: 0, clicks }));
    };
    const inputTold = async () => valued(await call('inputTold', {}));
    async function materialsNow() {
        const found = await laid();
        return (found.windows ?? [])
            .flatMap(({ tree }) => tree.split('\n'))
            .filter((line) => /^ *MaterialView /.test(line))
            .map((line) => line.trim());
    }
    async function materials(during) {
        if (!during) return materialsNow();
        const seen = [];
        const end = Date.now() + during;
        while (Date.now() < end) {
            seen.push(await materialsNow());
            await sleep(4);
        }
        return seen;
    }
    async function evaluateBody(id, source, world = 'page') {
        const expression = `(async () => {\n${source}\n})()`;
        const answer = await call('evaluate', { page: idOf(id), expression, world });
        return 'error' in answer ? { error: answer.error } : JSON.stringify(answer.value);
    }

    const close = () => {
        clearInterval(gathering);
        socket?.destroy();
        server.close();
    };

    // The text of the file `name` in the app's downloads folder, `<DECKIT_DATA>/downloads` in a test run, or null.
    const downloaded = async (name) => {
        const file = path.join(process.env.DECKIT_DATA, 'downloads', name);
        return fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : null;
    };
    // The app holds the system's notifications in a test run.
    const systemNotifications = async () => false;

    return {
        targets,
        page,
        pageById,
        pages,
        overlayOf,
        compose,
        main: notYet('main'),
        webPage,
        thrown,
        close,
        laid,
        laidNow,
        desktopLaid,
        windows,
        panels,
        pageAt,
        putInput,
        capture,
        // What a native window's surface view `name`, `deckit-window-<id>`, holds, a PNG in base64, or `{ error }`.
        surfacePicture: async (name) => valueOf(await call('snapshot', { page: name })),
        // The process that draws a native window's surface view `name` ended, as a crash ends it.
        surfaceKill: async (name) => valueOf(await call('kill', { page: name })),
        mouse,
        mouseAt,
        inputTold,
        boxes: async () => valued(await call('boxes', {})),
        // Each mod's latest run, `{ mod, state }`, as the core tells the runs.
        modRuns: async () => valued(await call('runs', {})),
        answer: async (message, button) => valueOf(await call('answer', { message, button })),
        materials,
        evaluateBody,
        strip: async () => valued(await call('strip', {})),
        desktopKey: async (key, code, modifiers = 0, type = undefined) =>
            valueOf(
                await call('key', {
                    key,
                    code,
                    modifiers: modifierNames(modifiers),
                    ...(typeof type === 'string' && { type }),
                })
            ),
        load: async (page, url) => valueOf(await call('load', { page: idOf(page), url })),
        drop: async (page, { files, x, y }) => valueOf(await call('drop', { page: idOf(page), files, x, y })),
        drag: async (page, at) => valueOf(await call('drag', { page: idOf(page), ...at })),
        keyWindow: async () => valued(await call('keyWindow', {})),
        downloaded,
        menuRoles: async () => valued(await call('menuRoles', {})),
        systemNotifications,
    };
}

module.exports = { connect };
