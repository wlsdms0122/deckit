// Between main and a mod's page, about the Dock: the app mods, those the person keeps there, those running in the
// order they were in front, and a mod as the person opens it.
import * as CHANNEL from '../../deckit/channel/index.js';
import * as MOD_PERMISSION from '../../deckit/permission/index.js';

// Every app mod, asked by a mod with deckit.mods, `[{ id, name, icon, keywords, pinned, running }]` in the Dock's
// order: `pinned` whether the person keeps it in the Dock, `running` whether it runs now.
export const list = CHANNEL.pageToMain('deckit-shell:dock-list', {}, { reply: true, guard: MOD_PERMISSION.MODS });
// The icon of any mod that loads, app or not, asked by any mod, since an icon names a mod and grants nothing: as `list`
// answers an app's, '' for one with none or an id that names no mod that loads.
export const icon = CHANNEL.pageToMain(
    'deckit-shell:dock-icon',
    { id: 'string' },
    { reply: true, guard: CHANNEL.GUARD.MOD }
);
// The mods the person keeps in the Dock, asked by a mod with deckit.mods; and keeping one there or taking it out,
// refused for a mod that is no app.
export const pinned = CHANNEL.pageToMain('deckit-shell:dock-pinned', {}, { reply: true, guard: MOD_PERMISSION.MODS });
export const setPinned = CHANNEL.pageToMain(
    'deckit-shell:dock-set-pinned',
    { id: 'string', pinned: 'boolean' },
    { reply: true, guard: MOD_PERMISSION.MODS }
);
// The ids of the app mods running, asked by a mod with deckit.mods: the one in front first, each after in the order it
// was last in front, then those never in front, in the order they launched.
export const recent = CHANNEL.pageToMain('deckit-shell:dock-recent', {}, { reply: true, guard: MOD_PERMISSION.MODS });
// A mod as the person opens it from the Dock, asked by a mod with deckit.mods: it launches when it does not run, and
// its windows come in front when it does. Refused for a mod that is no app.
export const open = CHANNEL.pageToMain(
    'deckit-shell:dock-open',
    { id: 'string' },
    { reply: true, guard: MOD_PERMISSION.MODS }
);
