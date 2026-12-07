// A native module's wire as main's binding (deckit-electron/main-process/native.js) speaks it, to the fixture module
// the core's tests drive (DeckitKitFixture), built first, through the exchanges they share: the lines the binding
// writes and those it reads are each exchange's, in order; what the module logs and emits is heard; a call fails as
// the module fails it, its kind with it; the module ends itself once the binding closes its end; and what was asked of
// a module asked to end rejects ENDED. The loader (main-process/loader.js) runs the fixture as a mod's module: started
// once in a run, called, what it emits and asks of the page heard, refused ENDED and launched anew once its process is
// killed, and disposed and ended at the run's end. Each process started is ended. Exits 1 with a line for each check
// that failed. The binding and the loader are ES modules, so they are imported as such.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');
const { isDeepStrictEqual } = require('util');

const CORE = path.join(__dirname, '..', '..', 'deckit');
const SCRATCH = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
const EXCHANGE = path.join(CORE, 'deckit-kit', 'Tests', 'DeckitKitTests', 'Exchange');
const NAMES = ['answer', 'emit', 'fail', 'page', 'block', 'dispose'];

// The binding is a file of a package, which requires Node's modules as Electron's main process runs it. The loader's
// files require Electron, of which they use nothing here.
globalThis.require = Object.assign((name) => (name === 'electron' ? {} : require(name)), { cache: require.cache });

async function main() {
    const swift = ['--quiet', '--package-path', CORE, '--scratch-path', SCRATCH, '--product', 'DeckitKitFixture'];
    execFileSync('swift', ['build', ...swift], { stdio: 'inherit' });
    const bin = execFileSync('swift', ['build', '--show-bin-path', ...swift], { encoding: 'utf8' }).trim();
    const fixture = path.join(bin, 'DeckitKitFixture');
    const { spawnModule } = await import(
        pathToFileURL(path.join(CORE, 'deckit-electron', 'main-process', 'native.js')).href
    );
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${JSON.stringify(seen)}`);
    };
    const same = (a, b) => isDeepStrictEqual(a, b);
    const until = async (condition) => {
        for (let tries = 0; tries < 1000 && !condition(); tries++) await new Promise((done) => setTimeout(done, 10));
        return condition();
    };
    const refusalOf = (promise) =>
        promise.then(
            () => 'fulfilled',
            (error) => `${error.kind} ${error.message}`
        );

    // The fixture started with what it heard: its trace, its log, what it emitted, and its stream's end. The page
    // answers what `answers` holds, in order.
    const started = () => {
        const heard = { trace: [], log: [], emitted: [], answers: [], ended: 0 };
        const module = spawnModule(fixture, {
            log: (line) => heard.log.push(line),
            emit: (name, args) => heard.emitted.push({ name, args }),
            page: () => heard.answers.shift(),
            ended: () => heard.ended++,
            trace: (side, envelope) => heard.trace.push({ [side]: JSON.parse(JSON.stringify(envelope)) }),
        });
        return { module, heard };
    };
    const ended = async ({ module }) => {
        module.end(0);
        await module.exited;
    };

    // Each exchange: does what each line the app writes asks, the page answering from the exchange, and hears its
    // lines.
    for (const name of NAMES) {
        const running = started();
        const { module, heard } = running;
        const lines = fs
            .readFileSync(path.join(EXCHANGE, `${name}.jsonl`), 'utf8')
            .split('\n')
            .filter(Boolean)
            .map((line) => JSON.parse(line));
        heard.answers = lines.filter(({ app }) => app && app.channel === undefined).map(({ app }) => app.value);
        for (const { app } of lines) {
            if (app?.channel === 'start') await module.start(app.body);
            if (app?.channel === 'call') await module.call(app.body.method, app.body.args).catch(() => {});
            if (app?.channel === 'dispose') await module.dispose();
        }
        check(`the binding speaks the ${name} exchange's lines`, same(heard.trace, lines), heard.trace);
        const logged = { block: 'the main thread is blocked past', dispose: 'disposed' }[name];
        if (logged)
            check(
                `the module logs "${logged}"`,
                await until(() => heard.log.some((line) => line.startsWith(logged))),
                heard.log
            );
        if (name === 'emit')
            check('what the module emits is heard', same(heard.emitted, [{ name: 'told', args: ['a', 1] }]), heard);
        await ended(running);
    }

    const failing = started();
    await failing.module.start({ id: 'fixture', data: '/fixture/data' });
    const refusal = await refusalOf(failing.module.call(['fail'], []));
    check('a call fails as the module fails it, its kind with it', /^NAME .*cannot be a name/.test(refusal), refusal);
    await ended(failing);

    const closing = started();
    await closing.module.start({ id: 'fixture', data: '/fixture/data' });
    closing.module.close();
    const exit = await closing.module.exited;
    check('the module ends itself once the binding closes its end', same(exit, { code: 0, signal: null }), exit);
    check('its stream ended once', closing.heard.ended === 1, closing.heard.ended);

    const ending = started();
    await ending.module.start({ id: 'fixture', data: '/fixture/data' });
    const blocked = refusalOf(ending.module.call(['block'], []));
    ending.module.end(500);
    const asked = await blocked;
    check('what was asked of a module asked to end rejects ENDED', asked.startsWith('ENDED'), asked);
    const signal = (await ending.module.exited).signal;
    check('a module asked to end ends by SIGTERM', signal === 'SIGTERM', signal);
    check('its stream ended once', ending.heard.ended === 1, ending.heard.ended);

    // The loader: the mod's folder holds the fixture, its page shown in a window that is open.
    const { createLoader } = await import(
        pathToFileURL(path.join(CORE, 'deckit-electron', 'main-process', 'loader.js')).href
    );
    const { createFolder } = await import(pathToFileURL(path.join(CORE, 'deckit-electron', 'mod', 'folder.js')).href);
    const executable = fs.realpathSync(fixture);
    const logged = [];
    const LOADER = createLoader({
        LOG: { info: (line) => logged.push(line), error: (line) => logged.push(line) },
        FOLDER: createFolder(),
        windowShowing: () => ({ isClosed: () => false }),
    });
    const mod = { id: 'fixture', folder: path.dirname(executable), data: '/fixture/data', pageOf: () => ({}) };
    const emitted = [];
    const handed = (relative) => ({ emit: (name, ...args) => emitted.push({ relative, name, args }) });
    let changes = 0;
    LOADER.onChange(() => changes++);
    // The fixture's processes running now.
    const processes = () =>
        execFileSync('ps', ['-axo', 'pid=,command='], { encoding: 'utf8' })
            .split('\n')
            .map((line) => line.trim().split(/\s+(.*)/))
            .filter(([, command]) => command === executable)
            .map(([pid]) => Number(pid));
    const name = path.basename(executable);
    const [first, second] = await Promise.all([
        LOADER.start(mod, name, handed),
        LOADER.start(mod, `./${name}`, handed),
    ]);
    check(
        'the loader starts an executable as a module, its methods answered',
        same(first, second) && first.path === name && first.methods.some((method) => same(method, ['deep', 'answer'])),
        first
    );
    const once = processes();
    check('it starts once in a run however many ask', once.length === 1, once);
    check('it runs', LOADER.statusOf('fixture').running === true, LOADER.statusOf('fixture'));
    const echo = await LOADER.call('fixture', name, ['answer'], [1]);
    check('its methods are called', same(echo, { echo: [1], id: 'fixture', data: '/fixture/data' }), echo);
    await LOADER.call('fixture', name, ['emit'], []);
    check('what it emits reaches its page', same(emitted, [{ relative: name, name: 'told', args: ['a', 1] }]), emitted);
    const closed = await LOADER.call('fixture', name, ['closed'], []);
    check("what it asks of its page's window is answered", closed === false, closed);

    const pending = refusalOf(LOADER.call('fixture', name, ['block'], []));
    const before = changes;
    process.kill(once[0], 'SIGKILL');
    const killed = await pending;
    check('a call of a module whose process ends unasked rejects ENDED', killed.startsWith('ENDED'), killed);
    check(
        'it is told, and the module runs no more',
        (await until(() => changes > before)) && LOADER.statusOf('fixture').running === false,
        LOADER.statusOf('fixture')
    );
    const unstarted = await refusalOf(LOADER.call('fixture', name, ['answer'], []));
    check('it is not started then', unstarted.startsWith('NOT_STARTED'), unstarted);
    await LOADER.start(mod, name, handed);
    const relaunched = processes();
    check(
        'the next start launches it anew',
        relaunched.length === 1 && relaunched[0] !== once[0] && LOADER.statusOf('fixture').running === true,
        relaunched
    );

    await LOADER.ended(mod, { within: 1000 });
    check(
        "at its run's end it is disposed",
        logged.some((line) => line === `fixture ${name}: disposed`),
        logged
    );
    check('and its process has ended', processes().length === 0, processes());
    check(
        'it runs no more and leaves nothing pending',
        LOADER.statusOf('fixture').running === false && same(LOADER.restartPending(), []),
        [LOADER.statusOf('fixture'), LOADER.restartPending()]
    );
    for (const pid of processes()) process.kill(pid, 'SIGKILL');

    if (failed.length) {
        for (const line of failed) console.error(line);
        process.exit(1);
    }
    console.log(`ok: ${count} native module checks`);
}

// A question left unanswered keeps nothing running, so the checks would end without a word.
let finished = false;
process.on('exit', (code) => {
    if (finished || code) return;
    console.error('FAIL the native module checks did not finish: something asked was never answered');
    process.exitCode = 1;
});

main().then(
    () => (finished = true),
    (error) => {
        console.error(error);
        process.exit(1);
    }
);
