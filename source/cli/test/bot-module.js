// The Bot's native module (mods/bot/native/Bot), built first, run on stand-ins for llmemory: small scripts that print
// fixed JSON for the arguments they are given and record them, one that prints no JSON, one that fails, and one that
// is not there. The folder is made under DECKIT_TEST_FOLDER where that is set. Exits 1 with a line for each check
// that failed.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');

const CORE = path.join(__dirname, '..', '..', 'deckit');
const SCRATCH = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
const PRODUCT = 'bot-Bot';
const NOT_SERVING = 'Bot is not serving the brain: its settings are not read yet, or the mod has stopped';

// The binding is a file of a package, which requires Node's modules as Electron's main process runs it.
globalThis.require = require;

const json = (value) => JSON.stringify(value);
// The same value, an object's keys in any order: the module's objects come with their keys sorted.
const sorted = (value) =>
    Array.isArray(value)
        ? value.map(sorted)
        : value && typeof value === 'object'
          ? Object.fromEntries(
                Object.keys(value)
                    .sort()
                    .map((key) => [key, sorted(value[key])])
            )
          : value;
const same = (first, second) => json(sorted(first)) === json(sorted(second));

// A stand-in llmemory at `file`: it records its arguments, a line each, in `record` and prints by its second one.
function standIn(file, record) {
    const script = [
        '#!/bin/sh',
        `for each in "$@"; do printf '%s\\n' "$each"; done > '${record}'`,
        'case "$2" in',
        `search) echo '{"rows":[{"id":"a"}]}' ;;`,
        `list) echo '[{"id":"old","edited_at":1},{"id":"new","edited_at":3},{"id":"none"}]' ;;`,
        `stats) echo '{"total":3,"axes":[["work",2],["home",1]]}' ;;`,
        `get) echo '[{"id":"a","body":"x"}]' ;;`,
        `neighbors) echo '[{"id":"b"}]' ;;`,
        'esac',
    ];
    fs.writeFileSync(file, script.join('\n') + '\n', { mode: 0o755 });
}

async function main() {
    const swift = ['--quiet', '--package-path', CORE, '--scratch-path', SCRATCH, '--product', PRODUCT];
    execFileSync('swift', ['build', ...swift], { stdio: 'inherit' });
    const bin = execFileSync('swift', ['build', '--show-bin-path', ...swift], { encoding: 'utf8' }).trim();
    const { spawnModule } = await import(
        pathToFileURL(path.join(CORE, 'deckit-electron', 'main-process', 'native.js')).href
    );
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${json(seen)}`);
    };
    const rejection = async (promise) => {
        try {
            await promise;
            return null;
        } catch (error) {
            return error.message;
        }
    };

    const root = fs.mkdtempSync(path.join(process.env.DECKIT_TEST_FOLDER || os.tmpdir(), 'bot-module-'));
    const at = (...names) => path.join(root, ...names);
    const record = at('argv.txt');
    const ranWith = () => (fs.existsSync(record) ? fs.readFileSync(record, 'utf8').split('\n').slice(0, -1) : null);
    standIn(at('llmemory'), record);
    fs.writeFileSync(at('no-json'), '#!/bin/sh\necho hello\n', { mode: 0o755 });
    fs.writeFileSync(at('fails'), '#!/bin/sh\necho "the first line" >&2\necho "the second" >&2\nexit 3\n', {
        mode: 0o755,
    });
    fs.mkdirSync(at('brain'));
    fs.mkdirSync(at('other'));
    const home = at('brain');

    const asked = [];
    const module = spawnModule(path.join(bin, PRODUCT), {
        log: (line) => process.stderr.write(`${line}\n`),
        emit: () => {},
        page: async (member, args) => {
            asked.push([member, ...args]);
            return null;
        },
    });
    await module.start({ id: 'bot', data: root });
    const call = (method, ...args) => module.call(method.split('.'), args);
    const tail = ['--json', '--home', home, '--'];

    let seen = await rejection(call('brain.axes'));
    check('a brain call before use tells it is not serving', seen === NOT_SERVING, seen);

    const given = { llmemory: at('llmemory'), brain: home };
    seen = await call('use', given);
    check('use answers true for a first configuration', seen === true, seen);
    seen = await call('use', given);
    check('use answers false for the same one', seen === false, seen);

    seen = await call('brain.search', '  hello  ', 5, 'work');
    check('search answers the rows', json(seen) === json([{ id: 'a' }]), seen);
    seen = ranWith();
    check(
        'search runs with its limit and axis',
        json(seen) === json(['query', 'search', '--limit', '5', '--axis', 'work', ...tail, 'hello']),
        seen
    );
    fs.rmSync(record);
    seen = await call('brain.search', '   ');
    check('an empty search answers none and runs nothing', json(seen) === json([]) && !ranWith(), [seen, ranWith()]);
    await call('brain.search', 'x', 900);
    seen = ranWith();
    check('search holds its limit to 50', seen?.[3] === '50', seen);

    seen = await call('brain.list', 'work', 2);
    check('list answers the last edited first', json(seen?.map((row) => row.id)) === json(['new', 'old']), seen);
    seen = ranWith();
    check(
        'list runs with its axis',
        json(seen) === json(['query', 'list', '--verbose', '--axis', 'work', ...tail]),
        seen
    );

    seen = await call('brain.axes');
    const axes = {
        total: 3,
        axes: [
            { name: 'work', count: 2 },
            { name: 'home', count: 1 },
        ],
    };
    check('axes answers the total and each axis', same(seen, axes), seen);
    seen = ranWith();
    check('axes runs stats', json(seen) === json(['query', 'stats', ...tail]), seen);

    seen = await call('brain.get', 'a');
    check('get answers the note', same(seen, { id: 'a', body: 'x' }), seen);
    seen = ranWith();
    check('get runs with the id', json(seen) === json(['query', 'get', '--verbose', ...tail, 'a']), seen);

    seen = await call('brain.related', 'a');
    check('related answers the neighbours', json(seen) === json([{ id: 'b' }]), seen);
    seen = ranWith();
    check(
        'related runs with the id',
        json(seen) === json(['query', 'neighbors', '--id', 'a', '--k', '8', ...tail]),
        seen
    );

    seen = await rejection(call('brain.get', '../x'));
    check('a bad id is refused', seen === 'bad note id: ../x', seen);
    seen = await rejection(call('brain.list', '1x'));
    check('a bad axis is refused', seen === 'bad axis: 1x', seen);

    seen = await call('use', { llmemory: at('llmemory'), brain: at('other') });
    check('use answers true for a changed one', seen === true, seen);
    await call('brain.axes');
    seen = ranWith();
    check('a changed one runs on its folder', seen?.[4] === at('other'), seen);

    await call('use', { llmemory: at('llmemory'), brain: '' });
    seen = await rejection(call('brain.axes'));
    check('an empty folder is told', seen === "the brain's folder is not set: give it in Settings", seen);
    await call('use', { llmemory: at('llmemory'), brain: 'brain' });
    seen = await rejection(call('brain.axes'));
    check('a folder not full is told', seen === "the brain's folder is not a full path: brain", seen);
    await call('use', { llmemory: 'bin/llmemory', brain: home });
    seen = await rejection(call('brain.axes'));
    check(
        'a command not full is told',
        seen === 'the llmemory command is not a name or a full path: bin/llmemory',
        seen
    );

    await call('use', { llmemory: at('no-json'), brain: home });
    seen = await rejection(call('brain.axes'));
    check('a stand-in that prints no JSON is told', seen === 'llmemory answered something that is not JSON', seen);
    await call('use', { llmemory: at('fails'), brain: home });
    seen = await rejection(call('brain.axes'));
    check('a failure tells its first line of standard error', seen === 'the first line', seen);
    await call('use', { llmemory: at('missing'), brain: home });
    seen = await rejection(call('brain.axes'));
    check('one that cannot start is told', seen?.startsWith('llmemory could not be run: ') === true, seen);

    await module.dispose();
    module.close();
    await module.exited;
    check('the page is asked nothing', json(asked) === json([]), asked);
    fs.rmSync(root, { recursive: true, force: true });

    for (const line of failed) console.error(line);
    console.log(`bot-module: ${count - failed.length}/${count} passed`);
    process.exit(failed.length ? 1 : 0);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
