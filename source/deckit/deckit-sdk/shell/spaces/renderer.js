import * as CHANNEL from '../../deckit/channel/index.js';
import * as REQUEST from '../../deckit/request/index.js';
import * as DECLARED from './protocol.js';

// MARK: - Property
// What each argument of a member is, by its name: why it is not that, or ''.
const ARGUMENTS = Object.freeze({
    space: (value) => (typeof value === 'string' ? '' : 'a space is the string of its id'),
    name: (value) => (typeof value === 'string' && value !== '' ? '' : 'a name is a string that is not empty'),
    background: (value) =>
        value === null || (typeof value === 'string' && CSS.supports('color', value))
            ? ''
            : 'a background is null or a colour as CSS writes one',
    spaces: (value) =>
        Array.isArray(value) && value.every((id) => typeof id === 'string') && new Set(value).size === value.length
            ? ''
            : "spaces is an array of the spaces' ids, each once",
    window: (value) => (Number.isSafeInteger(value) ? '' : 'a window is its id, an integer'),
});

// MARK: - Initializer
// MARK: - Public
// The spaces in a mod's page, its channels bound with `channels`: `mod` is the mod's id, `granted` the permissions it
// holds, and `deliver(name, run)` runs what the mod gave, as the handle tells a mod.
function createSpaces({ mod, granted, channels, deliver }) {
    // MARK: - Property
    const PROTOCOL = CHANNEL.bindAll(channels, DECLARED);
    const listeners = new Set(); // what hears a change
    let watched = false; // whether main was asked to tell each change

    // MARK: - Initializer
    PROTOCOL.changed.handle(() => {
        for (const listener of [...listeners]) deliver('spaces.onChange()', listener);
    });

    // MARK: - Public
    // `shell.spaces` for the lifecycle whose scope is `scope`, `request` making each of its requests as the handle
    // guards them, every member guarded by deckit.spaces (protocol.js). Each request resolves to the spaces once what it
    // does is done, `[{ id, name, background, seats, windows }]` in their order: `list()`; `add(name)`; `remove(space)`;
    // `rename(space, name)`; `setBackground(space, background)`; `reorder(spaces)`; `go(space)`, which takes the seat
    // the mod acts for there; and `moveWindow(window, space)`. `size()` resolves to `{ width, height }` of the desktop
    // each space is. A request is refused NOT_PERMITTED, then INVALID_ARGUMENT for an argument that is not what it
    // takes, then as main refuses it. `onChange(listener)` hears each change of the spaces and of that size, with
    // nothing said of it, and answers its off, cut with `scope`; it throws its refusal: NOT_PERMITTED, then
    // INVALID_ARGUMENT for a listener that is no function, then ENDED once `scope` is cut. No member says which seat a
    // press came from.
    function forScope(scope, { request }) {
        const asked = (name, channel, names, part = 'spaces') => {
            const sent = request(`spaces.${name}`, { guard: channel.guard }, (...args) =>
                channel
                    .invoke(Object.fromEntries(names.map((each, at) => [each, args[at] ?? null])))
                    .then((answer) => answer[part])
            );
            return (...args) => {
                const denied = REQUEST.deniedOf({ mod, granted, guard: channel.guard }, {});
                const problem = names.map((each, at) => ARGUMENTS[each](args[at] ?? null)).find(Boolean);
                if (denied || !problem) return sent(...args);
                return Promise.reject(REQUEST.refusal('call', 'INVALID_ARGUMENT', `spaces.${name}: ${problem}`));
            };
        };
        return Object.freeze({
            list: asked('list', PROTOCOL.read, []),
            size: asked('size', PROTOCOL.read, [], 'size'),
            add: asked('add', PROTOCOL.add, ['name']),
            remove: asked('remove', PROTOCOL.remove, ['space']),
            rename: asked('rename', PROTOCOL.rename, ['space', 'name']),
            setBackground: asked('setBackground', PROTOCOL.setBackground, ['space', 'background']),
            reorder: asked('reorder', PROTOCOL.reorder, ['spaces']),
            go: asked('go', PROTOCOL.go, ['space']),
            moveWindow: asked('moveWindow', PROTOCOL.moveWindow, ['window', 'space']),
            onChange: (listener) => heard(listener, scope),
        });
    }

    // MARK: - Private
    function heard(listener, scope) {
        const denied = REQUEST.deniedOf({ mod, granted, guard: PROTOCOL.watch.guard }, {});
        if (denied) throw REQUEST.refusal('call', 'NOT_PERMITTED', denied);
        if (typeof listener !== 'function')
            throw REQUEST.refusal('call', 'INVALID_ARGUMENT', 'spaces.onChange: listener is no function');
        if (scope.isCut)
            throw REQUEST.refusal('call', 'ENDED', 'spaces.onChange: the lifecycle it was made for has ended');
        listeners.add(listener);
        if (!watched) {
            watched = true;
            PROTOCOL.watch.invoke().catch((error) => console.warn('[deckit] the spaces are not told', error));
        }
        return scope.add(() => listeners.delete(listener));
    }

    return { forScope };
}

export { createSpaces };
