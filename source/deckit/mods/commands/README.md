# Commands

What mods can do on request, in one place: the commands each mod declares in its manifest, listed for a system mod that offers them to the person (a switcher, a key map) and run on the mod that declares them, which launches it if it does not run. It has no view, and launches as a client connects to it.

## Providing `deckit/commands`

Commands provides `deckit/commands` major 1, an interface of the mod contract's own. The exports open in `start`, so a client lists and runs commands with no screen too. A client uses the interface and holds `deckit.system-services`, which only a system mod is granted:

```toml
[interfaces]
uses = { "deckit/commands" = 1 }

[permissions]
"deckit.system-services" = "Lists the mods' commands and runs the one you pick."
```

```js
deckit.dependencies.onConnect('deckit/commands', (commands) => {
    this.commands = commands;
    return () => (this.commands = null);
});
const { commands, refused } = await this.commands.list();
await this.commands.run('calendar', 'open-event', { start: 1767225600000 });
const instances = await this.commands.complete('forge', 'start', 'instance', 'de', {});
```

## Declaring commands

A mod declares its commands in its manifest, one `[[contributes."deckit/commands"]]` table for each, and need not use the interface. They are there whether the mod runs or not. Commands reads what is declared as it starts and again as `deckit/commands` sends `contributions-changed` or `owner-changed`.

```toml
[[contributes."deckit/commands"]]
id = "today"
title = "Show Today"
keywords = ["day", "now"]

[[contributes."deckit/commands"]]
id = "open-event"
title = "Open Event"
params = { type = "object", properties = { start = { type = "integer", title = "Start" } }, required = ["start"] }
```

| Field | What it is |
|---|---|
| `id` | the command's id among the mod's: letters, digits, `_` and `-` |
| `title` | its name as a person reads it, text, not empty |
| `keywords` | more words it is found by, a list of text. Left out, none |
| `params` | the args it takes, as JSON Schema reads them, of `type`, `properties`, `required`, `items`, `enum`, and `oneOf` of `const`s, with `title` and `description` anywhere, and `type = "object"` at the top. Left out, it takes no args |

An entry that cannot be used (an id that is no id, no title, keywords that are not text, params of another keyword or not an object) is left out, logged once and answered in `list()`'s `refused`, as is a second command of one id from one mod. The others of that mod are listed.

## What a client calls

Every call needs `deckit.system-services`: a client that does not hold it is connected, and each call rejects with kind `NOT_PERMITTED`. An argument of another type than the table gives rejects with kind `INVALID_ARGUMENT`, as do `args` that are no table or hold a function.

| Export | What it is |
|---|---|
| `list()` | `{ commands, refused }`: `commands` every command declared by the mods that load, in the mods' order and then the order declared, `[{ mod, id, title, keywords, params }]`, `mod` the declaring mod's `{ id, name }` and `params` left out for one that takes no args; `refused` `[{ mod, entry, problem }]` the entries left out, `entry` as written and `problem` why |
| `run(mod, id, args, { released })` | runs the command `id` of the mod `mod` with `args`, and resolves to what it answers, a value or nothing. `args` fit its `params`; one that takes no args takes none or `{}`. `released`, left out where no chord is held for the run, is a function that answers once the chord the run is for is let go (a key, see the Keymap mod). It reaches the mod by its id, which launches the mod if it does not run, and asks it to run the command (What a mod answers) |
| `complete(mod, id, param, partial, args)` | what the mod offers for the arg `param` of its command `id`, as `partial` is typed and with `args` the args filled so far, `[{ value, title, hint, keywords }]`: `value` the arg's value, `title` what the person reads, `hint` and `keywords` as the mod gives them. It reaches the mod as `run` does and asks it (What a mod answers); one whose exports have no `completeCommand` offers none. A caller ignores an answer to text that has changed since |

`run` and `complete` reject with why they did not ask, the `kind` saying which:

| Kind | Why |
|---|---|
| `INVALID_ARGUMENT` | for `run` `args` that do not fit its `params`, or a `released` that is no function, for `complete` a `param` its `params` do not have |
| `NOT_DECLARED` | the mod declares no such command |
| `NOT_EXPORTED` | for `run`, its exports for its id have no `runCommand` |

A mod that `run` or `complete` does not reach rejects at `call` with the reach's kind: one the system does not launch (`NOT_INSTALLED`, `NOT_LOADABLE`, `RELAUNCH_LIMIT`), one whose run failed (`NOT_LAUNCHED`, `TIMED_OUT`), one that opens no exports for its id (`NOT_EXPORTED`), one whose service refuses the connection (the kind it refuses with, or `REFUSED`), or a reach of a lifecycle that has ended (`ENDED`). A throw of the command or of its completion is handed to the client as the mod threw it, with its `kind`, and a completion that answers no list, or a function in one, rejects. A mod running a command of its own calls its own code, and needs nothing of Commands.

## What a mod answers

A mod that declares commands runs them on the exports it opens for its id (`deckit.exports.register({ connect })`, with no interface), in `start`, so Commands reaches them with no screen too. They hold a function for each:

| Export | What it is |
|---|---|
| `runCommand(id, args, { released })` | runs the mod's command `id` with `args`, an object that fits its `params` (`{}` for one with none), and answers its result, a value or nothing. A throw is why it did not run. `released()` answers once the chord held for the run is let go, as `shell.keys.take` tells a press of a chord the mod took: a command a key runs hears its key's chord let go as a mod that took the chord does, and one run with no chord held hears it at once |
| `completeCommand(id, param, partial, args)` | answers the values to offer for the arg `param` of the mod's command `id`, a property of its `params`, as `partial` is typed, with `args` the args filled so far (`{}` for none): `[{ value, title, hint, keywords }]`, `value` JSON, `title` text, `hint` and `keywords` left out where it has none. Left out, the mod completes nothing |

```js
start(deckit) {
    const commands = {
        today: () => this.today(),
        'open-event': ({ start }) => this.openWindow(start),
    };
    deckit.exports.register({
        connect: () => ({
            runCommand: (id, args) => {
                if (!Object.hasOwn(commands, id)) throw new Error(`no command ${id}`);
                return commands[id](args);
            },
        }),
    });
}
```

Commands checks the command is declared, and for a run that its args fit, before it asks, and reaches the mod for each run or completion and lets it go as it ends, a run once `released()` has answered too. A mod is reached by id only by a mod granted `deckit.reach-mods`, which only a system mod is; `connection.credential` says which one asks.

## Permissions

| Permission | Why |
|---|---|
| `deckit.reach-mods` | reaches the mod whose command is run or completed, which launches it if it does not run |
