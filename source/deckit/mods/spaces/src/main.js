const { map } = require('./map/map.js');

const COMMAND = 'toggle';
const INTERFACE = 'status-bar/items';

// The spaces of the world in the status bar: the mod's item, declared in its manifest, names the space the shown seat
// is in, and under it the map of every space. What it knows of the spaces is the shell's to tell (`shell.spaces`), so
// the item says the name only while a screen stands.
class Spaces {
    // The status bar's exports, while it is connected.
    bar = null;
    // What the mod sets of its item, or null for the item as declared.
    item = null;
    // The map, while it is attached.
    view = null;

    start(deckit) {
        deckit.exports.register({
            connect: () => ({
                runCommand: async (id) => {
                    if (id !== COMMAND) throw new Error(`Spaces has no command ${id}`);
                    if (!this.view) throw new Error('no screen shows the spaces now');
                    this.view.toggle();
                },
            }),
        });
        deckit.dependencies.onConnect(INTERFACE, (connected) => {
            this.bar = connected;
            this.tell();
            return () => (this.bar = null);
        });
    }

    attach(shell) {
        this.view = map(shell, {
            onItem: (item) => {
                if (JSON.stringify(item) === JSON.stringify(this.item)) return;
                this.item = item;
                this.tell();
            },
        });
    }

    detach() {
        this.view?.end();
        this.view = null;
        this.item = null;
        this.tell();
    }

    // The bar holds what the mod set of its item, or the item as declared.
    tell() {
        if (!this.bar) return;
        const told = this.item ? this.bar.set(this.item) : this.bar.remove();
        told.catch((error) => console.error('[spaces] the item is not set', error));
    }
}

module.exports = Spaces;
