const { switcher } = require('./switcher/switcher.js');
const { apps } = require('./apps/apps.js');

// The quick switcher: each mod to show and the actions mods set through its exports, `setActions(actions)`, in a
// window of its own over whichever app is in front, opened from any of them by its key. The window is the list, which
// the kit's quick pick draws over the page. Beside it, Control-Tab goes through the apps running (apps/apps.js).
class Switcher {
    // The list in its window, which attach makes, for the commands to reach while it is attached.
    list = null;
    // The apps gone through on Control-Tab, which attach makes.
    apps = null;

    // The commands its manifest declares to `deckit/commands`, run from the exports for its id. `show` opens the list
    // attach made, and one run while there is none says so.
    start(deckit) {
        const commands = {
            show: () => {
                if (!this.list) throw new Error('Switcher has no window to open');
                return this.list.show();
            },
        };
        deckit.exports.register({
            connect: () => ({
                runCommand: async (id) => {
                    if (!Object.hasOwn(commands, id)) throw new Error(`Switcher has no command ${id}`);
                    await commands[id]();
                },
            }),
        });
    }

    attach(shell, deckit) {
        const given = new Map(); // connection -> the actions its mod set
        // The owners of deckit/notifications and deckit/commands, each while one is connected.
        let notifications = null;
        let commands = null;
        deckit.dependencies.onConnect('deckit/notifications', (connected) => {
            notifications = connected;
            return () => (notifications = null);
        });
        deckit.dependencies.onConnect('deckit/commands', (connected) => {
            commands = connected;
            return () => (commands = null);
        });
        this.list = switcher(shell, deckit, given, {
            notifications: () => notifications,
            commands: () => commands,
        });
        const list = this.list;
        this.apps = apps(shell, { busy: () => list.isOpen() });
        deckit.exports.register('switcher/actions', {
            connect: (connection) => ({
                setActions: (actions) => {
                    given.set(connection, actions);
                },
            }),
            disconnect: (connection) => given.delete(connection),
        });
    }

    detach() {
        this.list?.end();
        this.list = null;
        this.apps?.end();
        this.apps = null;
    }
}

module.exports = Switcher;
