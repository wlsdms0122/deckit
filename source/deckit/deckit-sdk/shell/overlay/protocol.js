// Between main and a page the shell draws in, about the page's overlay.
import * as CHANNEL from '../../deckit/channel/index.js';

// The page may open its overlay: answers `{ name }`, the name it opens it by (window.open('', name)), at once. A page
// that lays no content of its own names, on each of these, `id`, the window whose content's overlay it is; that
// overlay is drawn as the window's content is, in a surface of its own, whose id the answer gives as `surface`.
export const open = CHANNEL.pageToMain(
    'deckit-shell:overlay-open',
    { id: 'number?' },
    { reply: true, sync: true, guard: CHANNEL.GUARD.ANY }
);
// What the overlay holds: `shows`, anything drawn, so it is laid over the page; `focused`, an element drawn in it
// holding the focus of its document, the keyboard there or not; `regions`, the rects `{ x, y, width, height }` of what
// is drawn that takes presses, from the overlay's top left; `materials`, `{ material, x, y, width, height,
// cornerRadius, opacity }`, where what is drawn is glass, a material laid under the overlay there at `opacity`, 0 to 1,
// 1 where it is left out.
export const state = CHANNEL.pageToMain(
    'deckit-shell:overlay-state',
    {
        shows: 'boolean',
        focused: 'boolean',
        regions: 'array',
        materials: 'array',
        id: 'number?',
    },
    { guard: CHANNEL.GUARD.ANY }
);
// Where the overlay is laid, `{ x, y, width, height }` from the page's top left: at the page's rect, or wider, so what
// it draws for the page may lie past the page's edges, with `id` where the page named one. Told as it changes.
export const frame = CHANNEL.mainToPage('deckit-shell:overlay-frame');
// The overlay asks for the keyboard its page has, for an element drawn in it that holds the focus.
export const take = CHANNEL.pageToMain('deckit-shell:overlay-take', { id: 'number?' }, { guard: CHANNEL.GUARD.ANY });
