import * as CHANNEL from '../../../deckit-sdk/deckit/channel/index.js';
import * as REQUEST from '../../../deckit-sdk/deckit/request/index.js';
import * as DECLARED from '../../../deckit-sdk/shell/window/protocol.js';
import * as ANCHOR from '../../../deckit-sdk/shell/window/model/anchor.js';
import * as SURFACE from './model/surface.js';
import * as LAYOUT from '../desktop/model/layout.js';

// `deckit` is what connect answered, `web` what the web engine answered (`pageFor`), `PAGES` the shell's pages,
// `OVERLAY` their overlays, `REGION` the regions mods give their children, `DESKTOP` where normal windows are, the
// frames windows were left at and which mods may activate, `KEY` the keys of the app, and `makeStage()` a stage to
// lay pages on (environment: SHELL.stage);
// `showWindow(control, { activates })` and `closeWindow(control)` are the host app's, which puts an overlay window on
// screen in a floating window of its own, taking the keyboard unless `activates` is false, and closes it. A panel
// window stands at its edge, in the host's bar over the desktop, or under the anchor
// it binds by or at the place it names, where DESKTOP places it.
export function createWindows({
    deckit,
    web,
    PAGES,
    OVERLAY,
    REGION,
    DESKTOP,
    KEY,
    makeStage,
    showWindow,
    closeWindow,
}) {
    // MARK: - Property
    const PROTOCOL = CHANNEL.bindAll(deckit.channels, DECLARED);
    const NORMAL = 'normal';
    const OVERLAY_LEVEL = 'overlay';
    const PANEL = 'panel';
    // The size a window opens at where its mod gives none, and the size a web page's window opens at.
    const SIZE = Object.freeze({ width: 720, height: 480 });
    const WEB_SIZE = Object.freeze({ width: 520, height: 700 });
    // id -> { id, mod, page, name, level, edge, anchor, place, size, minimum, bar, surface, sent, host, title, web }:
    // `name` null for a web page's window, which has none, `edge` that of a panel window at an edge, 'top',
    // and null for any other, `anchor` what a panel window under an anchor binds by, `{ mod, id }`, and null for any
    // other, `place` the place of the stage a panel window stands at by name, and null for any other, `bar` a
    // normal window's title bar (LAYOUT.barOf), `surface` its content once the page opened it, `sent` what the page was
    // last told of it, `host` an overlay window's `{ control, stage, key }`, `title` what a titled window's bar holds;
    // and for a web page's window `web`, `{ closed }`, the listeners of its close.
    const windows = new Map();
    const heard = new Set(); // the pages whose end closes their windows
    let count = 0;

    // MARK: - Initializer
    // MARK: - Public
    // The windows mods open, each a run's: a normal one on the desktop, an overlay one in a floating window of the host
    // app's, a panel one in the host's bar over the desktop. A window's content is a document its mod's page opens; it
    // closes with the page's document.
    function start() {
        PROTOCOL.open.handle((options, sender) => open(sender, options));
        PROTOCOL.close.on(bySender(close));
        PROTOCOL.minimize.on(bySender((window) => window.level === NORMAL && DESKTOP.minimize(window)));
        PROTOCOL.zoom.on(bySender((window) => window.level === NORMAL && DESKTOP.zoom(window)));
        PROTOCOL.orderFront.on(bySender((window) => orderFront(window, { activates: false })));
        PROTOCOL.makeKeyAndOrderFront.on(bySender((window) => orderFront(window)));
        PROTOCOL.toggle.on(bySender((window) => window.level === PANEL && DESKTOP.togglePanel(window)));
        PROTOCOL.resize.on(bySender(resize));
        PROTOCOL.setTitle.on(bySender((window, { title }) => retitle(window, title)));
        PROTOCOL.setAnchors.on(bySender((window, { anchors }) => setAnchors(window, anchors)));
        PROTOCOL.move.on(
            bySender(
                (window, { phase, dx, dy, x, y }) =>
                    window.level === NORMAL && DESKTOP.move(window, phase, dx, dy, grabOf(window, x, y))
            )
        );
        PROTOCOL.doubleClick.on(bySender((window) => window.level === NORMAL && DESKTOP.doubleClick(window)));
        // An overlay window's children are laid again as the desktop's are: as runs, regions and the order change.
        DESKTOP.onChange(() => {
            tell();
            for (const window of windows.values()) if (window.host?.stage) lay(window);
        });
        OVERLAY.onChange(relay);
    }

    // Where a press in a window's content was in its frame, the content of a titled one under its title bar; or null
    // where the page did not tell.
    function grabOf(window, x, y) {
        if (!Number.isFinite(x) || !Number.isFinite(y)) return null;
        return { x, y: y + (window.bar?.style === 'titled' ? window.bar.height : 0) };
    }

    // The page a page is: the mod's page whose window's content it is, or itself.
    function pageOf(page) {
        return [...windows.values()].find((window) => window.surface === page)?.page ?? page;
    }

    // A web page in a window of the app's, as the environment asks the host app for one (`openWindow({ title,
    // page })`): a normal window of the mod whose page shows the web page, titled, its content WEB_SIZE big under the title bar
    // the shell draws. Answers what the environment drives of it: `setTitle(text)`, `close()`, and
    // `on('close', listener)`, its off answered, heard once as the window closes, however it closes.
    function openWeb({ title = '', page: content }) {
        const page = web.pageFor(content);
        const mod = page && deckit.mods.modOf(page);
        if (!mod) throw new Error('only a web page a mod shows opens a window');
        const id = ++count;
        const bar = LAYOUT.barOf({ style: 'titled' });
        const window = {
            id,
            mod,
            page,
            name: null,
            level: NORMAL,
            edge: null,
            anchor: null,
            size: LAYOUT.framedSize(WEB_SIZE, bar),
            minimum: { width: 0, height: 0 },
            bar,
            surface: content,
            sent: '',
            host: null,
            title: String(title),
            web: { closed: new Set() },
        };
        windows.set(id, window);
        closesWith(page);
        PAGES.whenFocused(content, () => focused(window));
        DESKTOP.open(window);
        layOverlayWindowsOf(page);
        return Object.freeze({
            setTitle: (text) => DESKTOP.setTitle(window, text),
            close: () => close(window),
            on: (event, listener) => {
                if (event !== 'close') return () => {};
                window.web.closed.add(listener);
                return () => window.web.closed.delete(listener);
            },
        });
    }

    // The mod's page hears its instance's open().
    function tellOpen(page) {
        PROTOCOL.appOpen.send(page, {});
    }

    // The overlay window that has the keyboard, or null.
    function keyOverlay() {
        return [...windows.values()].find((window) => window.host?.key) ?? null;
    }

    // Where the keyboard of a mod's page goes: the content of its window that is key, or of the first it opened, or
    // the page itself while it has none.
    function keyboardOf(page) {
        const own = [...windows.values()].filter((window) => window.page === page && window.surface);
        const key = own.find((window) => (window.level === OVERLAY_LEVEL ? !!window.host?.key : DESKTOP.isKey(window)));
        return (key ?? own[0])?.surface ?? page;
    }

    // MARK: - Private
    // A handler of a page's word about one of its own windows.
    function bySender(handler) {
        return ({ id, ...payload }, sender) => {
            const window = windows.get(id);
            if (window?.page === sender) handler(window, payload);
        };
    }

    // One window of a name per run: the one open orders front. It comes up as the key window unless `activates` is
    // false. A normal window's title bar is as its style options say, read here once. A panel window with an `anchor`
    // stands under it and has no edge: refused INVALID_ARGUMENT for one that is no anchor's name, and NOT_PERMITTED
    // where the anchor of that name is given to another mod. One with a `place` stands there and has no edge: refused
    // INVALID_ARGUMENT for a name that is no place's (DESKTOP.isPlace), and with an anchor too.
    function open(page, options) {
        const { name, level, width, height, minWidth, minHeight, activates = true, title } = options;
        const mod = deckit.mods.modOf(page);
        const same = [...windows.values()].find((window) => window.page === page && window.name === name);
        if (same) {
            orderFront(same, { activates });
            return { id: same.id, surface: SURFACE.nameOf(same.id) };
        }
        const anchor = level === PANEL && options.anchor != null ? ANCHOR.nameOf(options.anchor) : null;
        if (level === PANEL && options.anchor != null && !anchor)
            throw REQUEST.refusal('call', 'INVALID_ARGUMENT', 'windows.open: takes an anchor { mod, id }, each a text');
        const place = level === PANEL ? (options.place ?? null) : null;
        if (place !== null && (anchor || !DESKTOP.isPlace(place)))
            throw REQUEST.refusal(
                'call',
                'INVALID_ARGUMENT',
                'windows.open: takes a place the shell names, or an anchor'
            );
        if (anchor && DESKTOP.refusesAnchor(mod, anchor))
            throw REQUEST.refusal(
                'call',
                'NOT_PERMITTED',
                `${mod} is not given the anchor ${anchor.id} of ${anchor.mod}`
            );
        const id = ++count;
        const window = {
            id,
            mod,
            page,
            name,
            level: [OVERLAY_LEVEL, PANEL].includes(level) ? level : NORMAL,
            edge: level === PANEL && !anchor && !place ? 'top' : null,
            anchor,
            place,
            size: { width: width ?? SIZE.width, height: height ?? SIZE.height },
            minimum: { width: minWidth ?? 0, height: minHeight ?? 0 },
            bar: barOf(options),
            surface: null,
            sent: '',
            host: null,
            title: title ?? '',
            web: null,
        };
        windows.set(id, window);
        closesWith(page);
        PAGES.allowSurface(page, SURFACE.nameOf(id), (surface) => opened(window, surface));
        if (window.level === OVERLAY_LEVEL) float(window, { activates });
        else {
            if (window.level === PANEL) DESKTOP.openPanel(window, { activates });
            else DESKTOP.open(window, { activates });
            layOverlayWindowsOf(page);
        }
        return { id, surface: SURFACE.nameOf(id) };
    }

    // The content, once the page opened it: its keys reach the keys of the app as the page's, and a press in it is the
    // person's on its window. Only a press takes the keyboard to a window that is not key, the shell giving it to the
    // key window's content alone; a press in a panel window in the bar leaves the key window key. A press in the
    // normal key window takes the keyboard back from a panel window that holds it. An overlay window that took the
    // keyboard before its content opened hands it on.
    function opened(window, surface) {
        if (windows.get(window.id) !== window) return PAGES.close(surface);
        window.surface = surface;
        KEY.listen(surface, window.page);
        PAGES.whenFocused(surface, () => focused(window));
        if (window.level === OVERLAY_LEVEL) {
            lay(window);
            if (window.host.key) PAGES.focus(surface);
        } else DESKTOP.update();
        tell();
    }

    function focused(window) {
        if (windows.get(window.id) !== window) return;
        if (window.level === PANEL) {
            if (!DESKTOP.isKey(window)) DESKTOP.pressPanel(window);
        } else if (window.level === NORMAL && (!DESKTOP.isKey(window) || DESKTOP.keyPanel())) DESKTOP.press(window);
    }

    // Closed, wherever it is, and the page told, unless the page is what went, before another window takes the key
    // it had; a web page's window tells those who listen to its close instead, the environment closing the web page.
    function close(window) {
        if (windows.get(window.id) !== window) return;
        windows.delete(window.id);
        if (!window.web && PAGES.isAlive(window.page)) PROTOCOL.closed.send(window.page, { id: window.id });
        if (window.level === OVERLAY_LEVEL) sink(window);
        else {
            if (window.level === PANEL) DESKTOP.closePanel(window);
            else DESKTOP.close(window);
            layOverlayWindowsOf(window.page);
        }
        if (window.web) {
            for (const listener of [...window.web.closed]) listener();
            return;
        }
        if (window.surface) PAGES.close(window.surface);
    }

    // In front as the mod asks: the key window, the host window it is in coming up too, unless `activates` is false,
    // where the mod may activate for the local seat (DESKTOP.orderFront); an overlay window takes the keyboard only
    // then. A panel window stands where it is: one in the bar never takes the keyboard, and a view, under an anchor or
    // at a place, is shown for the seat its mod acts for (DESKTOP.orderFrontPanel).
    function orderFront(window, { activates = true } = {}) {
        if (window.level === PANEL) {
            if (window.edge !== 'top') DESKTOP.orderFrontPanel(window, { activates });
            return;
        }
        if (window.level === NORMAL) DESKTOP.orderFront(window, { activates });
        else showFloating(window, { activates: activates && mayActivate(window) });
    }

    // Every window of the mod `mod` brought in front as makeKeyAndOrderFront brings one, for `seat`: its normal windows
    // in the order they stand, then its overlay windows in the order they opened, so the last of them is key where the
    // mod may activate. Answers whether it has a window open.
    function forward(seat, mod) {
        const normal = DESKTOP.activate(seat, mod);
        const overlays = [...windows.values()].filter((window) => window.mod === mod && window.level === OVERLAY_LEVEL);
        for (const window of overlays) orderFront(window);
        return normal || overlays.length > 0;
    }

    function mayActivate(window) {
        return DESKTOP.activation.mayActivate(DESKTOP.localSeat, window.mod);
    }

    function resize(window, size) {
        window.size = size;
        if (window.level === NORMAL) DESKTOP.resize(window, size);
        else if (window.level === PANEL) DESKTOP.update();
        else {
            showFloating(window, { activates: false });
            tell();
        }
    }

    // A normal window's bar shows its title; at another level the title is kept, and nothing shows it.
    function retitle(window, title) {
        if (window.level === NORMAL) DESKTOP.setTitle(window, title);
        else window.title = String(title);
    }

    // The rects a window's mod names in its content, all of them each time: the desktop keeps those of a window that
    // stands on it, until the window closes. A telling of another shape leaves those kept as they are, and an overlay
    // window, which is on no stage of the desktop's, has none.
    function setAnchors(window, anchors) {
        const held = ANCHOR.heldTo(anchors);
        if (held && window.level !== OVERLAY_LEVEL) DESKTOP.setAnchors(window, held);
    }

    // A page's document that ends takes its windows with it.
    function closesWith(page) {
        if (heard.has(page)) return;
        heard.add(page);
        deckit.pages.whenEnds(page, () => {
            heard.delete(page);
            for (const window of [...windows.values()]) if (window.page === page) close(window);
        });
    }

    // An overlay window floats in a window of the host app's, which the host closes as it is done with it, taking the
    // keyboard unless `activates` is false, where its mod may activate for the local seat. The keyboard the host gives
    // it otherwise, as the person presses in it, is that seat's input reaching its mod. Where it is left is kept with
    // the frames of the desktop's windows: the host app reads the frame the window of its name was left at,
    // `keptFrame`, and tells each frame a move by the person leaves, `didMove(frame)`, both in the machine's screen
    // coordinates.
    function float(window, { activates }) {
        // `giving` while the host is to give it the keyboard as the shell asked.
        // `pressed`, the count of the local seat's presses down as it last took the keyboard.
        const host = { control: null, stage: null, unheard: null, key: false, giving: false, pressed: 0 };
        host.control = Object.freeze({
            mod: window.mod,
            name: window.name,
            get width() {
                return window.size.width;
            },
            get height() {
                return window.size.height;
            },
            get keptFrame() {
                return DESKTOP.keptFrameOf(window);
            },
            // Into one of the host app's windows, as a stage is placed (`front`, `bounds`, `onClose`): the content
            // fills it. A window the host app closes closes the mod's.
            place: (into, { onClose = null, ...options } = {}) =>
                stageOf(window).place(into, {
                    ...options,
                    onClose: () => {
                        close(window);
                        onClose?.();
                    },
                }),
            contains: (page) => !!page && pageOf(OVERLAY.ownerOf(page)) === window.page,
            focus: () => {
                if (!host.key && !host.giving) DESKTOP.activation.input(DESKTOP.localSeat, window.mod);
                host.giving = false;
                host.pressed = DESKTOP.localPress().count;
                if (window.surface) PAGES.focus(window.surface);
                setKey(window, true);
            },
            // The host window lost the keyboard, with the machine's pointer at the stage's `pointer`, or at none it
            // knows: a press on an item the bar told for the window's mod leaves the window its key. A local press
            // down the desktop heard since the window took the keyboard is where that press was, put or the machine's,
            // and one in a page not laid on the stage is on no item.
            didResignKey: (pointer = null) => {
                host.giving = false;
                const press = DESKTOP.localPress();
                const at = press.count > host.pressed ? press.at : pointer;
                if (!DESKTOP.anchoredAt(window.mod, at)) setKey(window, false);
            },
            didMove: (frame) => DESKTOP.remember(window, frame),
        });
        window.host = host;
        showFloating(window, { activates: activates && mayActivate(window) });
    }

    // The host asked to show an overlay window, giving it the keyboard where `activates` is true: the keyboard it gives
    // as asked is the activation of a mod that may activate, and not input reaching it. The window has it as shown, the
    // shell holding it whether or not the system makes the window key.
    function showFloating(window, { activates }) {
        const { host } = window;
        if (activates && !host.key) host.giving = true;
        showWindow(host.control, { activates });
        if (activates) host.control.focus();
    }

    // Another window took the local seat's keyboard: the overlay window that had it has it no longer.
    function resignKey() {
        const window = keyOverlay();
        if (window) setKey(window, false);
    }

    // The local seat's press down in `page`, or in none, at the stage's `point`: the overlay window that has the
    // keyboard keeps it through a press in its own content or on an item the bar told for its mod, and gives it up to
    // any other.
    function pressed(page, point) {
        const window = keyOverlay();
        if (!window || (page && (page === window.surface || window.host.control.contains(page)))) return;
        if (!DESKTOP.anchoredAt(window.mod, point)) setKey(window, false);
    }

    // The overlay window that has the keyboard has the active mod, and the key window behind it is not key: the desktop
    // hears it, and tells the pages and the frames.
    function setKey(window, on) {
        if (window.host.key === on) return;
        window.host.key = on;
        DESKTOP.update();
    }

    function stageOf(window) {
        const { host } = window;
        if (!host.stage) {
            host.stage = makeStage();
            host.unheard = host.stage.whenResized(() => lay(window));
            DESKTOP.update();
            lay(window);
        }
        return host.stage;
    }

    // The content fills the stage, over the mod's page where it is laid here and no other stage shows it as a child's
    // view, under the children the window's regions show, cut to the stage; each page's overlay is over it while it
    // shows anything.
    function lay(window) {
        const { stage } = window.host;
        if (!stage) return;
        const full = { x: 0, y: 0, ...stage.size() };
        const holds = holderOf(window.page) === window && !REGION.shownElsewhere(window.page, stage);
        const page = holds ? [{ page: window.page, rect: full, input: [] }] : [];
        const content = window.surface ? [{ page: window.surface, rect: full }] : [];
        const children = childrenIn(window).map(({ page, rect }) => ({ page, rect, clip: full }));
        stage.lay(OVERLAY.withOverlays([...page, ...content, ...children]));
        REGION.show(
            stage,
            children.map(({ page }) => page)
        );
    }

    // `[{ page, rect }]`: the children the window's regions show, each child's page once its view is there, as
    // attach() has ended with one, `rect` in the window's content.
    function childrenIn(window) {
        const pageOf = new Map(
            deckit.mods
                .runs()
                .filter(({ run }) => run.state === 'running' && run.summary.view)
                .map(({ run, page }) => [run.mod.id, page])
        );
        return [...REGION.laidOut(window.mod, (child) => pageOf.has(child))]
            .filter(([, laid]) => laid.window === window.id)
            .map(([child, { rect }]) => ({
                page: pageOf.get(child),
                rect: {
                    x: Math.round(rect.x),
                    y: Math.round(rect.y),
                    width: Math.round(rect.width),
                    height: Math.round(rect.height),
                },
            }));
    }

    function sink(window) {
        const { host } = window;
        host.key = false;
        host.unheard?.();
        if (host.stage) REGION.show(host.stage, []);
        host.stage?.close();
        closeWindow(host.control);
        DESKTOP.update();
        for (const other of windows.values()) if (other.host?.stage) lay(other);
    }

    // The page's overlay windows laid again: the page leaves the one that holds it as it gets a normal window, and is
    // back as it has none.
    function layOverlayWindowsOf(page) {
        for (const other of windows.values()) if (other.page === page && other.host?.stage) lay(other);
    }

    // Each page told of the windows it opened as they change: a window that resigns key is told before one that
    // becomes key.
    function tell() {
        const told = [];
        for (const window of windows.values()) {
            if (window.web || !window.surface) continue;
            const state =
                window.level === OVERLAY_LEVEL
                    ? { shown: true, key: window.host.key, ...window.size, titleBar: null, room: null }
                    : DESKTOP.stateOf(window);
            const written = JSON.stringify(state);
            if (written === window.sent) continue;
            const resigns = !state.key && !!window.sent && JSON.parse(window.sent).key;
            window.sent = written;
            told[resigns ? 'unshift' : 'push']({ window, state });
        }
        for (const { window, state } of told) PROTOCOL.state.send(window.page, { id: window.id, ...state });
    }

    // The overlay window a mod's page is laid in, under its content: the first open of a page with no normal or panel
    // window open, so what its overlay draws is over that window; or null, where the page is laid on the desktop.
    function holderOf(page) {
        const own = [...windows.values()].filter((window) => window.page === page);
        if (own.some(({ level }) => level !== OVERLAY_LEVEL)) return null;
        return own.find(({ host }) => host?.stage) ?? null;
    }

    // The overlay of a page laid in an overlay window is laid there as it changes.
    function relay(page) {
        const holder = holderOf(page);
        if (holder) lay(holder);
    }

    return { start, openWeb, pageOf, keyOverlay, pressed, resignKey, forward, tellOpen, keyboardOf, close };
}

// MARK: - Private
// The title bar a window's options give it: its style, its height, where its buttons stand and which act, the zoom
// button where it is resizable.
function barOf({ titleBar, titleBarHeight, controlsX, controlsY, closable, minimizable, resizable }) {
    return LAYOUT.barOf({
        style: titleBar === 'unified' ? 'unified' : 'titled',
        height: titleBarHeight ?? LAYOUT.TITLE_BAR.height,
        origin: { x: controlsX ?? undefined, y: controlsY ?? undefined },
        enabled: { close: closable !== false, minimize: minimizable !== false, zoom: resizable !== false },
    });
}
