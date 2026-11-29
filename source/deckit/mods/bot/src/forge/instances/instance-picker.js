const { matchFields } = require('deckit-sdk/match');

// The forge instance the Forge views show, one for all of them: each instance is a daemon of its own, and there may be
// many. It is chosen from a pop-up button in the title bar, each instance marked with its state, or by a command.
// The chosen instance is asked about as often as the views ask about it; the list less often.
const CURRENT_MS = 3000;
const LIST_MS = 15000;

const instancePicker = ({ shell, deckit, forge, onChange }) => {
    const { ui } = shell;
    const store = deckit.storage.values;
    let instance = store.get('instance', null) || 'default';
    let instances = [{ name: instance, checking: true }]; // until the first answer
    let timers = [];
    let asked = 0;

    const stateOf = (entry) =>
        entry.checking ? 'checking' : !entry.up ? 'stopped' : entry.authority ? 'running' : 'started elsewhere';
    // Drawn in the ink's custom property, so it follows the surface it is on (glass in the select's menu).
    const dot = (entry) => {
        const ink = entry.checking ? 'muted' : entry.up ? 'ok-ink' : 'alert-ink';
        return ui.iconOf(`<circle cx="12" cy="12" r="5" style="fill: var(--deckit-${ink})"/>`, {
            size: 14,
            color: 'none',
        });
    };
    const button = ui.select({ options: [], value: instance, onChange: (name) => choose(name) });
    button.element.title = 'Forge instance';
    const paint = () => {
        button.setOptions(
            instances.map((entry) => ({ value: entry.name, label: entry.name, icon: dot(entry), hint: stateOf(entry) }))
        );
        button.set(instance);
    };

    const choose = (name) => {
        if (name === instance) return;
        instance = name;
        store.set('instance', name);
        paint();
        onChange(name);
    };

    // What an instance is now, as asked here or by a view that showed it, so the two never disagree.
    const told = (entry) => {
        instances = instances.map((each) => (each.name === entry.name ? entry : each));
        paint();
    };
    // An instance that could not be asked about is not running, as the views say.
    const unknown = (name) => ({ name, up: false, authority: false });

    // The instances there are now; one chosen that is gone gives way to the main one.
    const load = async () => {
        const mine = ++asked;
        const answer = await forge.instances().catch(() => null);
        if (mine !== asked) return instances;
        if (!answer) {
            for (const entry of instances) if (entry.checking) told(unknown(entry.name));
            return instances;
        }
        instances = answer.instances || [];
        if (!instances.some((entry) => entry.name === instance)) choose(answer.main);
        paint();
        return instances;
    };
    const loadCurrent = async () => {
        const mine = asked;
        const name = instance;
        const entry = await forge.instance(name).catch(() => unknown(name));
        if (mine !== asked || name !== instance) return;
        told(entry);
    };
    paint();

    return {
        element: button.element,
        current: () => instance,
        choose,
        told,
        show: () => {
            load();
            for (const timer of timers) clearInterval(timer);
            timers = [setInterval(loadCurrent, CURRENT_MS), setInterval(load, LIST_MS)];
        },
        hide: () => {
            for (const timer of timers) clearInterval(timer);
            timers = [];
        },
        // Whether `name` is an instance there is, asked again.
        exists: async (name) => (await load()).some((entry) => entry.name === name),
        // The instances there are, as values of a command's arg, each with its state, ranked for `partial` by name.
        candidates: async (partial) => {
            const listed = (await load()).map((entry) => ({
                value: entry.name,
                title: entry.name,
                hint: stateOf(entry),
                keywords: [],
            }));
            if (!partial.trim()) return listed;
            return listed
                .map((candidate) => ({
                    candidate,
                    found: matchFields([{ text: candidate.title, name: true }], partial),
                }))
                .filter(({ found }) => found)
                .sort((left, right) => right.found.tier - left.found.tier || right.found.score - left.found.score)
                .map(({ candidate }) => candidate);
        },
    };
};

module.exports = { instancePicker };
