// `command` runs forge, and `config` is the config.toml the `default` instance is served with, forge's own in the
// instance's folder when null. `track(child)` is handed each command it runs for an answer, and once `live()` is false
// it starts no daemon. `commands` runs them. `runs` follows each run dispatched to its end, whatever configuration
// comes after. A dispatch is told `by` whom: the mod that asked, which forge records as who dispatched the run.
module.exports = ({ command, config, track, live, commands, runs }) => {
    const { spawn } = require('child_process');
    const os = require('os');
    const path = require('path');
    const fs = require('fs');

    const DEFAULT = 'default';
    const INSTANCE_NAME = /^[a-z0-9][a-z0-9_-]*$/i;
    const INSTANCES_DIR = path.join(process.env.XDG_CONFIG_HOME || path.join(os.homedir(), '.config'), 'forge');
    const instanceHome = (instance) => path.join(INSTANCES_DIR, instance);
    const instanceName = (instance) => {
        const name = String(instance || DEFAULT);
        if (!INSTANCE_NAME.test(name)) throw new Error('bad instance name: ' + name);
        return name;
    };
    const logFile = (instance) => path.join(instanceHome(instance), 'log', 'proc.log');
    // What forge runs in: the instance it is for is given as `--instance`, never taken from this process.
    const environment = async () => {
        const env = await commands.environment();
        delete env.FORGE_INSTANCE;
        delete env.FORGE_SOCKET;
        return env;
    };

    // A daemon's token is kept in its instance's folder, `admin.token`, not in the mod's data folder: whatever runs
    // forge for the person, this mod in any app among them, controls the daemons with it.
    const tokenFile = (instance) => path.join(instanceHome(instance), 'admin.token');

    const writeToken = (instance, token) => {
        try {
            fs.mkdirSync(instanceHome(instance), { recursive: true });
            fs.writeFileSync(tokenFile(instance), token + '\n', { mode: 0o600 });
            fs.chmodSync(tokenFile(instance), 0o600);
        } catch (error) {
            throw new Error(
                'forge is up, but its token could not be kept, so it cannot be controlled from here: ' + error.message
            );
        }
        rejected.delete(instance);
    };

    // A token the daemon refused is not sent again, until a daemon started from here writes another.
    const rejected = new Map();
    const readToken = (instance) => {
        try {
            const token = fs.readFileSync(tokenFile(instance), 'utf8').trim();
            return token && token !== rejected.get(instance) ? token : null;
        } catch {
            return null;
        }
    };

    const dropToken = (instance) => {
        try {
            fs.unlinkSync(tokenFile(instance));
        } catch {}
    };

    const serviceName = (args) => {
        const name = String((args && args.name) || '');
        if (!/^[a-z][a-z0-9_-]*$/i.test(name)) throw new Error('bad service name: ' + name);
        return name;
    };

    const workflowArg = (args, key) => {
        const value = String(args[key] || '');
        if (!value || value.startsWith('-')) throw new Error(`bad workflow ${key}`);
        return value;
    };
    const dispatchArgs = (path, inputs, parameters, origin) => [
        'workflow',
        'dispatch',
        path,
        '--stream',
        '--inputs',
        JSON.stringify(inputs),
        '--parameters',
        JSON.stringify(parameters),
        '--origin',
        JSON.stringify(origin),
    ];

    const FORGE_OPS = new Map(
        Object.entries({
            status: { argv: () => ['status', '--json'], token: false },
            'service.status': { argv: () => ['service', 'status', '--json'], token: true },
            'service.list': { argv: () => ['service', 'list', '--json'], token: true },
            'service.run': { argv: (args) => ['service', 'run', serviceName(args), '--json'], token: true },
            'service.shutdown': { argv: (args) => ['service', 'shutdown', serviceName(args), '--json'], token: true },
            'service.restart': { argv: (args) => ['service', 'restart', serviceName(args), '--json'], token: true },
            'service.reload': { argv: () => ['service', 'reload', '--json'], token: true },
            'service.send': {
                argv: (args) => [
                    'service',
                    'send',
                    serviceName(args),
                    '--payload',
                    JSON.stringify(args.payload ?? {}),
                    '--json',
                ],
                token: true,
            },
            'resource.list': { argv: () => ['resource', 'list', '--json'], token: true },
            'resource.read': {
                argv: (args) => ['resource', 'read', workflowArg(args, 'path'), '--json'],
                token: true,
            },
            'workflow.describe': {
                argv: (args) => ['workflow', 'describe', workflowArg(args, 'path'), '--json'],
                token: true,
            },
            'workflow.active': { argv: () => ['workflow', 'active', '--json'], token: true },
            'workflow.cancel': {
                argv: (args) => ['workflow', 'cancel', workflowArg(args, 'run_id'), '--json'],
                token: true,
            },
            'workflow.dispatch': {
                argv: (args, by) => {
                    return dispatchArgs(
                        workflowArg(args, 'path'),
                        args.inputs || {},
                        { source: by },
                        { kind: 'manual', id: by }
                    );
                },
                token: true,
                follows: true,
            },
            'schedule.list': { argv: () => ['schedule', 'list', '--json'], token: true },
            'schedule.create': {
                argv: (args) => {
                    const argv = [
                        'schedule',
                        'create',
                        '--json',
                        '--workflow',
                        workflowArg(args, 'workflow'),
                        '--inputs',
                        JSON.stringify(args.inputs || {}),
                    ];
                    for (const key of ['every', 'at', 'once', 'after', 'timezone', 'days']) {
                        if (args.trigger?.[key] != null) argv.push(`--${key}=${args.trigger[key]}`);
                    }
                    if (args.concurrency) argv.push(`--concurrency=${args.concurrency}`);
                    return argv;
                },
                token: true,
            },
            ...Object.fromEntries(
                ['enable', 'disable', 'delete'].map((operation) => [
                    `schedule.${operation}`,
                    {
                        argv: (args) => ['schedule', operation, workflowArg(args, 'id'), '--json'],
                        token: true,
                    },
                ])
            ),
        })
    );

    // A token the daemon refused (forge's exit status 6) is not sent again.
    const refusedOn = (instance, sent) => (error) => {
        if (error.code === 6 && sent) rejected.set(instance, sent);
        throw error;
    };

    const runForge = async (instance, argv, withToken, timeout = 15000) => {
        const env = await environment();
        const sent = withToken ? readToken(instance) : null;
        if (withToken) env.FORGE_ACCESS_TOKEN = sent;
        return commands
            .run({ program: 'forge', command, argv: [...argv, '--instance', instance], env, timeout, track })
            .catch(refusedOn(instance, sent));
    };

    // A dispatch with `--stream`: answers once forge has taken the run, which `runs` follows from there.
    const dispatchFollowed = async (instance, argv) => {
        const env = await environment();
        const sent = readToken(instance);
        env.FORGE_ACCESS_TOKEN = sent;
        const child = spawn(command, [...argv, '--instance', instance], { env, stdio: ['ignore', 'pipe', 'pipe'] });
        return runs
            .follow(instance, child)
            .catch((error) => refusedOn(instance, sent)(error.syscall ? commands.notRun('forge', error) : error));
    };

    const methods = {};

    methods.call = async (instance, operation, args, by) => {
        const name = instanceName(instance);
        const spec = FORGE_OPS.get(operation);
        if (!spec) throw new Error('unknown forge op: ' + operation);
        if (spec.token && !readToken(name)) throw new Error('no token: this daemon was not started from here');
        const argv = spec.argv(args || {}, by);
        if (spec.follows) return dispatchFollowed(name, argv);
        const out = await runForge(name, argv, spec.token);
        try {
            return JSON.parse(out);
        } catch {
            return { raw: out };
        }
    };
    methods.runSchedule = async (instance, scheduleId, by) => {
        const name = instanceName(instance);
        workflowArg({ id: scheduleId }, 'id');
        const { schedules } = await methods.call(name, 'schedule.list');
        const schedule = schedules.find((item) => item.id === scheduleId);
        if (!schedule) throw new Error('schedule no longer exists: ' + scheduleId);
        if (!schedule.workflow || schedule.workflow === '<inline>')
            throw new Error('run now requires a registered workflow');
        const argv = dispatchArgs(
            schedule.workflow,
            schedule.inputs || {},
            { source: by, schedule_id: scheduleId },
            { kind: 'schedule', id: scheduleId }
        );
        return dispatchFollowed(name, argv);
    };

    const controlsFor = (up) => ({ start: !up, restart: up, stop: up });

    const describe = async (name) => {
        // A forge that answers nothing has no daemon up; one that could not be run says nothing about it.
        const status = await runForge(name, ['status', '--json'], false)
            .then(JSON.parse)
            .catch((error) => {
                if (error.notRun) throw error;
                return null;
            });
        const daemon = status?.daemon?.pid ? status.daemon : null;
        const authority = readToken(name) !== null;
        return { name, up: !!daemon, daemon, authority, controls: controlsFor(!!daemon) };
    };

    methods.instances = async () => {
        let names = [];
        try {
            names = fs
                .readdirSync(INSTANCES_DIR, { withFileTypes: true })
                .filter((entry) => entry.isDirectory() && INSTANCE_NAME.test(entry.name))
                .map((entry) => entry.name);
        } catch {}
        names = [DEFAULT, ...names.filter((name) => name !== DEFAULT).sort()];
        return { main: DEFAULT, instances: await Promise.all(names.map(describe)) };
    };

    methods.instance = (instance) => describe(instanceName(instance));

    const start = async (instance) => {
        if ((await describe(instance)).up) throw new Error('forge is already running');
        // Served from the folder of its configuration: the one set for `default`, forge's own for the others.
        const given = instance === DEFAULT && config;
        const found = given && fs.statSync(given, { throwIfNoEntry: false });
        if (given && !found) throw new Error("forge's configuration is not there: " + given);
        if (given && !found.isFile())
            throw new Error("forge's configuration is a folder; give its config.toml: " + given);
        const log = logFile(instance);
        fs.mkdirSync(path.dirname(log), { recursive: true });
        const logFd = fs.openSync(log, 'a');
        try {
            const env = { ...(await environment()), FORGE_BOOTSTRAP_FD: '3' };
            if (!live()) throw new Error("Forge's settings changed before the daemon started");
            const argv = ['serve', '--instance', instance, ...(given ? ['--config', given] : [])];
            const child = spawn(command, argv, {
                cwd: given ? path.dirname(given) : instanceHome(instance),
                env,
                stdio: ['ignore', logFd, logFd, 'pipe'],
                detached: true,
            });
            let failure = null;
            const bootstrap = await new Promise((resolve) => {
                let received = '';
                const done = (token) => {
                    clearTimeout(timer);
                    try {
                        child.stdio[3].destroy();
                    } catch {}
                    resolve(token);
                };
                const timer = setTimeout(() => done(null), 10000);
                child.stdio[3].on('data', (chunk) => {
                    received += chunk.toString('utf8');
                    const newline = received.indexOf('\n');
                    if (newline >= 0) done(received.slice(0, newline).trim() || null);
                });
                child.stdio[3].on('end', () => done(received.trim() || null));
                child.stdio[3].on('error', () => done(null));
                child.once('error', (error) => {
                    failure = error;
                    done(null);
                });
            });
            if (failure) throw commands.notRun('forge', failure);
            if (!bootstrap) {
                try {
                    child.kill('SIGKILL');
                } catch {}
                throw new Error('forge did not come up (no bootstrap token): the daemon log says why');
            }
            child.unref();
            writeToken(instance, bootstrap);
        } finally {
            fs.closeSync(logFd);
        }
    };

    const STOP_WAIT_MS = 15000;
    const stop = async (instance) => {
        const { daemon } = await describe(instance);
        if (!daemon) return false;
        process.kill(daemon.pid, 'SIGTERM');
        dropToken(instance);
        const until = Date.now() + STOP_WAIT_MS;
        while (Date.now() < until) {
            try {
                process.kill(daemon.pid, 0);
            } catch {
                return true;
            }
            await new Promise((resolve) => setTimeout(resolve, 200));
        }
        throw new Error(`forge did not stop within ${STOP_WAIT_MS / 1000}s`);
    };

    const turns = new Map();
    const underWay = new Map();
    const inTurn = (instance, operation, job) => {
        const key = instance + '|' + operation;
        if (underWay.has(key)) return underWay.get(key);
        const step = (turns.get(instance) || Promise.resolve()).catch(() => {}).then(job);
        turns.set(instance, step);
        underWay.set(key, step);
        const done = () => {
            underWay.delete(key);
            if (turns.get(instance) === step) turns.delete(instance);
        };
        step.then(done, done);
        return step;
    };
    methods.start = (instance) => {
        const name = instanceName(instance);
        return inTurn(name, 'start', () => start(name));
    };
    methods.stop = (instance) => {
        const name = instanceName(instance);
        return inTurn(name, 'stop', async () => {
            const { controls } = await describe(name);
            if (!controls.stop) throw new Error('forge is not running');
            return stop(name);
        });
    };

    methods.restart = (instance) => {
        const name = instanceName(instance);
        return inTurn(name, 'restart', async () => {
            await stop(name);
            return start(name);
        });
    };

    methods.log = async (instance, lines) => {
        const log = logFile(instanceName(instance));
        try {
            const stat = fs.statSync(log);
            const size = Math.min(stat.size, 64 * 1024);
            const fd = fs.openSync(log, 'r');
            try {
                const buffer = Buffer.alloc(size);
                fs.readSync(fd, buffer, 0, size, Math.max(0, stat.size - size));

                const text = buffer.toString('utf8');
                const whole = stat.size > size ? text.slice(text.indexOf('\n') + 1) : text;
                return whole
                    .split('\n')
                    .filter(Boolean)
                    .slice(-(lines || 20));
            } finally {
                fs.closeSync(fd);
            }
        } catch {
            return [];
        }
    };

    return { methods };
};
