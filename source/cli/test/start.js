// Deckit.app, put together from the archive the last build left, started in the background with data of its own that
// is thrown away, and a client of it (devtools.js). The folders it is given, and the WebKit stores that came while it
// ran, go as the process exits.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync, execSync, spawn } = require('child_process');

const root = path.join(__dirname, '..', '..', '..');
const APP = require(path.join(root, 'source', 'cli', 'app.js'));
const { launch } = require('./launch.js');
const { connect } = require('./devtools.js');
const driver = require('./driver.js');
const native = require(path.join(root, 'source', 'cli', 'native.js'));
const { electronApp } = require(path.join(root, 'source', 'cli', 'electron.js'));

// The WebKit stores there before the first start: every other one is a start's.
let stored = null;

// An app's bundle identifier.
function bundleOf(app) {
    const plist = path.join(app, 'Contents', 'Info.plist');
    return execFileSync('plutil', ['-extract', 'CFBundleIdentifier', 'raw', plist], { encoding: 'utf8' }).trim();
}

function listing(folder) {
    return fs.existsSync(folder) ? fs.readdirSync(folder) : [];
}

// `seed({ data, files, app, host })` writes what the app finds as it starts, for the host given; `shots` is where the
// client's pictures go, `log` the app's log, `port` its main process's inspector's, and `limit` how long the process
// may run, in ms. What the app was started with and the client's calls, with `endCore()`, which kills the app's core
// as a crash would, `logged()`, the app's log so far, `home`, the app's folder, `id`, the id it runs under, `stop()`
// and `host`, the app's: `electron`, or `swift`, the native app, driven through its driver socket (driver.js) on
// `port`.
function start({ seed, shots, log, port, limit, host = 'electron' }) {
    if (host === 'swift') return startNative({ seed, shots, log, port, limit });
    const archive = APP.builtArchive();
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'deckit-test-app-'));
    const data = fs.mkdtempSync(path.join(os.tmpdir(), 'deckit-test-data-'));
    // The folder of files has the same name every run: a page draws the name, and how wide it is drawn decides what
    // fits beside it.
    const held = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'deckit-test-files-')));
    const files = path.join(held, 'deckit-test-files');
    fs.mkdirSync(files);
    // WebKit keeps what the app's pages store for the app that runs it, Electron's, under an id the data folder's own:
    // the stores that came while the app ran are its, and go with its folders.
    const stores = path.join(os.homedir(), 'Library', 'WebKit', bundleOf(electronApp()), 'WebsiteDataStore');
    const before = (stored ??= new Set(listing(stores)));
    process.on('exit', () => {
        for (const made of [folder, data, held]) fs.rmSync(made, { recursive: true, force: true });
        for (const store of listing(stores))
            if (!before.has(store)) fs.rmSync(path.join(stores, store), { recursive: true, force: true });
    });
    APP.assemble(archive, folder);
    seed({ data, files, app: folder });
    const app = launch({ app: folder, data, port, log, limit });
    const module = path.join(fs.realpathSync(folder), 'deckit', 'deckit-web.node');
    const devtools = connect({ port, shots, module });
    // The app may name its folder through /private: the core is matched by the end of its path.
    const endCore = () => execSync(`pkill -9 -f -- '${path.basename(folder)}/deckit/deckit$'`);
    const logged = () => (fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '');
    // The id the app runs under, as its configuration makes it of the data folder.
    process.env.DECKIT_DATA = data;
    const { id } = require(path.join(folder, 'config', 'config.js')).config;
    const stop = () => {
        devtools.close();
        app.stop();
    };
    return { ...devtools, endCore, logged, home: path.join(data, 'deckit'), data, files, id, stop, host: 'electron' };
}

// The native app, made from the archive (native.js), started as a child that is never the active app, ended with
// the test's process.
function startNative({ seed, shots, log, port, limit }) {
    const bundle = native.make();
    const folder = path.join(bundle, 'Contents', 'Resources');
    const base = process.env.DECKIT_TEST_FOLDER || os.tmpdir();
    const data = fs.mkdtempSync(path.join(base, 'deckit-test-data-'));
    const held = fs.realpathSync(fs.mkdtempSync(path.join(base, 'deckit-test-files-')));
    const files = path.join(held, 'deckit-test-files');
    fs.mkdirSync(files);
    seed({ data, files, app: folder, host: 'swift' });
    const devtools = driver.connect({ port, shots });
    const output = fs.openSync(log, 'w');
    const env = { ...process.env, DECKIT_DATA: data, DECKIT_INACTIVE: '1', DECKIT_DRIVER: String(port) };
    const app = spawn(path.join(bundle, 'Contents', 'MacOS', 'Deckit'), [], { env, stdio: ['ignore', output, output] });
    const stop = () => {
        devtools.close();
        if (app.exitCode !== null || app.signalCode !== null) return;
        app.kill('SIGTERM');
        spawn('sh', ['-c', `sleep 5; kill -9 ${app.pid} 2>/dev/null`], { detached: true, stdio: 'ignore' }).unref();
    };
    process.on('exit', () => {
        stop();
        for (const made of [data, held]) fs.rmSync(made, { recursive: true, force: true });
    });
    for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => process.exit(1));
    setTimeout(() => {
        console.error(`[test] still running after ${limit} ms: ended`);
        process.exit(1);
    }, limit).unref();
    const logged = () => (fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '');
    process.env.DECKIT_DATA = data;
    const { id } = require(path.join(folder, 'config', 'config.js')).config;
    return { ...devtools, logged, home: path.join(data, 'deckit'), data, files, id, stop, host: 'swift' };
}

module.exports = { start };
