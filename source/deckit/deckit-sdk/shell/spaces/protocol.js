// Between main and the page of a mod with deckit.spaces, about the spaces, each a desktop, and what is in each. A
// seat is named by the id it is told under to a mod with deckit.seats, a window by the number the shell gives it.
import * as CHANNEL from '../../deckit/channel/index.js';
import * as SPACES_PERMISSION from './model/permission.js';

const guard = SPACES_PERMISSION.SPACES;

// The spaces: `{ spaces }`, in their order, each `{ id, name, background, seats, windows }`: `background` a colour as
// CSS writes one, or null for the shell's own; `seats` the ids of the seats in it, in the order they sat; `windows`
// the normal windows in it, in the order they opened, each `{ id, mod, frame }`; and `{ size }`, `{ width, height }`
// of the desktop each space is. Every other request answers the same once what it does is done.
export const read = CHANNEL.pageToMain('deckit-shell:spaces-read', {}, { reply: true, guard });
// The page is told each change of what `read` answers from now on.
export const watch = CHANNEL.pageToMain('deckit-shell:spaces-watch', {}, { reply: true, guard });
// A space named `name`, its background the shell's own, last in the order.
export const add = CHANNEL.pageToMain('deckit-shell:spaces-add', { name: 'string' }, { reply: true, guard });
// The space `space` removed, its windows and seats gone to the space before it, or after it where it is first:
// refused NOT_FOUND for an id no space has, REFUSED where it is the one space there is.
export const remove = CHANNEL.pageToMain('deckit-shell:spaces-remove', { space: 'string' }, { reply: true, guard });
// The space `space` named `name`: refused NOT_FOUND for an id no space has.
export const rename = CHANNEL.pageToMain(
    'deckit-shell:spaces-rename',
    { space: 'string', name: 'string' },
    { reply: true, guard }
);
// The space `space` with the background `background`, or the shell's own with null: refused NOT_FOUND for an id no
// space has.
export const setBackground = CHANNEL.pageToMain(
    'deckit-shell:spaces-set-background',
    { space: 'string', background: 'string?' },
    { reply: true, guard }
);
// The spaces in the order of `spaces`, their ids: refused NOT_FOUND where it does not hold every space's id once.
export const reorder = CHANNEL.pageToMain('deckit-shell:spaces-reorder', { spaces: 'array' }, { reply: true, guard });
// The seat the mod acts for, the local seat where it acts for none, gone to the space `space`: refused NOT_FOUND for
// an id no space has.
export const go = CHANNEL.pageToMain('deckit-shell:spaces-go', { space: 'string' }, { reply: true, guard });
// The normal window `window` put in the space `space`, its frame kept: refused NOT_FOUND for an id no space has or no
// normal window open has.
export const moveWindow = CHANNEL.pageToMain(
    'deckit-shell:spaces-move-window',
    { window: 'integer', space: 'string' },
    { reply: true, guard }
);
// What `read` answers changed: answered once the page's every listener heard it.
export const changed = CHANNEL.mainToPage('deckit-shell:spaces-changed', { reply: true });
