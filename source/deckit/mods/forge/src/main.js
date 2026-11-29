const { matchFields } = require('deckit-sdk/match');
const { runs } = require('./runs/runs.js');

// The settings that say where forge is, handed to the main process together.
const PLACES = ['forge', 'forgeConfig'];

// The forge daemons, for the mods that use `forge/instances`: it starts, stops and restarts them, holds the token each
// hands the process that starts it, and runs forge's operations on them. Starting, stopping and restarting a daemon
// are commands too, run from the exports for its id. It has no view.
class Forge {
    async start(deckit, { mainProcess }) {
        const forge = await mainProcess.start('main-process/forge.js');

        // Where forge is, as `deckit/configuration` says: read once it is connected, and again as one changes.
        deckit.dependencies.onConnect('deckit/configuration', async (configuration) => {
            let places = null;
            await configuration.onChange((key, value) => {
                if (!places || !PLACES.includes(key)) return;
                places = { ...places, [key]: value };
                return forge.use(places);
            });
            places = await configuration.values();
            await forge.use(places);
        });

        // An instance not given is `default`. A run is the dispatching mod's (runs.js).
        const dispatched = runs(forge);
        deckit.exports.register('forge/instances', {
            connect: (connection) => ({
                instances: () => forge.instances(),
                instance: (instance) => forge.instance(instance),
                start: (instance) => forge.start(instance),
                stop: (instance) => forge.stop(instance),
                restart: (instance) => forge.restart(instance),
                log: (lines, { instance } = {}) => forge.log(instance, lines),
                call: (operation, args, { instance } = {}) => {
                    if (operation === 'workflow.dispatch')
                        throw new Error('call() does not dispatch: use dispatch(path, inputs)');
                    return forge.call(instance, operation, args);
                },
                dispatch: (path, inputs, { instance, onRun } = {}) =>
                    dispatched.dispatch(connection, instance, path, inputs, onRun),
                runSchedule: (id, { instance, onRun } = {}) => dispatched.runSchedule(connection, instance, id, onRun),
                run: (id, { onRun } = {}) => dispatched.run(connection, id, onRun),
            }),
            disconnect: (connection) => dispatched.forget(connection),
        });

        // The commands its manifest declares to `deckit/commands`, each answering nothing. The one arg each takes is a
        // instance, completed from the instances there are.
        const commands = {
            start: async ({ instance }) => {
                await forge.start(instance);
            },
            stop: async ({ instance }) => {
                await forge.stop(instance);
            },
            restart: async ({ instance }) => {
                await forge.restart(instance);
            },
        };
        deckit.exports.register({
            connect: () => ({
                runCommand: (id, args) => {
                    if (!Object.hasOwn(commands, id)) throw new Error(`Forge has no command ${id}`);
                    return commands[id](args ?? {});
                },
                completeCommand: (_id, _param, partial) => instancesFor(partial),
            }),
        });

        // The instances there are, each with its state, ranked for `partial` by name.
        async function instancesFor(partial) {
            const { instances } = await forge.instances();
            const candidates = instances.map((entry) => ({
                value: entry.name,
                title: entry.name,
                hint: !entry.up ? 'Stopped' : entry.authority ? 'Running' : 'Started elsewhere',
            }));
            if (!partial.trim()) return candidates;
            return candidates
                .map((candidate) => ({
                    candidate,
                    found: matchFields([{ text: candidate.title, name: true }], partial),
                }))
                .filter(({ found }) => found)
                .sort((left, right) => right.found.tier - left.found.tier || right.found.score - left.found.score)
                .map(({ candidate }) => candidate);
        }
    }
}

module.exports = Forge;
