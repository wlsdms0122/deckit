// The runs dispatched from here, each followed to its end over forge's stream, whatever configuration comes after. A
// run is `{ id, path, instance, status, step, startedAt, endedAt, output, error }`: `id` is forge's run id, `path` the
// workflow's, `status` forge's, `running` and then `ok` or `failed`, `step` the step of the run itself it last started,
// `output` what the workflow returned, and `error` forge's `{ type, message }`.
// `changed(run)` hears each change until `stop()`, which ends the following.
module.exports = ({ changed, acceptWithin = 15000 }) => {
    // Ended runs are still answered by id, the oldest let go past this many.
    const KEPT = 100;
    const runs = new Map(); // run id -> run
    const following = new Set(); // the streams followed
    let stopped = false;

    // `child` is `forge workflow dispatch --stream`. Answers forge's acceptance, `{ run_id, path, status }`, or
    // rejects with what forge said when it took no run, or when it took none in `acceptWithin` ms; a run taken goes on
    // as long as it runs.
    const follow = (instance, child) =>
        new Promise((resolve, reject) => {
            let run = null;
            let pending = '';
            let said = '';
            following.add(child);
            const late = setTimeout(() => {
                reject(new Error(`forge took no run in ${acceptWithin / 1000}s`));
                child.kill();
            }, acceptWithin);
            child.stdout.setEncoding('utf8');
            child.stderr.setEncoding('utf8');
            child.stdout.on('data', (chunk) => {
                pending += chunk;
                for (let newline; (newline = pending.indexOf('\n')) >= 0;) {
                    const line = pending.slice(0, newline);
                    pending = pending.slice(newline + 1);
                    take(line);
                }
            });
            child.stderr.on('data', (chunk) => {
                if (!run) said += chunk;
            });
            child.once('error', (error) => {
                clearTimeout(late);
                reject(error);
            });
            child.once('close', (code) => {
                clearTimeout(late);
                following.delete(child);
                if (!run)
                    return reject(
                        Object.assign(new Error(said.trim().split('\n')[0] || 'forge took no run'), { code })
                    );
                if (run.status === 'running')
                    end(run, {
                        status: 'failed',
                        error: { type: 'unfollowed', message: 'forge stopped reporting the run' },
                    });
            });

            function take(line) {
                let message;
                try {
                    message = JSON.parse(line);
                } catch {
                    return;
                }
                if (!run && message.result?.run_id) {
                    const { run_id: id, path } = message.result;
                    run = {
                        id,
                        path,
                        instance,
                        status: 'running',
                        step: null,
                        startedAt: Date.now(),
                        endedAt: null,
                        output: null,
                        error: null,
                    };
                    runs.set(id, run);
                    clearTimeout(late);
                    report(run);
                    return resolve({ run_id: id, path, status: 'running' });
                }
                if (!run) return;
                if (message.kind === 'workflow.result') return end(run, message.result || {});
                if (message.event === 'step.started' && message.run_id === run.id) {
                    run.step = message.step;
                    report(run);
                }
            }
        });

    function end(run, { status, output, error }) {
        if (run.status !== 'running') return;
        Object.assign(run, { status: status || 'failed', output: output ?? null, error: error || null });
        run.endedAt = Date.now();
        report(run);
        let over = [...runs.values()].filter((each) => each.status !== 'running').length - KEPT;
        for (const [id, each] of runs) {
            if (over <= 0) break;
            if (each.status === 'running') continue;
            runs.delete(id);
            over -= 1;
        }
    }

    function report(run) {
        if (!stopped) changed({ ...run });
    }

    return {
        follow,
        get: (id) => (runs.has(id) ? { ...runs.get(id) } : null),
        stop() {
            stopped = true;
            for (const child of following) child.kill();
        },
    };
};
