// The Forge's native module (mods/forge/native/Forge), built first, run on a stand-in forge: a script that answers
// `status` from the pid its daemon wrote, serves as a daemon that hands its token on descriptor 3 and sleeps, and
// streams fixed runs for `workflow dispatch`. Its instances are under the test's XDG_CONFIG_HOME, in a folder made
// under DECKIT_TEST_FOLDER where that is set. A daemon it starts it stops. Exits 1 with a line for each check that
// failed.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');

const CORE = path.join(__dirname, '..', '..', 'deckit');
const SCRATCH = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
const PRODUCT = 'forge-Forge';
const NOT_SERVING = 'Forge is not serving: its settings are not read yet, or the mod has stopped';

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
const alive = (pid) => {
    try {
        process.kill(pid, 0);
        return true;
    } catch {
        return false;
    }
};

// A stand-in forge at `file`, keeping what it knows in `root`. Its instance is its last argument. A run's step comes
// in two writes split inside its first character.
function standIn(file, root) {
    const script = [
        '#!/bin/sh',
        `root='${root}'`,
        'for each in "$@"; do instance="$each"; done',
        'case "$1" in',
        'status)',
        '    pid=$(cat "$root/pid-$instance" 2>/dev/null)',
        '    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then echo "{\\"daemon\\":{\\"pid\\":$pid}}"',
        `    else echo '{"daemon":null}'; fi ;;`,
        'serve)',
        '    echo $$ > "$root/pid-$instance"',
        '    echo "serving $instance in $(pwd -P)"',
        '    echo "token-$instance" >&3',
        '    exec 3>&-',
        '    exec sleep 600 ;;',
        'workflow)',
        `    printf '%s\\n' "$FORGE_ACCESS_TOKEN" > "$root/sent"`,
        '    case "$3" in',
        '    taken.yaml)',
        `        echo '{"id":"fc-1","result":{"run_id":"wf-1","path":"taken.yaml","status":"streaming"}}'`,
        '        sleep 0.3',
        `        printf '{"kind":"workflow.event","event":"step.started","run_id":"wf-1","step":"\\354'`,
        '        sleep 0.3',
        `        printf '\\262\\200"}\\n'`,
        `        echo '{"kind":"workflow.event","event":"step.started","run_id":"wf-2","step":"inside"}'`,
        '        sleep 0.3',
        `        echo '{"kind":"workflow.result","result":{"run_id":"wf-1","status":"ok","output":{"verdict":"ok"}}}'`,
        '        ;;',
        '    cut.yaml)',
        `        echo '{"id":"fc-2","result":{"run_id":"wf-3","path":"cut.yaml","status":"streaming"}}' ;;`,
        '    refused.yaml)',
        `        printf 'forge: workflow dispatch: denied by policy\\nmore\\n' >&2`,
        '        exit 6 ;;',
        '    *) exec sleep 30 ;;',
        '    esac ;;',
        'esac',
    ];
    fs.writeFileSync(file, script.join('\n') + '\n', { mode: 0o755 });
}

// The checks that failed, told even where a check throws.
const failed = [];
let count = 0;

async function main() {
    const swift = ['--quiet', '--package-path', CORE, '--scratch-path', SCRATCH, '--product', PRODUCT];
    execFileSync('swift', ['build', ...swift], { stdio: 'inherit' });
    const bin = execFileSync('swift', ['build', '--show-bin-path', ...swift], { encoding: 'utf8' }).trim();
    const { spawnModule } = await import(
        pathToFileURL(path.join(CORE, 'deckit-electron', 'main-process', 'native.js')).href
    );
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

    const root = fs.realpathSync(fs.mkdtempSync(path.join(process.env.DECKIT_TEST_FOLDER || os.tmpdir(), 'forge-')));
    const at = (...names) => path.join(root, ...names);
    standIn(at('forge'), root);
    const instancesFolder = at('config', 'forge');
    fs.mkdirSync(path.join(instancesFolder, 'review'), { recursive: true });
    const places = { forge: at('forge'), forgeConfig: '' };

    // Each run the module emits, and a wait for the run `id` to end.
    const heard = [];
    const listeners = new Set();
    const ended = (id) =>
        new Promise((resolve) => {
            const listener = (run) => {
                if (run.run_id !== id || run.status === 'running') return;
                listeners.delete(listener);
                resolve(run);
            };
            listeners.add(listener);
            setTimeout(() => resolve(null), 10000).unref();
        });
    const spawn = async () => {
        const module = spawnModule(path.join(bin, PRODUCT), {
            environment: { ...process.env, XDG_CONFIG_HOME: at('config') },
            log: (line) => process.stderr.write(`${line}\n`),
            emit: (name, args) => {
                if (name !== 'run') return;
                heard.push(args[0]);
                for (const listener of [...listeners]) listener(args[0]);
            },
            page: async () => null,
        });
        await module.start({ id: 'forge', data: root });
        return module;
    };

    let first = await spawn();
    let call = (method, ...args) => first.call([method], args);
    let pid = null;
    try {
        let seen = await rejection(call('instances'));
        check('a call before use tells it is not serving', seen === NOT_SERVING, seen);
        seen = await call('use', { forge: 'relative/forge', forgeConfig: '' });
        check('use answers null', seen === null, seen);
        seen = await rejection(call('instances'));
        check(
            'a forge command not a name or a full path is refused',
            seen === 'the forge command is not a name or a full path: relative/forge',
            seen
        );
        await call('use', { forge: at('forge'), forgeConfig: 'config.toml' });
        seen = await rejection(call('instances'));
        check(
            'a configuration not a full path is refused',
            seen === "forge's configuration is not a full path: config.toml",
            seen
        );
        await call('use', places);

        const down = (name) => ({
            name,
            up: false,
            daemon: null,
            authority: false,
            controls: { start: true, restart: false, stop: false },
        });
        seen = await call('instances');
        check(
            'the instances are the main one and the folders there are',
            same(seen, { main: 'default', instances: [down('default'), down('review')] }),
            seen
        );
        seen = await call('instance', 'review');
        check('an instance is described', same(seen, down('review')), seen);
        seen = await rejection(call('instance', '../review'));
        check('a bad instance name is refused', seen === 'bad instance name: ../review', seen);
        seen = await rejection(call('call', 'default', 'workflow.dispatch', { path: 'taken.yaml' }, 'person'));
        check(
            'a dispatch without a token is refused',
            seen === 'no token: this daemon was not started from here',
            seen
        );

        seen = await call('start', 'default');
        check('start answers once the daemon handed its token', seen === null, seen);
        const tokenFile = path.join(instancesFolder, 'default', 'admin.token');
        const mode = fs.existsSync(tokenFile) ? fs.statSync(tokenFile).mode & 0o777 : null;
        check('the token is kept in its instance folder, 0600', mode === 0o600, mode?.toString(8));
        check('the token is the line the daemon gave', fs.readFileSync(tokenFile, 'utf8') === 'token-default\n');
        const described = await call('instance', 'default');
        pid = described?.daemon?.pid ?? null;
        check(
            'a daemon started from here is up with its authority',
            described?.up === true &&
                described.authority === true &&
                same(described.controls, {
                    start: false,
                    restart: true,
                    stop: true,
                }),
            described
        );
        seen = await rejection(call('start', 'default'));
        check('a daemon up is not started again', seen === 'forge is already running', seen);

        // The runs, over `workflow dispatch --stream`.
        const dispatch = (file) => call('call', 'default', 'workflow.dispatch', { path: file }, 'person');
        const taken = ended('wf-1');
        seen = await dispatch('taken.yaml');
        check(
            'a dispatch answers once forge has taken the run',
            seen?.run_id === 'wf-1' && seen.path === 'taken.yaml',
            seen
        );
        const sent = fs.readFileSync(at('sent'), 'utf8');
        check('the dispatch sends the token', sent === 'token-default\n', sent);
        seen = await taken;
        check('a run ends as forge says', seen?.status === 'ok' && seen.output?.verdict === 'ok', seen);
        const ofRun = heard.filter((run) => run.run_id === 'wf-1');
        check(
            'a step the run starts is its step, split as it may be',
            ofRun.some((run) => run.step === '검'),
            ofRun
        );
        check('a step of a run it dispatched is not its step', !heard.some((run) => run.step === 'inside'), heard);
        check(
            'each change is heard',
            ofRun.map((run) => run.status).join() === 'running,running,ok',
            ofRun.map((run) => run.status)
        );
        seen = await call('run', 'wf-1');
        check('a run is answered by its id', seen?.status === 'ok', seen);

        const cut = ended('wf-3');
        await dispatch('cut.yaml');
        seen = await cut;
        check(
            'a run whose stream ends first ends failed, unfollowed',
            seen?.status === 'failed' && seen.error?.type === 'unfollowed',
            seen
        );
        seen = await rejection(dispatch('silent.yaml'));
        check('a run forge takes not in time rejects', seen === 'forge took no run in 15s', seen);
        seen = await rejection(dispatch('refused.yaml'));
        check(
            'a run forge did not take rejects with what forge said',
            seen === 'forge: workflow dispatch: denied by policy',
            seen
        );
        seen = await rejection(dispatch('taken.yaml'));
        check(
            'a token forge refused is not sent again',
            seen === 'no token: this daemon was not started from here',
            seen
        );

        // The daemon is in its own session: it outlives the module's process.
        await first.dispose();
        first.close();
        await first.exited;
        check('the daemon outlives the module', pid !== null && alive(pid), pid);

        first = await spawn();
        call = (method, ...args) => first.call([method], args);
        await call('use', places);
        seen = await call('stop', 'default');
        check('stop answers once the daemon is gone', seen === true, seen);
        check('the daemon is gone', pid !== null && !alive(pid), pid);
        seen = await call('instance', 'default');
        check('a daemon stopped is down', seen?.up === false, seen);
        seen = await call('log', 'default');
        check(
            "log reads the daemon's log",
            same(seen, [`serving default in ${path.join(instancesFolder, 'default')}`]),
            seen
        );
        seen = await rejection(call('stop', 'default'));
        check('a daemon down is not stopped', seen === 'forge is not running', seen);
    } finally {
        if (pid !== null && alive(pid)) process.kill(pid, 'SIGTERM');
        await first.dispose().catch(() => {});
        first.close();
        await first.exited;
    }

    for (const line of failed) console.error(line);
    if (failed.length) process.exit(1);
    console.log(`ok: ${count} forge module checks`);
}

main().catch((error) => {
    for (const line of failed) console.error(line);
    console.error(`after ${count} checks:`, error);
    process.exit(1);
});
