import * as SHEET from '../sheet/index.js';
import * as TOKEN from '../token/index.js';

// MARK: - Property
// The page's overlay: `{ window, document, tell({ shows, focused, regions, materials }), take(), onFrame(listener) }`,
// a document beside the page's own, laid over the page while it draws anything, at the page's rect or wider. Its
// layers are the elements in its body, each over the page and the layers before it. Elements made in the page are
// drawn there as they are, with the page's rules copied in. A layer marked `data-deckit-glass` with a material's name
// (`menu`, `popover`), or an element in it marked so (a modal's floating card), has that material laid under it from
// the first frame it is drawn to the last, at its rect and its opacity as drawn, and is marked `data-material` from
// the moment it is added, so it draws its colour as a tint over it.
let overlay = null;
let style = null; // what wears the copies in the overlay
const worn = new Map(); // another document of the page's that wears its rules, by its window -> what wears them there
let told = '';
let frame = null; // where the overlay is laid, from the page's top left, once main told
const moved = new Set(); // listener(), told where the overlay is laid
const awaited = new WeakSet(); // the animations in the overlay whose end is told
let following = false; // whether a frame is asked for, to tell where glass that moves is drawn
let wanted = null; // the element in a layer the keyboard was last asked for, until a press anywhere in the page

// MARK: - Initializer
// MARK: - Public
// Where the overlay draws and what holds the focus in it are told again as they change, where it draws once what moves
// in it stops, however it moves, and after a press, once the focus moved, so main hears where the keyboard belongs.
function start(given) {
    overlay = given;
    style = overlay.document.createElement('style');
    overlay.document.head.replaceChildren(style);
    overlay.document.body.replaceChildren();
    const resized = new overlay.window.ResizeObserver(() => report());
    new MutationObserver(() => {
        resized.disconnect();
        for (const child of overlay.document.body.children) resized.observe(child);
        report();
    }).observe(overlay.document.body, {
        childList: true,
        subtree: true,
        attributes: true,
        attributeFilter: ['style', 'class', 'data-state', 'hidden'],
    });
    overlay.window.addEventListener('resize', () => report());
    for (const type of ['focusin', 'focusout']) overlay.document.addEventListener(type, () => setTimeout(report));
    overlay.window.addEventListener('pointerdown', () => setTimeout(() => report({ again: true })), true);
    overlay.window.addEventListener('pointerdown', () => (wanted = null), true);
    hear(window);
    TOKEN.whenOpaque(() => report());
    overlay.onFrame?.((next) => {
        frame = next;
        for (const listener of [...moved]) listener();
    });
}

// `listener()` hears that the overlay is laid somewhere else: answers its off.
function whenMoved(listener) {
    moved.add(listener);
    return () => moved.delete(listener);
}

// Adds `element` to the page's overlay, over the page and every layer added before it, and answers the layer:
// `{ element, focus(target), remove() }`. The overlay takes presses where a layer draws what takes them, and has the
// keyboard while an element in a layer holds the focus, once the person presses there or `focus(target)` gives it:
// `target`, `element` unless given, an element or a control with `focus()`, takes the focus and the keyboard the page
// has, or the one the page is given next while the element still holds the focus and nothing was pressed. A layer
// takes presses where it lies over a part of the page that drags the window too.
function add(element) {
    if (!overlay.document.body.childElementCount) dress();
    element.style.setProperty('--app-region', 'no-drag');
    overlay.document.body.append(element);
    materialsOf([element]);
    return Object.freeze({
        element,
        focus: (target = element) => {
            target.focus();
            wanted = overlay.document.activeElement;
            take();
        },
        remove: () => element.remove(),
    });
}

// The keyboard the page has goes to the overlay, for what holds the focus in it now.
function take() {
    report();
    overlay.take();
}

// The element in a layer that has the keyboard, or null.
function focused() {
    return overlay.document.hasFocus() ? active() : null;
}

// The page, its overlay and the documents that wear its rules, where the pointer and the keys are heard.
function windows() {
    return [window, overlay.window, ...worn.keys()];
}

// The element with the focus in the one of those documents that has the keyboard, or null.
function activeElement() {
    for (const { document } of windows()) {
        const active = document.activeElement;
        if (document.hasFocus() && active && active !== document.body) return active;
    }
    return null;
}

// Another document of the page's, in the window `opened`, wears the page's rules as they change, as the overlay does,
// and is heard where the page is. Answers the off.
function wear(opened) {
    const sheet = opened.document.createElement('style');
    opened.document.head.prepend(sheet);
    worn.set(opened, sheet);
    dress();
    hear(opened);
    return () => worn.get(opened) === sheet && worn.delete(opened);
}

// The keyboard given to a document of the page's goes on to the element in a layer it was asked for; a press in that
// document leaves the keyboard where the press puts it.
function hear(view) {
    view.addEventListener('pointerdown', () => (wanted = null), true);
    view.addEventListener('focus', () => {
        if (wanted?.isConnected && overlay.document.activeElement === wanted) take();
        else wanted = null;
    });
}

// The overlay and the documents that wear the page's rules wear them as they are now.
function dress() {
    const text = document.adoptedStyleSheets.map((sheet) => SHEET.textOf(sheet)).join('\n');
    const scheme = document.documentElement.style.colorScheme;
    const wearers = [...(overlay ? [[overlay.window, style]] : []), ...worn];
    for (const [opened, sheet] of wearers) {
        if (sheet.textContent !== text) sheet.textContent = text;
        opened.document.documentElement.style.colorScheme = scheme;
    }
}

// Whether the overlay draws anything, so it is laid over the page.
function draws() {
    return overlay.document.body.childElementCount > 0;
}

// Where a box drawn in `view` may lie, `{ x, y, width, height }` from the page's top left: for the overlay, where it is
// laid, the page's viewport until main tells, as it has no size of its own until it is laid; for another document, its
// own viewport.
function viewportOf(view) {
    if (overlay && view === overlay.window && frame) return { ...frame };
    const at = overlay && view === overlay.window ? window : view;
    return { x: 0, y: 0, width: at.innerWidth, height: at.innerHeight };
}

// MARK: - Private
// The element in a layer that holds the focus of the overlay's document, wherever the keyboard is, or null.
function active() {
    const { document } = overlay;
    const held = document.activeElement;
    return held && held !== document.body && document.body.contains(held) ? held : null;
}

// Told when it changed, or `again`: whether the overlay draws anything, whether an element in it holds the focus,
// where it draws what takes presses, and the materials laid under it: none while the system asks for less transparency
// or more contrast.
function report({ again = false } = {}) {
    for (const animation of overlay.document.getAnimations()) {
        if (awaited.has(animation)) continue;
        awaited.add(animation);
        animation.finished.then(
            () => report(),
            () => report()
        );
    }
    const state = {
        shows: draws(),
        focused: !!active(),
        regions: [...overlay.document.body.children]
            .filter((child) => overlay.window.getComputedStyle(child).pointerEvents !== 'none')
            .map((child) => {
                const { x, y, width, height } = child.getBoundingClientRect();
                return { x, y, width, height };
            }),
        materials: materialsOf([...overlay.document.body.children]),
    };
    const written = JSON.stringify(state);
    if (written === told && !again) return;
    told = written;
    overlay.tell(state);
}

// What each layer of `layers` draws as glass, `{ material, x, y, width, height, cornerRadius, opacity }`, its rect as
// drawn and its opacity, the product of those from it up to the layer, marked `data-material` while it is one. While
// an animation runs on it or on what holds it in the layer, it is told again the next frame.
function materialsOf(layers) {
    const glass = !TOKEN.opaque();
    return layers.flatMap((layer) => {
        const drawn = layer.dataset.deckitGlass
            ? layer
            : layer.querySelector('[data-deckit-glass]:not([data-deckit-glass=""])');
        if (!drawn) return [];
        drawn.toggleAttribute('data-material', glass);
        if (!glass) return [];
        const holders = [];
        for (let at = drawn; at !== layer.parentElement; at = at.parentElement) holders.push(at);
        if (!following && holders.some((each) => each.getAnimations().length)) {
            following = true;
            overlay.window.requestAnimationFrame(() => {
                following = false;
                report();
            });
        }
        const styles = holders.map((each) => overlay.window.getComputedStyle(each));
        const opacity = styles.reduce((product, style) => product * Number(style.opacity), 1);
        const { x, y, width, height } = drawn.getBoundingClientRect();
        const cornerRadius = parseFloat(styles[0].borderTopLeftRadius) || 0;
        return [{ material: drawn.dataset.deckitGlass, x, y, width, height, cornerRadius, opacity }];
    });
}

export { start, add, take, focused, windows, activeElement, wear, dress, draws, viewportOf, whenMoved };
