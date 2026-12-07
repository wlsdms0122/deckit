// MARK: - Property
// MARK: - Initializer
// MARK: - Public
// A native module's process, on the wire deckit-wire names (Envelope, ModuleChannel): `executable` spawned in a process
// group of its own with a fourth stdio pipe, a socket pair, as its descriptor 3 (`DECKIT_CHANNEL=3`), an envelope a
// JSON line each way. Its stdout and stderr go to `log(line)` a line each. `emit(name, args)` hears what it emits,
// `page(member, args)` answers its asks of the window its mod's page is in, and `ended()` hears once that its stream
// ended: its end closing, ours, or a line that is not an envelope or longer than `limit` bytes. Then what was asked
// and not answered rejects ENDED. `trace(side, envelope)` sees each envelope as written ('app') or read ('module').
function spawnModule(
    executable,
    { environment = {}, limit = 16 << 20, log = () => {}, emit = () => {}, page, ended = () => {}, trace = () => {} }
) {
    const { spawn } = require('child_process');
    const child = spawn(executable, [], {
        detached: true,
        env: { ...environment, DECKIT_CHANNEL: '3' },
        stdio: ['ignore', 'pipe', 'pipe', 'pipe'],
    });
    const channel = child.stdio[3];
    const waiting = new Map(); // id -> { resolve, reject }
    let next = 1;
    let over = false;
    const exited = new Promise((resolve) => {
        child.on('exit', (code, signal) => resolve({ code, signal }));
        child.on('error', (error) => {
            log(error.message);
            resolve({ code: null, signal: null });
            channel.destroy();
        });
    });

    const send = (envelope) => {
        if (over) return;
        trace('app', envelope);
        channel.write(JSON.stringify(envelope) + '\n');
    };
    const ask = (name, body) =>
        new Promise((resolve, reject) => {
            if (over) return reject(refusal('ENDED', 'the module has ended'));
            const id = next++;
            waiting.set(id, { resolve, reject });
            send({ channel: name, body, id });
        });
    const answer = (id, work) =>
        Promise.resolve()
            .then(work)
            .then(
                (value) => send({ id, value: value ?? null }),
                (error) => send({ id, error: { message: String(error?.message ?? error), kind: error?.kind ?? null } })
            );
    const heard = (envelope) => {
        trace('module', envelope);
        const { channel: name, body, id } = envelope;
        if (name === 'emit' && id === undefined) return emit(body?.name, body?.args ?? []);
        if (name === 'page' && id !== undefined) return answer(id, () => page(body?.member, body?.args ?? []));
        if (name !== undefined) {
            if (id !== undefined) answer(id, () => Promise.reject(new Error(`no channel ${name}`)));
            return;
        }
        const asked = waiting.get(id);
        if (!asked) return;
        waiting.delete(id);
        if (envelope.error === undefined) asked.resolve(envelope.value ?? null);
        else asked.reject(refusal(envelope.error?.kind ?? undefined, envelope.error?.message ?? 'failed'));
    };

    channel.on('error', () => {});
    channel.on('close', () => {
        if (over) return;
        over = true;
        for (const { reject } of waiting.values()) reject(refusal('ENDED', 'the module has ended'));
        waiting.clear();
        ended();
    });
    linesOf(channel, { limit }, (line) => {
        let envelope = null;
        try {
            envelope = JSON.parse(line);
        } catch {}
        if (!envelope || typeof envelope !== 'object' || Array.isArray(envelope)) return channel.destroy();
        heard(envelope);
    });
    linesOf(child.stdout, { tail: true }, log);
    linesOf(child.stderr, { tail: true }, log);

    return {
        pid: child.pid,
        // Starts the module with its mod's id and data folder; answers `{ methods }`, the path of each method.
        start: ({ id, data }) => ask('start', { id, data }),
        call: (method, args) => ask('call', { method, args }),
        dispose: () => ask('dispose', null),
        // Closes our end: the module reads the end of its stream and ends.
        close: () => channel.destroy(),
        // Asks the process's group to end with SIGTERM, and ends it with SIGKILL after `grace` ms.
        end(grace) {
            signal(child.pid, 'SIGTERM');
            setTimeout(() => signal(child.pid, 'SIGKILL'), grace).unref();
        },
        // Once the process has ended: `{ code, signal }`.
        exited,
    };
}

// MARK: - Private
function refusal(kind, message) {
    return Object.assign(new Error(message), kind ? { kind } : {});
}

function signal(pid, name) {
    try {
        process.kill(-pid, name);
    } catch {}
}

// Each whole line of `stream`, an empty line none, and with `tail` what follows the last line end once it ends. A line
// longer than `limit` bytes destroys the stream.
function linesOf(stream, { limit = Infinity, tail = false }, listener) {
    let rest = '';
    stream.setEncoding('utf8');
    stream.on('data', (chunk) => {
        const lines = (rest + chunk).split('\n');
        rest = lines.pop();
        for (const line of lines) {
            if (Buffer.byteLength(line) > limit) return stream.destroy();
            if (line) listener(line);
        }
        if (Buffer.byteLength(rest) > limit) stream.destroy();
    });
    if (tail) stream.on('end', () => rest && listener(rest));
}

export { spawnModule };
