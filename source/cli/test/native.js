// A native module's wire as main's binding (deckit-electron/main-process/native.js) speaks it, to the fixture module
// the core's tests drive (DeckitKitFixture), built first, through the exchanges they share: the lines the binding
// writes and those it reads are each exchange's, in order; what the module logs and emits is heard; a call fails as
// the module fails it, its kind with it; the module ends itself once the binding closes its end; and what was asked of
// a module asked to end rejects ENDED. Each process started is ended. Exits 1 with a line for each check that failed. The
// binding is an ES module, so it is imported as such.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');
const { isDeepStrictEqual } = require('util');

const CORE = path.join(__dirname, '..', '..', 'deckit');
const SCRATCH = path.join(__dirname, '..', '..', '..', '.build', 'core-test');
const EXCHANGE = path.join(CORE, 'deckit-kit', 'Tests', 'DeckitKitTests', 'Exchange');
const NAMES = ['answer', 'emit', 'fail', 'page', 'block', 'dispose'];

// The binding is a file of a package, which requires Node's modules as Electron's main process runs it.
globalThis.require = require;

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
