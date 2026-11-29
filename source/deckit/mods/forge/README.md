# Forge

The forge daemons, for the mods that use `forge/instances`. Forge starts, stops and restarts a daemon, holds the token the daemon hands the process that starts it, and runs forge's operations on it by running the `forge` command in its main process module. It has no view: a mod that uses it shows the daemons. It runs in the background (`background` in its manifest), so it follows the daemons and their runs while the app is open.

## Where forge is

Two settings say where it is, declared in the manifest to `deckit/configuration` (see the Configuration mod) and set in Settings, `~` at the start of a path being the home folder:

| Key | Setting | What it is | Empty |
|---|---|---|---|
| `forge` | Forge command | the `forge` program | the `forge` on the login shell's PATH |
| `forgeConfig` | Forge configuration | the `config.toml` the `default` instance is served with (`forge serve --config`), with the workflows it names | forge's own, `config.toml` in the instance's folder |

Forge reads them through `deckit/configuration` once it is connected, and until then every call tells that Forge is not serving. forge runs with the login shell's PATH, as do the daemons it starts, for an app the system opens has only the system's. A changed setting is used at once: the commands still running for the settings before end, and a daemon already running stays the one it was started as until it is restarted.

## Instances

Each forge instance is a daemon of its own, with a folder of forge's own (`~/.config/forge/<name>`, or under `$XDG_CONFIG_HOME`) where its socket is and where Forge writes what the daemon prints, `log/proc.log`. `default` is served with the Forge configuration, every other with its folder's.

forge hands the token that controls a daemon to the process that starts it, and keeping it is that process's to do. Forge keeps it in the instance's folder, `admin.token`, readable only by the person, for each daemon it starts, `default` too. A daemon started elsewhere can be stopped and restarted from here; its operations are reached once its folder holds its token. The daemons Forge starts are the person's and run on after the app quits.

## Commands

What a CLI, the switcher or another mod runs by name, on a host app with no UI too: declared in the manifest to `deckit/commands` (see the Commands mod), and run from `runCommand(id, args)` in the exports Forge opens for its id in `start`. Each takes an optional `instance`, `default` when not given, and answers nothing. `completeCommand(id, 'instance', partial)` there offers the instances there are, each with its state, ranked for `partial` by name.

| Command | Title | What it does |
|---|---|---|
| `start` | Start Forge | starts the instance's daemon |
| `stop` | Stop Forge | stops the instance's daemon, with the services it supervises |
| `restart` | Restart Forge | restarts the instance's daemon with the services it supervises, or starts it |

## Providing `forge/instances`

Forge provides `forge/instances` major 1. The exports open in `start`, so a client reaches them with no screen too, from its own `start` on, while Forge is connected. Any client calls them; it gives no place for views. An instance not given is `default`:

```toml
[interfaces]
uses = { "forge/instances" = 1 }
```

```js
deckit.dependencies.onConnect('forge/instances', (forge) => {
    this.forge = forge;
    return () => (this.forge = null);
});
await this.forge.dispatch('bot/merge-gate.yaml', { number: 42 }, { onRun: (run) => draw(run) });
```

## What a client calls

| Export | What it does |
|---|---|
| `instances()` | every instance, `{ main, instances: [{ name, up, daemon, authority, controls }] }`: `authority` is whether its token is here, `controls` which of start, stop and restart apply |
| `instance(instance)` | one instance, as in `instances()` |
| `start(instance)`, `stop(instance)`, `restart(instance)` | the daemon |
| `log(lines, { instance })` | the last lines the daemon printed |
| `call(operation, args, { instance })` | one of forge's operations, below, answering what forge answers |
| `dispatch(path, inputs, { instance, onRun })` | dispatches the workflow at a path, absolute or under the daemon's working directory, answering `{ id, run_id, path, status: 'running' }` once forge has taken the run, which goes on |
| `runSchedule(id, { instance, onRun })` | dispatches a schedule's workflow now, answering as `dispatch` does |
| `run(id, { onRun })` | a run the calling mod dispatched, or `null` |

| Operation | `args` | Answers |
|---|---|---|
| `status` | | the daemon's status |
| `resource.list` | | the files under the daemon's working directory, its workflows among them |
| `resource.read` | `{ path }` | one of those files |
| `workflow.active` | | the runs under way |
| `workflow.describe` | `{ path }` | a workflow's inputs and what it returns |
| `workflow.cancel` | `{ run_id }` | |
| `service.status`, `service.list`, `service.reload` | | |
| `service.run`, `service.shutdown`, `service.restart` | `{ name }` | |
| `service.send` | `{ name, payload }` | what the service's handler answers |
| `schedule.list` | | |
| `schedule.create` | `{ workflow, inputs, trigger, concurrency }` | |
| `schedule.enable`, `schedule.disable`, `schedule.delete` | `{ id }` | |

`call` refuses `workflow.dispatch`: a run is dispatched with `dispatch`.

A run is `{ id, run_id, path, instance, status, step, startedAt, endedAt, output, error }`. `status` is forge's, `running` and then `ok` or `failed`, with `output` what the workflow returned and `error` as forge gives it, `{ type, message }`; `step` is the step of the run itself it last started. A run is followed whatever the settings become; one whose stream ends before forge tells its end, as when the daemon stops, ends `failed` with the error type `unfollowed`. Forge waits fifteen seconds for forge to take a run, and rejects the dispatch after. Ended runs are answered by `run(id)` until a hundred more have ended.

`id` is the run's handle, what `run(id)` takes: a client holds it as it was handed and never reads it. A handle never repeats across Forge's runs, and one it does not know, from an earlier run of it, is answered as not there, `null`. `run_id` is forge's own name for the run, what its operations take (`workflow.cancel`) and what `workflow.active` lists. An instance is no handle: it is named by the person, `default` or the name of its folder, and is the same daemon whichever implementation reaches it.

A run is the mod's that dispatched it, which forge records as who dispatched it, and only that mod reads it with `run(id)`; to another, it is not there. `onRun(run)` is told each change of the run, a step started or the end, until it ends. It lasts as long as the connection it was handed over on: a mod that starts again reaches a run it dispatched before with `run(id, { onRun })`, while the run of Forge that handed it lasts.
