# DECKIT-33: The apps

Status: draft
Area: shell

## Summary

The person works in **apps**, the mods of the desktop they come to and switch between. This DECKIT fixes which mod is an app, by the manifest fields the shell adds, `activationPolicy`, `icon` and `keywords`; which apps run, which are open, and which ask for the attention of the local seat; the order the apps are listed in, the catalog's, and the order the apps open were last in front; what opening an app does, the instance's `didOpen()` among it, and what quitting one does; and `mods.list()`, `mods.icon(id)`, `mods.recent()`, `mods.open(id)`, `mods.quit(id)` and `mods.onChange(listener)`, members of [the handle `shell`](../DECKIT-29/SPEC.md) through which a mod granted `deckit.mods` reads the apps, opens an app as the person opens it, quits one and hears them change, and through which any mod reads a mod's icon.

## Motivation

A mod through which the person finds the apps and switches between them, granted `deckit.mods`, lists them, the one they were last in first, and opens the one they choose:

```js
const [last] = await shell.mods.recent();
await shell.mods.open(last);
```

Which mods are apps and what opening one does are the shell's: it reads the fields it adds, it knows the windows of every mod and which mod may activate, and no mod sees the windows of another. Each of these is something two implementations could answer differently without a rule:

- A mod writes `activationPolicy = "acessory"`, a misspelling. One implementation reads it as an app, another as no app, and a third refuses the bundle.
- A mod opens an app that runs with no window open. One implementation does nothing, another launches it again, and a third asks the mod to open a window.
- A mod opens an app that does not run. One implementation launches it and leaves its window to the mod's start, so a mod launched in the background comes on screen too; another asks the mod to open a window once it runs.
- A mod opens an app whose window the person minimized. One implementation leaves the window where it is, and another brings it back on screen.
- A mod marks the apps the person has open. One implementation marks every app that runs, one launched in the background with no window among them, and another only those with a window open.
- A mod lists the apps open to switch between them. One implementation answers them in the order they became open, another in the order the person was last in each.
- A mod shows the apps as they change. One implementation tells it of each change, another only of a window opening, and a third of nothing, so the mod asks again and again to keep up.
- `mods.open(id)` names a mod that is no app. One implementation launches it, another answers nothing, and a third refuses it at a stage and with a kind of its own.

## Rules

### Apps

The shell adds these fields, among the fields it adds, as [the bundle](../DECKIT-2/SPEC.md) lets a layer add them, and reads each, of a mod the system took, as the table gives. The system judges no value of them, so a value that does not read as the table gives is read as the field left out:

| field | read as | what it says |
|---|---|---|
| `activationPolicy` | the string `"accessory"`; any other value, and the field left out, read as `"regular"` | whether the mod is an app |
| `icon` | a string, the path of a file of the bundle, as [the bundle](../DECKIT-2/SPEC.md) writes a path, whose text is the icon; read as none where the value is no string, the path names no file of the bundle, the file is over 32768 bytes, its root element is not `svg`, or that element has no `viewBox` or one whose width and height differ | the icon the mod is drawn with |
| `keywords` | an array, of which the strings that are not empty are read, in order; any other value read as none | words the mod is found by beside its name |

A mod's **icon** is the text of the file its `icon` names, an SVG image, or none. The shell draws an icon as an image, so what it would run or load does nothing, and draws a mod whose icon is none with an icon of its own, the same for every such mod.

An **app** is a mod the system took whose `activationPolicy` reads `"regular"`. A mod whose `activationPolicy` is `"accessory"` is no app.

### What an app is marked

An app **runs** while its latest run is `launching`, `running` or `terminating`, as [the lifecycle](../DECKIT-5/SPEC.md) fixes the states, and while it is `notRunning` as a background mod whose run failed and that launches again.

An app is **open** while a normal window of its own is open, minimized or not, as [windows](../DECKIT-31/SPEC.md) fixes a normal window. An app that runs with no such window open is not open: one launched as a background mod or to answer another mod, until a window of its own opens, and one whose last such window closed, which runs on. An app **becomes open** as such a window opens while it has none open.

An app **asks for attention** while it asks for the attention of the local seat, the seat at the host app's window as [users and seats](../DECKIT-38/SPEC.md) fix it: from the time it is held back for that seat, as [activation](../DECKIT-32/SPEC.md) fixes a mod held back and the attention it asks for, until activation says it asks no more.

An app was **in front** each time it was the active mod of the local seat, as [activation](../DECKIT-32/SPEC.md) fixes the active mod, since the host app started.

### The orders

The apps are listed in the catalog's order, as [the catalog](../DECKIT-4/SPEC.md) fixes it.

The apps open are listed **recent first** in this order, each app once:

1. the apps that were in front, by the time each was last in front, the latest first;
2. then the apps never in front, in the order they became open, one that became open again after the others.

### Opening an app

An app is **opened** for the local seat in these steps:

1. Where the app may activate for that seat, as [activation](../DECKIT-32/SPEC.md) fixes it, the host app's window comes in front of the machine's other apps, and the desktop comes up.
2. An app that does not run launches, as [the lifecycle](../DECKIT-5/SPEC.md)'s `launch` launches a mod, and one whose run is `launching` is waited for; the steps go on once its run is `running`, its shell's lifecycle started, as [the shell](../DECKIT-29/SPEC.md) fixes it.
3. An app that runs with a window open has each of its windows brought for that seat as `makeKeyAndOrderFront()` brings one, as [windows](../DECKIT-31/SPEC.md) fixes it: its normal windows in the order they stand, back to front, a minimized one back on screen, and then its overlay windows. So where the app may activate, the last of them is the key window, and where it may not, each is held back, as [activation](../DECKIT-32/SPEC.md) fixes it.
4. An app whose run is `running` with no window open has its instance's `didOpen()` called, one that launched in step 2 too.

`didOpen()` is a member the shell reads of the run's instance, beside `attach` and `detach`, as [the shell](../DECKIT-29/SPEC.md) fixes them. It is called only as the app is opened: a run launched otherwise, as a background mod, to answer another mod or by `launch`, has no `didOpen()` called, and the shell opens no window of a mod's. It is called with no arguments, and what it answers is not read. It is called whatever members of the shell's lifecycle the instance has, of an instance with no `attach` too, as its run runs as one whose lifecycle has started.

### Quitting an app

An app is **quit** as [the lifecycle](../DECKIT-5/SPEC.md)'s `quit` asks the end of a mod's run, with what it answers and its refusals.

### mods

The handle `shell` has these members. `mods.onChange` answers at once, and each other is a request, as [the shell](../DECKIT-29/SPEC.md) fixes the shapes. `mods.icon` is open to every mod, since an icon names a mod and reaches nothing of it; each other is guarded by `deckit.mods`, which [the permissions](../DECKIT-3/SPEC.md) define:

| member | takes | answers |
|---|---|---|
| `mods.list()` | nothing | an array of the apps, in the catalog's order; each a table `{ id, name, icon, keywords, open, attention }`, `id` its id, `name` the name it is listed by, as [the bundle](../DECKIT-2/SPEC.md) fixes `name`, `icon` its icon, or `""` where it has none, `keywords` an array of its keywords, empty where it has none, `open` whether it is open, and `attention` whether it asks for attention |
| `mods.icon(id)` | `id` a string | the icon of the mod `id`, any mod the system took, app or not, or `""` where it has none or `id` names no such mod |
| `mods.recent()` | nothing | an array of the ids of the apps open, recent first |
| `mods.open(id)` | `id` a string | nothing, once the app `id` is opened, as *Opening an app* says, and where that launches it, once its run is `running` |
| `mods.quit(id)` | `id` a string | nothing, once the app `id`, open or not, is quit, as *Quitting an app* says, and its run is `notRunning` |
| `mods.onChange(listener)` | `listener` a function | a function that ends the registration; `listener` is called with nothing as what `mods.list()` or `mods.recent()` answers changes |

Each request is refused as [the shell](../DECKIT-29/SPEC.md) refuses a request, first, each but `mods.icon`, with kind `NOT_PERMITTED` for a mod not granted `deckit.mods`, then with kind `INVALID_ARGUMENT` where its arguments do not fit what it takes; then `mods.open` and `mods.quit` are refused at `call` with kind `INVALID_ARGUMENT` where `id` names no app, and nothing of them is done; and `mods.open` is refused as `launch` is refused, where it launches the app, and `mods.quit` as `quit` is refused. Through a cut handle each is refused as [the shell](../DECKIT-29/SPEC.md) refuses a member of one, with kind `ENDED`.

`mods.onChange` throws at `call` with kind `NOT_PERMITTED` for a mod not granted `deckit.mods`, then with kind `INVALID_ARGUMENT` handed what is no function, then with kind `ENDED` through a cut handle, as [the shell](../DECKIT-29/SPEC.md) refuses a member of one. Its registration ends with the lifecycle the handle was made for, as [the shell](../DECKIT-29/SPEC.md) cuts a listener.

`mods.open(id)` is a request of the mod that makes it to the app `id`, as [activation](../DECKIT-32/SPEC.md) fixes one: the app may activate as the request reaches it where the mod that makes it may. It opens the app for the local seat, whichever seat's input reached the mod that makes it.

## Interactions

- The handle `shell`, a request through it, a member that answers at once, its cut and `ENDED`, and the instance's `attach` and `detach`: [the shell](../DECKIT-29/SPEC.md).
- A field a layer adds, and `name`: [the bundle](../DECKIT-2/SPEC.md). `deckit.mods`: [the permissions](../DECKIT-3/SPEC.md). The catalog's order: [the catalog](../DECKIT-4/SPEC.md). A run's states, `launch`, `quit`, a background mod and its run launched again: [the lifecycle](../DECKIT-5/SPEC.md).
- The desktop, a normal window, the order of the windows, `makeKeyAndOrderFront()`, a minimized window and the overlay windows: [windows](../DECKIT-31/SPEC.md).
- A request of one mod to another, who may activate, the active mod, a mod held back and the attention it asks for: [activation](../DECKIT-32/SPEC.md).
- The local seat: [users and seats](../DECKIT-38/SPEC.md). Each seat's record of who may activate, and its order: [seats at the desktop](../DECKIT-39/SPEC.md).
- The handle `shell` a `call` reads, the looks `run`, `opened`, `heard`, `windows` and `desktop`, and the base `shell`: [the case format](../DECKIT-1/SPEC.md).

## Alternatives considered

- Every mod an app. A mod that runs in the background to serve others, a provider of notifications or of the bar's items, would stand among the apps the person works in, with nothing to open.
- `activationPolicy` refused where it is neither `"regular"` nor `"accessory"`. The system judges no value of an added field, as [the bundle](../DECKIT-2/SPEC.md) fixes it; a field misspelled reads as left out, and an app is what a mod is unless it says otherwise.
- An app open while it runs. A mod launched in the background, or to answer another, would stand among the apps the person has open with nothing of it on screen, and going to it would bring nothing; [the lifecycle](../DECKIT-5/SPEC.md) holds the runs, for what shows and ends them.
- An app whose last window closes quit with it. A mod that reminds or serves others with no window would end as the person closes its window; its run goes on, and the app is opened again at once.
- The apps open listed in the order they became open alone. A mod that switches between them would have to keep for itself which the person was last in, which it cannot see, since no mod sees which mod is active but through its own windows.
- A mod told what changed, the app and its marks, in place of being told nothing. The mod would keep a copy of the list in step with the shell's; told nothing, it asks `mods.list()` or `mods.recent()` and has the whole of it.
- An app that runs with no window open doing nothing as it is opened, or launching again. A mod whose windows the person closed would be reached only by quitting it; `didOpen()` lets the mod open what it opens first.
- An app opened that launches left to open its window as its shell's lifecycle starts. A mod launched as a background mod or to answer another would open its window as the host app starts, with no one opening it; with `didOpen()` called once it runs, a mod has one place its window opens, whatever ran it first.
- The shell holding back the windows a mod opens as its shell's lifecycle starts, where its run was not launched by opening it, and showing them as it is opened. The mod would hold windows it was told are open that no one sees, and each of its windows' callbacks would have to say so.
- `didOpen()` called only of an instance with `attach`. A mod whose instance opens a window or a page of another from `didOpen()` would need an `attach` that does nothing.
- `mods.open` and `mods.quit` of a mod that is no app answering nothing, or opening and quitting it. A mod would be told it opened what has no window to come to, and could end a mod that serves others through a member made for the apps; `quit` of [the lifecycle](../DECKIT-5/SPEC.md) is the request for any mod.

## Notes

**Note.** How a mod shows the apps is that mod's: a list, a grid, a switcher under a key, each app's icon and marks. The rules fix which mods are apps, their orders, their marks, and what opening and quitting one does.

**Note.** Some sentences above are held by no case under `conformance/`, each for its reason. A bundle the system did not take being no app: the cases read the apps of mods the system took, and [the catalog](../DECKIT-4/SPEC.md) holds what it lists of one. An app that runs while its run is `launching` or `terminating`, or `notRunning` as it launches again: a case settles after each input, so no run is between two states as a step reads it, and no case's mod fails. The host app's window coming in front: the base `shell` is the only app on its stand-in for a screen, in front from its start, as [activation](../DECKIT-32/SPEC.md) says of `active()`. `mods.open` refused as `launch` is refused, and `mods.quit` as `quit` is: the cases' apps launch and quit, and [the lifecycle](../DECKIT-5/SPEC.md) holds what refuses either. An app open with its window minimized, and one launched to answer another mod: the cases mark an app open by a window that stands, and launch their apps as background mods or by `mods.open`; the rule of a window holds alike. That `didOpen()` is called with no arguments and its answer is not read: no look reads what an instance is handed or answers. That an app opened by a mod a seat's input reached is opened for the local seat: the cases open the apps by the local seat alone. A registration of `mods.onChange` ended: what the member answers is a function, and a `call` of a case calls a member of what a call answered, never the answer itself. `ENDED`: no `call` reaches a cut handle, as [the shell](../DECKIT-29/SPEC.md) says of its cases.

**Note.** What this costs an implementation: it keeps the order in which the apps open became open, and the order each was last the local seat's active mod; it reads each app's fields as it answers of it; it tells each mod that registered of each change of what `mods.list()` or `mods.recent()` answers; and it tells [activation](../DECKIT-32/SPEC.md) of `mods.open(id)` as a request before it opens the app.
