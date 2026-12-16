// The Forge mod (mods/forge/src/main.js) completes the instance of its commands from the instances there are, ranked by
// the SDK's matching (deckit-sdk/match). Exits 1 with a line for each check that failed.
const path = require('path');

const DECKIT = path.join(__dirname, '..', '..', 'deckit');
const Forge = require(path.join(DECKIT, 'mods', 'forge', 'src', 'main.js'));

async function main() {
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${JSON.stringify(seen)}`);
    };
    // The commands' instance, completed on the exports for its id.
    const registered = new Map(); // interface, or '' for its id -> what was registered
    const instances = [
        { name: 'default', up: true, authority: true },
        { name: 'review', up: true, authority: false },
        { name: 'deploy', up: false, authority: false },
    ];
    await new Forge().start(
        {
            dependencies: { onConnect: () => {} },
            exports: {
                register: (...args) => registered.set(args.length > 1 ? args[0] : '', args[args.length - 1]),
            },
        },
        {
            mainProcess: {
                start: async () => ({
                    instances: async () => ({ main: 'default', instances }),
                    on: () => {},
                }),
            },
        }
    );
    const own = registered.get('').connect({});
    const all = await own.completeCommand('start', 'instance', '', {});
    check(
        'every instance for nothing typed, with its state',
        JSON.stringify(all) ===
            JSON.stringify([
                { value: 'default', title: 'default', hint: 'Running' },
                { value: 'review', title: 'review', hint: 'Started elsewhere' },
                { value: 'deploy', title: 'deploy', hint: 'Stopped' },
            ]),
        all
    );
    const typed = (await own.completeCommand('stop', 'instance', 'de', {})).map(({ value }) => value);
    check('the instances found for what is typed', typed.sort().join() === 'default,deploy', typed);
    const one = (await own.completeCommand('restart', 'instance', 'rev', {})).map(({ value }) => value);
    check('only the instances found', one.join() === 'review', one);

    for (const line of failed) console.error(line);
    if (failed.length) process.exit(1);
    console.log(`ok: ${count} forge checks`);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
