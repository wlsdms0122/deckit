// Between main and a native mod's process, about the surfaces it shows: each a view of the process the app lays where
// a window's content or a region holds it, known by the id of the window that holds it.

import * as CHANNEL from '../../deckit/channel/index.js';

// The surface is drawn: `carrier` how the app shows it ('layer'), and what that carrier needs, `context` the id of the
// layer's context under 'layer'.
export const show = CHANNEL.pageToMain(
    'deckit-shell:surface-show',
    { id: 'number', carrier: 'string', context: 'number?' },
    { guard: CHANNEL.GUARD.MOD }
);
// `{ id, width, height, scale }`: its size in points and scale, as the window or region lays it.
export const size = CHANNEL.mainToPage('deckit-shell:surface-size');
// `{ id, seat, event }`: a pointer or key event in the surface's points, from a seat; answers `{ taken }`, whether
// the content took a key down.
export const input = CHANNEL.mainToPage('deckit-shell:surface-input', { reply: true });
// `{ key, count }`: the count the reader of the surface's content sealed, as what it reads changes.
export const reading = CHANNEL.pageToMain(
    'deckit-shell:surface-reading',
    { id: 'number', reading: 'object' },
    { guard: CHANNEL.GUARD.MOD }
);
// `{ id, call }`: what the reader of the surface's content answers `call`, a call of a page's reader, as its text;
// null where nothing reads it.
export const read = CHANNEL.mainToPage('deckit-shell:surface-read', { reply: true });
// `{ id, seat, ref, act, value }`: press, set the value of, or focus a ref of the surface for a seat; answers once done.
export const act = CHANNEL.mainToPage('deckit-shell:surface-act', { reply: true });
// The cursor over the surface, by its name.
export const cursor = CHANNEL.pageToMain(
    'deckit-shell:surface-cursor',
    { id: 'number', cursor: 'string' },
    { guard: CHANNEL.GUARD.MOD }
);
