// A client of the app under test through its main process's inspector, the DevTools protocol's, and WebKit's module
// in it: its pages, each a session that evaluates, presses, types and takes snapshots, what any page threw while it
// was watched, its main process, and the web pages it shows.
const fs = require('fs');
const path = require('path');

// Modifiers: alt 1, ctrl 2, meta 4, shift 8.
const ALT = 1;
const CTRL = 2;
const META = 4;
const SHIFT = 8;
// How often what the watched pages threw is gathered.
const GATHER = 500;
// Where a watched page keeps what it threw until it is gathered.
const THROWN = "Symbol.for('deckit-test:thrown')";

// What the test reads of a document a page opened beside itself: its name, its opener's address, and whether it draws
// a window's frame as the key window's.
const SURFACE = `return ([window.name, window.opener?.location.href ?? '', !!document.querySelector('.deckit-window-material[data-key]')])`;

// The material views of every window of the app's, each line of WebKit's module's tree, in the main process.
const MATERIALS = `webkit.windows().flatMap((id) => webkit.tree(id).split('\\n')).filter((line) => /^ *MaterialView /.test(line)).map((line) => line.trim())`;

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// Polls until `probe` answers something truthy, or gives up after `ms`.
async function until(probe, ms = 6000) {
    const end = Date.now() + ms;
    for (;;) {
        const value = await probe();
        if (value || Date.now() > end) return value;
        await sleep(200);
    }
}

// `port` is the main process's inspector's, and `module` the path of WebKit's module (deckit-web.node).
// A line of WebKit's module's `tree`, a view indented under its superview: its type, its frame in its superview,
// whether it is hidden, whether it has its window's keyboard, the radius of the corners it cuts what is in it to, if
// any, whether a layer transform draws it scaled, whether it is a material, its opacity, the page it shows, if one,
// whether it is a part the host lays as a page of its own, and the rects of either that take the pointer.
function viewOf(line) {
    const match = /^ *(\S+) \{\{([-\d.]+), ([-\d.]+)\}, \{([-\d.]+), ([-\d.]+)\}\}(.*)$/.exec(line);
    if (!match) return null;
    const [x, y, width, height] = match.slice(2, 6).map(Number);
    const named = / page (\S+)/.exec(match[6])?.[1];
    const page = named ? (/^\d+$/.test(named) ? Number(named) : named) : null;
    const input = / input \[(.*?)\]/.exec(match[6])?.[1].split('|').filter(Boolean).map(rectOf) ?? null;
    const responder = / responder/.test(match[6]);
    const radius = Number(/ radius ([\d.]+)/.exec(match[6])?.[1]) || 0;
    return {
        type: match[1],
        rect: { x, y, width, height },
        hidden: / hidden/.test(match[6]),
        responder,
        radius,
        scaled: / scaled/.test(match[6]),
        material: / material \d+/.test(match[6]),
        opacity: Number(/ alpha ([\d.]+)/.exec(match[6])?.[1] ?? 1),
        page,
        part: / part( |$)/.test(match[6]),
        input,
    };
}

// A rect as NSStringFromRect writes it, `{{x, y}, {width, height}}`.
function rectOf(text) {
    const [x, y, width, height] = text.match(/[-\d.]+/g).map(Number);
    return { x, y, width, height };
}

// The windows `found`, laid()'s answer, each parsed from its tree as laidNow answers them.
function laidOf(found) {
    return (found?.windows || []).map(({ id, tree }) => {
        const lines = tree.split('\n');
        const stages = [];
        const origins = []; // by depth, each view's origin on the stage it is in
        const cuts = []; // by depth, the views with rounded corners a view is in, and itself if it is one
        const scaled = []; // by depth, whether a view or one it is in is drawn scaled
        let first = null;
        for (const line of lines) {
            const view = viewOf(line);
            if (!view) continue;
            first ??= view;
            const depth = (line.length - line.trimStart().length) / 2;
            if (view.type === 'StageView') {
                stages.push({ shown: !view.hidden, rect: view.rect, pages: [], layers: [], hits: [], depth });
                origins[depth] = { x: 0, y: 0 };
                continue;
            }
            const stage = stages.at(-1);
            const inStage = stage && depth > stage.depth;
            const parent = inStage ? origins[depth - 1] : null;
            const at = parent ? { x: parent.x + view.rect.x, y: parent.y + view.rect.y } : null;
            origins[depth] = at;
            const around = (inStage && cuts[depth - 1]) || [];
            cuts[depth] =
                view.radius && at ? [...around, { rect: { ...view.rect, ...at }, radius: view.radius }] : around;
            scaled[depth] = view.scaled || (inStage && !!scaled[depth - 1]);
            if (view.material && at && !view.hidden)
                stage.layers.push({
                    material: true,
                    rect: { ...view.rect, ...at },
                    radius: view.radius,
                    opacity: view.opacity,
                });
            if (view.part && at)
                stage.hits.push({
                    id: null,
                    rect: { ...view.rect, ...at },
                    clips: around,
                    hidden: view.hidden,
                    input: view.input,
                });
            if (!view.page || !inStage) continue;
            const [name, opener, keyed] = found.named[view.page] || ['', '', false];
            stage.layers.push({
                id: view.page,
                url: found.urls[view.page] || '',
                name,
                opener,
                keyed,
                rect: { ...view.rect, ...at },
                clips: around,
                hidden: view.hidden,
                responder: view.responder,
                input: view.input,
                scaled: scaled[depth],
            });
            stage.pages.push(stage.layers.at(-1));
            stage.hits.push(stage.layers.at(-1));
        }
        return { id, width: first?.rect.width, height: first?.rect.height, stages };
    });
}

function connect({ port, shots, module }) {
    const sessions = new Map(); // page id -> session
    const thrown = [];
    let inMain = null;
    const gathering = setInterval(gather, GATHER);

    // Every page open: { id, url }.
    async function targets() {
        const found = await main(`return webkit.pages().map((id) => ({ id, url: webkit.state(id).url }))`);
        return Array.isArray(found) ? found : [];
    }

    // The session of the first page whose address starts with `match`, or null.
    async function page(match) {
        const target = (await targets()).find((candidate) => candidate.url.startsWith(match));
        return target ? sessionOf(target) : null;
    }

    // The session of the page WebKit's module knows by `id`, or null.
    async function pageById(id) {
        const target = (await targets()).find((candidate) => Number(candidate.id) === Number(id));
        return target ? sessionOf(target) : null;
    }

    // The sessions of every page whose address starts with `match`.
    async function pages(match) {
        return Promise.all((await targets()).filter((candidate) => candidate.url.startsWith(match)).map(sessionOf));
    }

    // Pages laid one over another, as they are in a window, drawn into one image: `layers` from the bottom, each {
    // session, x, y, clips }, its place in the window and the rounded rects `{ rect, radius }` it is cut to there, and
    // `data` what it draws, a PNG in base64, where it is given. Each is taken clear where it draws nothing. `crop`, the rect of the window drawn, is the bottom layer's if not given;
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
                    context.roundRect(rect.x * scale, rect.y * scale, rect.width * scale, rect.height * scale, radius * scale);
                    context.clip();
                }
                context.drawImage(image, x * scale, y * scale);
                context.restore();
            }
            return canvas.toDataURL('image/png').split(',')[1];
        })(${JSON.stringify(images)}, ${JSON.stringify(crop)})`);
        if (typeof png === 'string') fs.writeFileSync(path.join(shots, name + '.png'), Buffer.from(png, 'base64'));
    }

    // The session of the overlay `opener`'s page opened beside it (deckit-sdk/shell/overlay), or null.
    async function overlayOf(opener) {
        if (!opener) return null;
        for (const target of (await targets()).filter((candidate) => candidate.url === 'about:blank')) {
            const session = await sessionOf(target);
            const of = await session.evaluate(`window.name === 'deckit-overlay' && window.opener?.location.href`);
            if (typeof of === 'string' && of.startsWith(opener.url)) return session;
        }
        return null;
    }

    // What `body`, an async function's, returns in the main process, by value, `require` and `webkit`, WebKit's
    // module, in its scope; what it threw as `{ error }`.
    async function main(body) {
        inMain ??= (async () => {
            const [target] = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
            const connection = await open(target.webSocketDebuggerUrl);
            // The module the app loaded: loaded again, it answers for the same pages.
            await evaluate(
                connection.send,
                `globalThis.deckitTestWebKit = (() => {
                    const loaded = { exports: {} };
                    process.dlopen(loaded, ${JSON.stringify(module)});
                    return loaded.exports;
                })(); true`
            );
            return connection;
        })();
        const { send } = await inMain;
        return evaluate(
            send,
            `(async (require, webkit) => { ${body} })(process.getBuiltinModule('module').createRequire(${JSON.stringify(
                module
            )}), globalThis.deckitTestWebKit)`
        );
    }

    // What `expression` comes to in page `id`'s `world`, its own (`page`) or deckit's (`deckit`), awaited, by value;
    // what it threw as `{ error }`, in the exception's own words. Statements that are no expression are run, and come
    // to nothing.
    async function evaluateIn(id, expression, world = 'page') {
        const returned = `return await (\n${expression}\n)`;
        const body = parses(returned) ? returned : expression;
        const source = `try {\n${body}\n} catch (error) {\nreturn { error: String(error) };\n}`;
        const json = await main(`return webkit.evaluate(${id}, ${JSON.stringify(source)}, ${JSON.stringify(world)})`);
        return typeof json === 'string' ? JSON.parse(json) : json;
    }

    // Every window of WebKit's module, `{ windows: [{ id, tree }], urls, named }`: each window's tree of views, the
    // address of each page by its id, and for each page at about:blank what SURFACE told of it last.
    const laid = () =>
        main(`
            const urls = Object.fromEntries(webkit.pages().map((id) => [id, webkit.state(id).url]));
            const named = {};
            const kept = (globalThis.deckitTestSurfaces ??= {});
            for (const [id, url] of Object.entries(urls)) {
                if (url !== 'about:blank') continue;
                try {
                    const late = new Promise((resolve) => setTimeout(resolve, 1000));
                    const asked = webkit.evaluate(Number(id), ${JSON.stringify(SURFACE)}, 'page');
                    const told = await Promise.race([asked, late]);
                    if (typeof told === 'string') kept[id] = JSON.parse(told);
                } catch {}
                named[id] = kept[id] ?? null;
            }
            return { windows: webkit.windows().map((id) => ({ id, tree: webkit.tree(id) })), urls, named };`);
    // The id of the page a press at `at` in the window `window` reaches, as the window hit tests it, or null.
    const pageAt = (window, at) => main(`return webkit.pageAt(${window}, ${JSON.stringify(at)})`);
    // `event`, `{ event: 'text', type, text }` or `{ event: 'clipboard', type: 'paste', text }`, put into the page
    // `page` for the seat its `source` names.
    const putInput = (page, event) => main(`return webkit.putInput(${page}, ${JSON.stringify(event)})`);
    // Every window of WebKit's module: its content's size, and its stages from the bottom, each whether it is shown
    // and the pages on it, bottom to top, `{ id, width, height, stages: [{ shown, rect, pages: [{ id, url, name,
    // opener, keyed, rect, clips, hidden, responder, input, scaled }], hits }] }`, a page's rect on its stage, through
    // the clips it is drawn in, those clips' `{ rect, radius }` on the stage, outermost first, its name, opener and
    // `keyed` those of a document a page opened beside itself (SURFACE), and `scaled` whether it or a clip it is in is
    // drawn scaled, and `hits` the pages with the parts the host lays as pages of its own among them, each part `{ id:
    // null, rect, clips, hidden, input }`. A page that waits on its dialog runs nothing: what it told last stands for
    // it.
    const laidNow = async () => laidOf(await laid());
    // The host window's desktop: its stage, `{ window, shown, rect, pages, layers, hits, width, height }`, `window`
    // the host window's id, its pages bottom to top, `layers` them with the materials laid among them, each
    // `{ material, rect, radius, opacity }`, and `hits` as laidNow's, or null.
    const desktopLaid = async () => {
        for (const window of await laidNow())
            for (const stage of window.stages)
                if (stage.pages.some(({ url }) => url.startsWith('deckit://desktop')))
                    return { ...stage, window: window.id, width: window.width, height: window.height };
        return null;
    };
    // The windows on the desktop, back to front, as the local seat sees them: `{ id, mod, url, rect, key, content,
    // scaled }` each, `mod` the mod whose page opened its content, `rect` its content's on the desktop, `key` whether
    // its frame is drawn as the key window's, `content` the page its content is, and `scaled` whether it is drawn
    // scaled.
    const windows = async () => {
        const laid = (await desktopLaid())?.pages || [];
        const windows = [];
        laid.forEach((each, at) => {
            const id = /^frame-(\d+)$/.exec(each.name)?.[1];
            const content = laid[at + 1];
            if (!id || !content || content.name === `buttons-${id}`) return;
            const mod = /^deckit:\/\/([^./]+)\.mod/.exec(content.opener)?.[1] ?? null;
            windows.push({
                id: Number(id),
                mod,
                url: content.url,
                rect: content.rect,
                key: each.keyed,
                content: content.id,
                scaled: content.scaled,
            });
        });
        return windows;
    };
    // The panel windows the host window lays: each page a mod's page opened as a window over the desktop's page, the
    // local seat's screen, or as the overlay on any stage, `{ kind, mod, ...page }`, `kind` `window` or `overlay`, the
    // page as `desktopLaid` has it; an overlay in a window of its own, its rect from the desktop's content's top left.
    const panels = async () => {
        const modOf = (page) => /^deckit:\/\/([^./]+)\.mod/.exec(page.opener ?? '')?.[1];
        const desktop = await desktopLaid();
        const laid = desktop?.pages ?? [];
        const over = laid.findIndex(({ url }) => /^deckit:\/\/desktop\//.test(url ?? ''));
        const windowed = laid.slice(over + 1).filter((page) => modOf(page) && /^deckit-window-/.test(page.name));
        const overlays = [];
        for (const { id, stages } of await laidNow()) {
            const shown = stages.flatMap(({ pages }) =>
                pages.filter((page) => modOf(page) && page.name === 'deckit-overlay')
            );
            if (!shown.length) continue;
            const off = desktop && id !== desktop.window ? await offsetOf(id, desktop.window) : { x: 0, y: 0 };
            overlays.push(
                ...shown.map((page) => ({
                    ...page,
                    rect: page.rect && { ...page.rect, x: page.rect.x + off.x, y: page.rect.y + off.y },
                }))
            );
        }
        return [
            ...windowed.map((page) => ({ kind: 'window', mod: modOf(page), ...page })),
            ...overlays.map((page) => ({ kind: 'overlay', mod: modOf(page), ...page })),
        ];
    };
    // How far the content of the window `window` is from that of the window `from`, rightward and down.
    const offsetOf = (window, from) =>
        main(`const content = (id) => {
                const frame = webkit.windowFrame(id);
                return { x: frame.x, y: frame.y + frame.height - webkit.windowSize(id).height };
            };
            const [one, other] = [content(${window}), content(${from})];
            return { x: one.x - other.x, y: one.y - other.y };`);
    // A picture of `layers`, WebKit's module's capture's, `rect` of them at `scale` pixels a point: a PNG in base64.
    const capture = (layers, options) =>
        main(`return webkit.capture(${JSON.stringify(layers)}, ${JSON.stringify(options)})`);
    // The pointer's `{ type, x, y }` at a point of the page `page`, `type` 'down', 'dragged' or 'up'.
    const mouse = (page, event) => main(`return webkit.sendMouse(${page}, ${JSON.stringify(event)})`);
    // The strip over the desktop, `{ text, height }`, the desktop page's, or null.
    const strip = async () => {
        const told = await (
            await page('deckit://desktop')
        )?.evaluate(`(() => {
            const strip = document.querySelector('.deckit-desktop-strip');
            return strip && JSON.stringify({ text: strip.textContent, height: strip.offsetHeight });
        })()`);
        return typeof told === 'string' ? JSON.parse(told) : null;
    };
    // A key the desktop takes: pressed and let go in the desktop's page.
    const desktopKey = async (key, code, modifiers = 0, type = undefined) =>
        (await page('deckit://desktop'))?.key(key, code, modifiers, type);
    // The desktop's page's renderer ended, as a crash ends it.
    const endDesktop = async () => (await page('deckit://desktop'))?.crash();
    // The page `page` loading `url`.
    const load = (page, url) => main(`return webkit.load(${page}, ${JSON.stringify(url)})`);
    // `{ files, x, y }` dropped on the page `page` at its point.
    const drop = (page, payload) => main(`return webkit.sendDrop(${page}, ${JSON.stringify(payload)})`);
    // The id of the host's key window, or where it has none, of the overlay window the shell gives the keyboard, as
    // the shell holds it in the main process, or null.
    const keyWindow = () => main('return webkit.keyWindow() ?? globalThis.deckitShell?.keyOverlay() ?? null');
    // The text of the file `name` in the app's downloads folder, or null.
    const downloaded = (name) =>
        main(`const file = require('path').join(require('electron').app.getPath('downloads'), ${JSON.stringify(name)});
            return require('fs').existsSync(file) ? require('fs').readFileSync(file, 'utf8') : null`);
    // The host menu's item roles, lower case.
    const menuRoles = () =>
        main(`return require('electron').Menu.getApplicationMenu().items.flatMap(({ submenu }) =>
            submenu.items.flatMap(({ role }) => (role ? [role.toLowerCase()] : [])))`);
    // Whether a run can raise the system's notifications.
    const systemNotifications = () => main(`return require('electron').Notification.isSupported()`);
    // The machine's `{ type, x, y }` at a point of the desktop, `type` 'down', 'dragged' or 'up': into the page the
    // host window finds at that point, on whichever of its stages that page is laid. A down's page holds the press: its
    // dragged and up go to that page, where it is laid now or, where the down took it off its stage, where it was at
    // the down, and nowhere where the page is closed (`{ closed }`). Where no page is at the point, nothing is put: it
    // answers `{ missed }`, saying so.
    let pressed = null;
    const mouseAt = async (type, { x, y }) => {
        const laid = await desktopLaid();
        if (!laid) return { missed: `no desktop to put the mouse's ${type} at ${x},${y} in` };
        const held = type !== 'down' ? pressed : null;
        if (type === 'up') pressed = null;
        const id = held?.id ?? (await pageAt(laid.window, { x: laid.rect.x + x, y: laid.rect.y + y }));
        const stages = (await laidNow()).find((window) => window.id === laid.window)?.stages ?? [laid];
        const stage = stages.find((each) => each.pages.some((page) => page.id === id));
        const page = stage?.pages.find((each) => each.id === id);
        const origin = page
            ? { x: page.rect.x + stage.rect.x - laid.rect.x, y: page.rect.y + stage.rect.y - laid.rect.y }
            : held?.origin;
        if (!origin) return { missed: `no page at ${x},${y} for the mouse's ${type}, the host window's hit ${id}` };
        if (type === 'down') pressed = { id, origin };
        else if (!page && !(await main(`return webkit.pages().includes(${id})`))) return { closed: id };
        return mouse(id, { type, x: x - origin.x, y: y - origin.y });
    };
    // The machine's input told since the last call, none at the first, which starts the telling.
    let telling = false;
    async function inputTold() {
        if (telling) return main(`return globalThis.deckitTestInput.splice(0)`);
        telling = true;
        await main(
            `globalThis.deckitTestInput = []; webkit.listenInput((name, event) => globalThis.deckitTestInput.push(event));`
        );
        return [];
    }
    // The messages of the machine's boxes held unshown (inactive.js).
    const boxes = () => main('return (globalThis.deckitTestBoxes ?? []).map(({ message }) => message)');
    // The held box whose message is `message` answered with its button `button`.
    const answer = (message, button) =>
        main(`
                const box = globalThis.deckitTestBoxes.find(({ message }) => message === ${JSON.stringify(message)});
                box?.answer(box.buttons.indexOf(${JSON.stringify(button)}));
            `);
    // The material views of every window, each its line of the window's tree; with `during` ms, those lines every
    // 4 ms for that long.
    const materials = (during) =>
        main(
            during
                ? `
        const seen = [];
        const end = Date.now() + ${during};
        while (Date.now() < end) {
            seen.push(${MATERIALS});
            await new Promise((resolve) => setTimeout(resolve, 4));
        }
        return seen;`
                : `return ${MATERIALS}`
        );
    // What `source`, a function body, returns in page `id`'s `world` as JSON; what failed as `{ error }`.
    const evaluateBody = (id, source, world) =>
        main(`return webkit.evaluate(${id}, ${JSON.stringify(source)}, ${JSON.stringify(world)})`);

    // The web page WebKit shows by the id deck knows it by, its element's `data-web-page`: `evaluate(expression)` in
    // the page's own world, and `state()`, what the module says of it.
    function webPage(id) {
        return {
            evaluate: (expression) => evaluateIn(Number(id), expression),
            state: () => main(`return webkit.state(${Number(id)})`),
        };
    }

    async function sessionOf({ id, url }) {
        if (sessions.has(id)) return sessions.get(id);
        // Input the module refuses, as for a page off screen, is said and goes nowhere.
        const send = async (type, options) => {
            const answer = await main(`return webkit.${type}(${id}, ${JSON.stringify(options)})`);
            if (answer?.error) console.error(`[test] ${type} in ${url}: ${answer.error}`);
            return answer;
        };
        const mouse = (type, { x, y }) => send('sendMouse', { type, x, y });
        const session = {
            id: Number(id),
            url,
            evaluate: (expression, world) => evaluateIn(id, expression, world),
            // `type`, `down` or `up`, presses the key or lets it go apart; with none it goes down and up.
            async key(key, code, modifiers = 0, type = undefined) {
                await send('sendKey', {
                    code,
                    key,
                    alt: !!(modifiers & ALT),
                    ctrl: !!(modifiers & CTRL),
                    meta: !!(modifiers & META),
                    shift: !!(modifiers & SHIFT),
                    ...(typeof type === 'string' && { type }),
                });
            },
            // Typed into what has the keyboard in the page, as an input method enters text.
            async type(text) {
                await this.evaluate(`document.execCommand('insertText', false, ${JSON.stringify(text)})`);
            },
            // A click as a person makes it, through the app's events, at the middle of what `selector` finds.
            async press(selector) {
                const at = await this.evaluate(
                    `(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 }; })()`
                );
                await mouse('down', at);
                await mouse('up', at);
            },
            // A drag as a person makes it, from the middle of what `from` evaluates to, an element, past the middle of
            // what `to` does, in small steps.
            async drag(from, to) {
                const middle = (expression) =>
                    this.evaluate(
                        `(() => { const r = (${expression}).getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2, height: r.height }; })()`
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
            // The page's content process ended, as a crash ends it.
            crash: () => main(`return webkit.killProcess(${id})`),
            reload: () => main(`return webkit.go(${id}, 'reload')`),
            // What the page draws, clear where it draws nothing, a PNG in base64.
            async capture() {
                const png = await main(`return webkit.snapshot(${id})`);
                return typeof png === 'string' ? png : '';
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

    const close = () => {
        clearInterval(gathering);
        inMain?.then(
            (connection) => connection.close(),
            () => {}
        );
    };

    return {
        targets,
        page,
        pageById,
        pages,
        overlayOf,
        compose,
        main,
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
        mouse,
        mouseAt,
        inputTold,
        boxes,
        answer,
        materials,
        evaluateBody,
        strip,
        desktopKey,
        endDesktop,
        load,
        drop,
        keyWindow,
        downloaded,
        menuRoles,
        systemNotifications,
    };
}

// A connection to a DevTools protocol target at `url`: `send(method, params)` resolves to the answer, or to an error
// after 5 seconds, or at once once the target has gone.
async function open(url) {
    const socket = new WebSocket(url);
    await new Promise((resolve, reject) => ((socket.onopen = resolve), (socket.onerror = reject)));
    let id = 0;
    const waiting = new Map();
    const gone = { error: { message: 'the target has gone' } };
    socket.onmessage = (event) => {
        const message = JSON.parse(event.data);
        waiting.get(message.id)?.(message);
        waiting.delete(message.id);
    };
    socket.onclose = () => {
        for (const resolve of waiting.values()) resolve(gone);
        waiting.clear();
    };
    const send = (method, params = {}) =>
        new Promise((resolve) => {
            if (socket.readyState !== WebSocket.OPEN) return resolve(gone);
            const n = ++id;
            waiting.set(n, resolve);
            setTimeout(() => waiting.delete(n) && resolve({ error: { message: method + ' timed out' } }), 5000);
            socket.send(JSON.stringify({ id: n, method, params }));
        });
    return { send, close: () => socket.close() };
}

// Whether `body` is an async function's body, as the module runs what it evaluates.
function parses(body) {
    try {
        new (async () => {}).constructor(body);
        return true;
    } catch {
        return false;
    }
}

// What `expression` comes to, awaited, by value; what it threw as `{ error }`.
async function evaluate(send, expression) {
    const result = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
    if (result.result?.exceptionDetails) return { error: result.result.exceptionDetails.exception?.description };
    return result.result?.result?.value;
}

module.exports = { connect, laidOf, until, sleep, parses, THROWN, GATHER, SURFACE, ALT, CTRL, META, SHIFT };
