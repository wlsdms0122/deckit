import * as CHANNEL from '../../deckit/channel/index.js';
import * as REQUEST from '../../deckit/request/index.js';
import * as DECLARED from './protocol.js';

// MARK: - Property
// MARK: - Initializer
// MARK: - Public
// The apps in a mod's page, its channels bound with `channels`: `mod` is the mod's id, `granted` the permissions it
// holds, and `deliver(name, run)` runs what the mod gave, as the handle tells a mod.
function createApps({ mod, granted, channels, deliver }) {
    // MARK: - Property
    const PROTOCOL = CHANNEL.bindAll(channels, DECLARED);
    const listeners = new Set(); // what hears a change
    let watched = false; // whether main was asked to tell each change

    // MARK: - Initializer
    PROTOCOL.changed.handle(() => {
        for (const listener of [...listeners]) deliver('mods.onChange()', listener);
    });

    // MARK: - Public
    // `shell.mods` for the lifecycle whose scope is `scope`, `request` making each of its requests as the handle guards
    // them: `icon(id)`, the icon of any mod, open to every mod, and, for a mod with deckit.mods, `list()`, every app
    // mod, `recent()`, the apps running, the one in front first, each after in the order it was last in front,
    // `open(id)`, an app as the person opens it, `quit(id)`, an app's run asked to end, and `onChange(listener)`, which
    // hears each change of what `list()` or `recent()` answers, with nothing said of it, and answers its off, cut with
    // `scope`. It throws its refusal: NOT_PERMITTED, then INVALID_ARGUMENT for a listener that is no function, then
    // ENDED once `scope` is cut.
    function forScope(scope, { request }) {
        const named = [['id', 'string']];
        return Object.freeze({
            list: request('mods.list', { guard: PROTOCOL.list.guard }, () => PROTOCOL.list.invoke()),
            icon: request('mods.icon', { guard: PROTOCOL.icon.guard, signature: named }, (id) =>
                PROTOCOL.icon.invoke({ id })
            ),
            recent: request('mods.recent', { guard: PROTOCOL.recent.guard }, () => PROTOCOL.recent.invoke()),
            open: request('mods.open', { guard: PROTOCOL.open.guard, signature: named }, (id) =>
                PROTOCOL.open.invoke({ id })
            ),
            quit: request('mods.quit', { guard: PROTOCOL.quit.guard, signature: named }, (id) =>
                PROTOCOL.quit.invoke({ id })
            ),
            onChange: (listener) => heard(listener, scope),
        });
    }

    // MARK: - Private
    function heard(listener, scope) {
        const denied = REQUEST.deniedOf({ mod, granted, guard: PROTOCOL.watch.guard }, {});
        if (denied) throw REQUEST.refusal('call', 'NOT_PERMITTED', denied);
        if (typeof listener !== 'function')
            throw REQUEST.refusal('call', 'INVALID_ARGUMENT', 'mods.onChange: listener is no function');
        if (scope.isCut)
            throw REQUEST.refusal('call', 'ENDED', 'mods.onChange: the lifecycle it was made for has ended');
        listeners.add(listener);
        if (!watched) {
            watched = true;
            PROTOCOL.watch.invoke().catch((error) => console.warn('[deckit] the apps are not told', error));
        }
        return scope.add(() => listeners.delete(listener));
    }

    return { forScope };
}

export { createApps };
