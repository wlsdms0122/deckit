import * as TOKEN from '../token/index.js';
import * as LAYER from '../layer/index.js';
import * as PLACE from '../place/index.js';

// MARK: - Property
const STYLE = `
    .deckit-surface {
        position: fixed;
        outline: none;
        transition:
            opacity var(--deckit-enter-fade) var(--deckit-enter-curve),
            transform var(--deckit-enter) var(--deckit-enter-curve),
            background-color var(--deckit-press-fade) var(--deckit-press-curve);
    }
    .deckit-surface[data-material] {
        background-color: color-mix(in srgb, var(--deckit-elevated) var(--deckit-glass), transparent);
    }
    .deckit-surface[data-side='bottom'] { transform-origin: top left; }
    .deckit-surface[data-side='top'] { transform-origin: bottom left; }
    .deckit-surface[data-side='right'] { transform-origin: top left; }
    .deckit-surface[data-side='left'] { transform-origin: top right; }
    .deckit-surface[data-state='closed'] {
        opacity: 0;
        pointer-events: none;
        transition:
            opacity var(--deckit-exit-fade) var(--deckit-exit-curve),
            transform var(--deckit-exit) var(--deckit-exit-curve);
    }
    .deckit-surface[data-state='closed'][data-side='bottom'] { transform: translateY(-6px) scale(.96); }
    .deckit-surface[data-state='closed'][data-side='top'] { transform: translateY(6px) scale(.96); }
    .deckit-surface[data-state='closed'][data-side='right'] { transform: translateX(-6px) scale(.96); }
    .deckit-surface[data-state='closed'][data-side='left'] { transform: translateX(6px) scale(.96); }
    /* Glass stands where it is as it comes and goes: its material is laid by the shell, a frame apart from it. */
    .deckit-surface[data-state='closed'][data-material] { transform: none; }
    .deckit-surface[data-still],
    .deckit-surface[data-still] * { transition: none; }
    .deckit-backdrop { position: fixed; left: 0; top: 0; width: 100%; height: 100%; }
`;
// What is presented over the page, bottom first.
const stack = [];
// The layer under what is presented, while an element of it is: a press outside it on the page lands there, over the
// page and its web pages too. It lies over the page alone where the overlay is laid wider, so a press past the page
// reaches what is there.
let backdrop = null;
let overlayDocument = null;
// Whether a key is being heard now: what a key opens or closes does not move.
let isKeyed = false;

// MARK: - Initializer
// MARK: - Public
// Presses and keys are heard in the page and in its overlay. On pointerdown, so a control that cancels the mouse
// events after it (a resize handle) still dismisses what is presented. Keys are the top one's first, in the capture
// phase, before the page sees them. The keyboard moving between the page and its overlay is no blur.
function start() {
    const [page, overlay] = LAYER.windows();
    overlayDocument = overlay.document;
    watch(page);
    heed(overlay);
    overlay.addEventListener('pointerdown', dismissOutside, true);
    overlay.addEventListener('keydown', route, true);
    overlay.addEventListener('blur', unfocused);
    overlay.addEventListener('wheel', dismissWheeledOutside, true);
    // A box placed while the overlay was not laid yet, or laid elsewhere, is placed again once it is.
    overlay.addEventListener('resize', placeAgain);
    LAYER.whenMoved(() => {
        fitBackdrop();
        placeAgain();
    });
}

// What is presented is heard in one more document of the page's, as in the page: a window's content.
function watch(each) {
    heed(each);
    each.addEventListener('pointerdown', dismissOutside, true);
    each.addEventListener('keydown', route, true);
    each.addEventListener('blur', unfocused);
    each.addEventListener('focus', () => keepKeyboard(overlayDocument));
    each.addEventListener('scroll', dismissScrolledAway, true);
    each.addEventListener('resize', () => {
        dismissTransient();
        fitBackdrop();
        placeAgain();
    });
}

// Presents over the page: `element` (optional) on a layer of its own, placed by `anchor`, `rect`, `point` or `beside`
// (`fit` as PLACE.place has it), with the focus and the keyboard the page has.
// - A press outside it and what it hangs from dismisses it, then the next one down, until one holds the press. A
//   `modal` one holds every press.
// - A key goes to `onKey` first; one it does not take (it returns falsy) that is Escape dismisses it.
// - A `transient` one is also dismissed by a scroll outside it, a resize and the keyboard leaving the page and its
//   overlay. One that stays through a resize is placed again, against what it hangs from where that is now.
// - Dismissing calls `onDismiss`; `close()` plays the exit, none where it is `still`, takes the element away and
//   gives the focus back to what had it in the overlay as it was presented. It comes in by the `enter` spring and
//   leaves by the `exit` one. What a key presents or closes comes and goes at once.
function present({
    element = null,
    anchor = null,
    rect = null,
    point = null,
    beside = null,
    gap = 4,
    fit = false,
    modal = false,
    transient = false,
    contains = () => false,
    still = false,
    onKey = () => false,
    onDismiss,
}) {
    const presented = {
        element,
        modal,
        transient,
        layer: null,
        returns: LAYER.focused(),
        holds: (target) =>
            !!element?.contains(target) || !!anchor?.contains(target) || !!beside?.contains(target) || contains(target),
        onKey,
        dismiss: () => onDismiss(),
        place: () =>
            (anchor || rect || point || beside) && PLACE.place(element, { anchor, rect, point, beside, gap, fit }),
        close: () => close(presented, still || isKeyed),
    };
    stack.push(presented);
    if (element) show(presented, still || isKeyed);
    return presented;
}

// The top of what is presented, or null.
function top() {
    return stack.at(-1) || null;
}

// How much is presented.
function count() {
    return stack.length;
}

// An Escape taken before the page saw it is played again as a keydown where the keyboard is, so what is presented on
// top hears it as it hears any key. Answers whether anything is presented.
function escape() {
    if (!stack.length) return false;
    const target = LAYER.activeElement() || document.body;
    target.dispatchEvent(
        new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', bubbles: true, cancelable: true })
    );
    return true;
}

// Whether a key is being heard now, in the page or a document of its: what a key changes is drawn at once.
function keyed() {
    return isKeyed;
}

// MARK: - Private
// The element arrives from its closed state: laid out closed first, or both states land in one style pass. A `still`
// one is in its open state at once.
function show(presented, still) {
    const { element } = presented;
    if (!backdrop) {
        backdrop = LAYER.add(Object.assign(document.createElement('div'), { className: 'deckit-backdrop' }));
        fitBackdrop();
    }
    element.classList.add('deckit-surface');
    if (!element.hasAttribute('tabindex')) element.tabIndex = -1;
    element.dataset.state = 'closed';
    element.toggleAttribute('data-still', still);
    presented.layer = LAYER.add(element);
    presented.place();
    void element.offsetHeight;
    element.dataset.state = 'open';
    void element.offsetHeight;
    element.removeAttribute('data-still');
    presented.layer.focus();
}

function close(presented, still) {
    const index = stack.indexOf(presented);
    if (index < 0) return;
    stack.splice(index, 1);
    const { element, layer, returns } = presented;
    if (!element) return;
    if (!stack.some((each) => each.element)) {
        backdrop?.remove();
        backdrop = null;
    }
    const active = element.ownerDocument.activeElement;
    if (element.contains(active)) {
        if (returns?.isConnected) returns.focus();
        else active.blur();
    }
    element.dataset.state = 'closed';
    // It fades out as it moves away, both by the `exit` spring, so it is gone once its fade is over.
    const length = still ? 0 : TOKEN.MOTION.exit.fade;
    if (length) setTimeout(() => element.dataset.state === 'closed' && layer.remove(), length);
    else layer.remove();
}

// A key is heard from its keydown until the turn after it, what its listeners did meanwhile included.
function heed(view) {
    view.addEventListener(
        'keydown',
        () => {
            isKeyed = true;
            setTimeout(() => (isKeyed = false));
        },
        true
    );
}

function dismissOutside(event) {
    for (const presented of [...stack].reverse()) {
        if (presented.modal || presented.holds(event.target)) return;
        presented.dismiss();
    }
}

function route(event) {
    const presented = stack.at(-1);
    if (!presented) return;
    if (presented.onKey(event)) {
        event.preventDefault();
        event.stopPropagation();
    } else if (event.key === 'Escape') {
        event.preventDefault();
        event.stopPropagation();
        presented.dismiss();
    }
}

// The keyboard the page takes goes on to what is presented over it, where the focus was in it.
function keepKeyboard(document) {
    if (stack.some((presented) => presented.element?.contains(document.activeElement))) LAYER.take();
}

// A box placed against something that scrolled away points at nothing.
function dismissScrolledAway(event) {
    for (const presented of [...stack].reverse()) {
        if (presented.transient && !presented.element?.contains(event.target)) presented.dismiss();
    }
}

// The wheel turned over the overlay outside what is presented would scroll the page under it.
function dismissWheeledOutside(event) {
    if (!stack.some((presented) => presented.element?.contains(event.target))) dismissTransient();
}

// The backdrop over the page's own rect in the overlay.
function fitBackdrop() {
    if (!backdrop) return;
    const [page, overlay] = LAYER.windows();
    const { x, y } = LAYER.viewportOf(overlay);
    Object.assign(backdrop.element.style, {
        left: -x + 'px',
        top: -y + 'px',
        width: page.innerWidth + 'px',
        height: page.innerHeight + 'px',
    });
}

function placeAgain() {
    for (const presented of stack) if (presented.element) presented.place();
}

// Those of `among` still presented, all of it unless given.
function dismissTransient(among = [...stack]) {
    for (const presented of [...stack].reverse())
        if (presented.transient && among.includes(presented)) presented.dismiss();
}

// After a frame of the window that lost the keyboard, what was presented as it lost it. An overlay taken off the
// screen draws its next frame once it is laid again, for what is presented then.
function unfocused({ currentTarget: view }) {
    const presented = [...stack];
    view.requestAnimationFrame(() => setTimeout(() => dismissUnfocused(presented)));
}

// Once none of the page's documents has the keyboard: it went to another page or another app.
function dismissUnfocused(presented) {
    if (!LAYER.windows().some(({ document }) => document.hasFocus())) dismissTransient(presented);
}

export { STYLE, start, watch, present, top, count, escape, keyed };
