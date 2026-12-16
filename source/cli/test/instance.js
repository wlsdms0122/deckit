// The native app's one instance on a data folder, its restart and its quit, each on Deckit.app started in the
// background with data of its own that is thrown away, through its driver socket: a second instance on the folder
// ends and the first still answers; a restart brings back an app that answers on the same port with a new process;
// after a quit by the driver and after SIGTERM no process of the app or of a mod's module is left. Electron's launcher
// holds one instance by Electron's own lock and is not driven here. The folders are made under DECKIT_TEST_FOLDER
// where that is set. Exits 1 with a line for each check that failed.

const fs = require('fs');
const net = require('net');
const os = require('os');
const path = require('path');
const { execFileSync, spawn } = require('child_process');

const root = path.join(__dirname, '..', '..', '..');
const native = require(path.join(root, 'source', 'cli', 'native.js'));
const { seed } = require('./scenario.js');

const args = process.argv.slice(2);
const at = args.indexOf('--port');
const PORT = at < 0 ? 9335 : Number(args[at + 1]);
const ANSWER = 10000;

const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function until(read, ms) {
    for (const end = Date.now() + ms; Date.now() < end; await pause(200)) {
        const value = await read();
        if (value) return value;
    }
    return null;
}

// The driver's end: each app that connects becomes the one called.
function driverServer(port) {
    const state = { socket: null, connections: 0, last: 0, waiting: new Map() };
    const server = net.createServer((made) => {
        state.socket = made;
        state.connections++;
        made.setEncoding('utf8');
        let buffered = '';
        made.on('data', (data) => {
            buffered += data;
            for (let end; (end = buffered.indexOf('\n')) >= 0; buffered = buffered.slice(end + 1)) {
                const answer = JSON.parse(buffered.slice(0, end));
                state.waiting.get(answer.id)?.(answer);
            }
        });
        made.on('close', () => {
            for (const resolve of state.waiting.values()) resolve({ error: 'the app has gone' });
        });
    });
    server.listen(port, '127.0.0.1');
    const call = (kind, fields = {}) => {
        const to = state.socket;
        if (!to || to.destroyed) return Promise.resolve({ error: 'no app connected' });
        const id = ++state.last;
        return new Promise((resolve) => {
            const timer = setTimeout(() => state.waiting.get(id)?.({ error: `${kind} answered nothing` }), ANSWER);
            state.waiting.set(id, (answer) => {
                clearTimeout(timer);
                state.waiting.delete(id);
                resolve(answer);
            });
            to.write(JSON.stringify({ id, kind, ...fields }) + '\n');
        });
    };
    return { state, call, close: () => server.close() };
}

const alive = (pid) => {
    try {
        process.kill(pid, 0);
        return true;
    } catch {
        return false;
    }
};

// The processes whose arguments name the data folder: a mod's module is started with paths in it.
const left = (data) => {
    try {
        return execFileSync('pgrep', ['-f', data], { encoding: 'utf8' }).trim().split('\n').filter(Boolean);
    } catch {
        return [];
    }
};

async function main() {
    const report = [];
    const check = (name, ok, detail = '') => report.push({ name, ok: !!ok, detail });
    const bundle = native.make();
    const app = path.join(bundle, 'Contents', 'Resources');
    const binary = path.join(bundle, 'Contents', 'MacOS', 'Deckit');
    const base = fs.realpathSync(process.env.DECKIT_TEST_FOLDER || os.tmpdir());
    const data = fs.mkdtempSync(path.join(base, 'deckit-instance-data-'));
    const held = fs.mkdtempSync(path.join(base, 'deckit-instance-files-'));
    const files = path.join(held, 'deckit-test-files');
    fs.mkdirSync(files);
    seed({ data, files, app });
    const log = fs.openSync(path.join(base, 'deckit-instance-log.txt'), 'w');
    const env = { ...process.env, DECKIT_DATA: data, DECKIT_INACTIVE: '1', DECKIT_DRIVER: String(PORT) };
    const launch = () => spawn(binary, [], { env, stdio: ['ignore', log, log] });
    const driver = driverServer(PORT);
    const processOf = async () => (await driver.call('process')).value ?? null;
    const answering = (connections) =>
        until(async () => driver.state.connections >= connections && (await processOf()), 30000);
    const ended = (child) =>
        child.exitCode !== null || child.signalCode !== null
            ? Promise.resolve(child.exitCode)
            : new Promise((resolve) => child.once('exit', (code) => resolve(code)));
    const started = [];
    try {
        const first = launch();
        started.push(first.pid);
        const firstId = await answering(1);
        check('instance: the first instance answers the driver', firstId === first.pid, `${firstId} ${first.pid}`);
        await until(async () => ((await driver.call('pages')).value ?? []).length > 0, 30000);

        const second = launch();
        started.push(second.pid);
        const code = await Promise.race([ended(second), pause(10000).then(() => 'still running')]);
        check('instance: a second instance on the same data folder ends', code === 0, `${code}`);
        check(
            'instance: the first still answers once the second ended',
            (await processOf()) === first.pid && driver.state.connections === 1,
            `connections ${driver.state.connections}`
        );

        await driver.call('restart');
        const backId = await answering(2);
        started.push(backId);
        check(
            'instance: a restart brings back an app on the same port with a new process',
            backId && backId !== first.pid,
            `before ${first.pid}, after ${backId}`
        );
        check('instance: the restarted app left its first process', !!(await until(() => !alive(first.pid), 10000)));
        await until(async () => ((await driver.call('pages')).value ?? []).length > 0, 30000);
        const modules = left(data).filter((pid) => !started.includes(Number(pid)));

        await driver.call('quit');
        const quit = await until(() => !alive(backId) && left(data).length === 0, 15000);
        check(
            'instance: after a quit by the driver no process of the app or of a mod module is left',
            quit,
            `modules before ${modules.length}, left ${left(data).join(' ')}, app ${alive(backId)}`
        );

        const last = launch();
        started.push(last.pid);
        const lastId = await answering(3);
        check('instance: an app started again after the quit answers', lastId === last.pid, `${lastId} ${last.pid}`);
        await until(async () => ((await driver.call('pages')).value ?? []).length > 0, 30000);
        last.kill('SIGTERM');
        const termed = await until(() => !alive(last.pid) && left(data).length === 0, 15000);
        check(
            'instance: after SIGTERM no process of the app or of a mod module is left',
            termed,
            `left ${left(data).join(' ')}, app ${alive(last.pid)}`
        );
        check('instance: SIGTERM quits as a quit does, by its code', last.exitCode === 0, `${last.exitCode}`);
    } finally {
        for (const pid of started) if (pid && alive(pid)) process.kill(pid, 'SIGKILL');
        driver.close();
        for (const made of [data, held]) fs.rmSync(made, { recursive: true, force: true });
    }
    for (const { name, ok, detail } of report)
        console.log(`${ok ? 'ok' : 'FAIL'} ${name}${detail ? ': ' + detail : ''}`);
    const failed = report.filter(({ ok }) => !ok).length;
    console.log(`[instance] ${report.length - failed}/${report.length}`);
    process.exit(failed ? 1 : 0);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
