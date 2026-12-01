// Between main and a mod's page, about the apps: which there are, which are open and which ask for attention, the order
// they were last in front, an app as the person opens it, and an app quit.
import * as CHANNEL from '../../deckit/channel/index.js';
import * as MOD_PERMISSION from '../../deckit/permission/index.js';

// Every app mod, asked by a mod with deckit.mods, `[{ id, name, icon, keywords, open, attention }]` in the mods'
// order: `open` whether it has a normal window open, `attention` whether it asks for the local seat's attention.
export const list = CHANNEL.pageToMain('deckit-shell:apps-list', {}, { reply: true, guard: MOD_PERMISSION.MODS });
// The icon of any mod that loads, app or not, asked by any mod, since an icon names a mod and grants nothing: as `list`
// answers an app's, '' for one with none or an id that names no mod that loads.
export const icon = CHANNEL.pageToMain(
    'deckit-shell:apps-icon',
    { id: 'string' },
    { reply: true, guard: CHANNEL.GUARD.MOD }
);
// The ids of the app mods open, asked by a mod with deckit.mods: the one in front first, each after in the order it
// was last in front, then those never in front, in the order they opened.
export const recent = CHANNEL.pageToMain('deckit-shell:apps-recent', {}, { reply: true, guard: MOD_PERMISSION.MODS });
// An app as the person opens it, asked by a mod with deckit.mods: it launches when it does not run, and its windows
// come in front when it does, or its didOpen() with none open. Refused for a mod that is no app.
export const open = CHANNEL.pageToMain(
    'deckit-shell:apps-open',
    { id: 'string' },
    { reply: true, guard: MOD_PERMISSION.MODS }
);
// An app quit, asked by a mod with deckit.mods: the end of its run asked, as deckit's quit asks it. Refused for a mod
// that is no app.
export const quit = CHANNEL.pageToMain(
    'deckit-shell:apps-quit',
    { id: 'string' },
    { reply: true, guard: MOD_PERMISSION.MODS }
);
// The page is told each change of what `list` or `recent` answers from now on.
export const watch = CHANNEL.pageToMain('deckit-shell:apps-watch', {}, { reply: true, guard: MOD_PERMISSION.MODS });
// What `list` or `recent` answers changed: answered once the page's every listener heard it.
export const changed = CHANNEL.mainToPage('deckit-shell:apps-changed', { reply: true });
