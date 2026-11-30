import * as CHANNEL from '../../../deckit-sdk/deckit/channel/index.js';
import * as DECLARED from '../../../deckit-sdk/shell/apps/protocol.js';
import * as FIELD from '../../../deckit-sdk/shell/mods/field.js';
import * as MODS from '../mods/index.js';

// `deckit` is what connect answered, `host` the app's answers, `DESKTOP` the desktop, `WINDOWS` the mods' windows and
// `ICONS` the mods' icons.
export function createApps({ deckit, DESKTOP, WINDOWS, ICONS, host }) {
    // MARK: - Property
    const PROTOCOL = CHANNEL.bindAll(deckit.channels, DECLARED);
    const pages = new Set(); // the pages told each change
    let launched = []; // the ids of the mods running, in the order they launched
    let told = ''; // what `list` and `recent` answered as the pages were last told

    // MARK: - Initializer
    // MARK: - Public
    // The apps, what a mod with deckit.mods reads and does of them (sdk: shell/apps): every app mod, marked running
    // and asking for the local seat's attention; the apps running in the order the local seat had them in front; an
    // app opened as the person opens it, as the local seat, asking that mod; and an app quit. A page that watches is
    // told each change of what `list` or `recent` answers.
    function start() {
        PROTOCOL.list.handle(() => ICONS.ready().then(listed));
        PROTOCOL.icon.handle(({ id }) => ICONS.ready().then(() => ICONS.of(id)));
        PROTOCOL.recent.handle(() => recent());
        PROTOCOL.open.handle(({ id }, sender) => {
            refuseNoApp(id);
            DESKTOP.activation.request(deckit.mods.modOf(sender), id);
            return open(id, DESKTOP.localSeat);
        });
        PROTOCOL.quit.handle(({ id }) => {
            refuseNoApp(id);
            return deckit.mods.quit(id).then(() => {});
        });
        PROTOCOL.watch.handle((_payload, sender) => {
            if (!pages.size) told = seen();
            if (!pages.has(sender)) deckit.pages.whenEnds(sender, () => pages.delete(sender));
            pages.add(sender);
        });
        DESKTOP.onChange(changed);
        ICONS.onChange(changed);
    }

    // An app opened by `seat`: the host window comes up where the mod may activate for the seat; then one that does
    // not run launches, and one that runs has its windows brought forward for that seat, or, with none open, its
    // instance's reopen(). Answers a promise, fulfilled once the mod launched it launches, and rejected as the launch
    // is refused.
    async function open(id, seat) {
        if (DESKTOP.activation.mayActivate(seat, id)) host.show();
        const run = deckit.mods.runOf(id);
        if (!run || (run.state === 'notRunning' && !run.relaunches)) return deckit.mods.launch(id);
        if (!WINDOWS.forward(seat, id) && run.state === 'running') {
            const page = deckit.mods.runs().find((each) => each.run.mod.id === id)?.page;
            if (page) WINDOWS.reopen(page);
        }
    }

    // MARK: - Private
    // Each page that watches is told once what `list` or `recent` answers reads otherwise.
    function changed() {
        if (!pages.size) return;
        const now = seen();
        if (now === told) return;
        told = now;
        for (const page of pages) PROTOCOL.changed.invoke(page, {}).catch(() => {});
    }

    // What `list` and `recent` answer now, as one text.
    function seen() {
        return JSON.stringify([listed(), recent()]);
    }

    // The ids of the app mods running, the one in front of the local seat first, each after in the order it was last
    // in front, then those never in front, in the order they launched.
    function recent() {
        const running = launchOrder().filter(isApp);
        const fronts = DESKTOP.activation.frontsOf(DESKTOP.localSeat).filter((id) => running.includes(id));
        return [...fronts, ...running.filter((id) => !fronts.includes(id))];
    }

    // A mod asked for by a mod's page is an app: refused at call, INVALID_ARGUMENT, for any other.
    function refuseNoApp(id) {
        if (!isApp(id)) throw Object.assign(new Error(`${id} is no app`), { stage: 'call', kind: 'INVALID_ARGUMENT' });
    }

    // A mod that loads and whose activation policy is regular.
    function isApp(id) {
        return (
            MODS.loaded(deckit.mods).some((mod) => mod.id === id) &&
            FIELD.activationPolicyOf(deckit.mods.fieldsOf(id)) === FIELD.REGULAR
        );
    }

    // Every app mod, in the mods' order, marked running and asking for the local seat's attention.
    function listed() {
        const running = runningIds();
        const attention = DESKTOP.activation.attentionOf(DESKTOP.localSeat);
        return MODS.loaded(deckit.mods)
            .filter(({ id }) => FIELD.activationPolicyOf(deckit.mods.fieldsOf(id)) === FIELD.REGULAR)
            .map(({ id, name }) => ({
                id,
                name,
                icon: ICONS.of(id),
                keywords: FIELD.keywordsOf(deckit.mods.fieldsOf(id)),
                running: running.has(id),
                attention: attention.includes(id),
            }));
    }

    // The ids of the mods running, in the order they launched: those that ran before keep their places, and those
    // that run since come after them.
    function launchOrder() {
        const running = runningIds();
        launched = launched.filter((id) => running.has(id));
        launched.push(...[...running].filter((id) => !launched.includes(id)));
        return launched;
    }

    // The ids of the mods whose run launches, runs or terminates, or that launch again.
    function runningIds() {
        return new Set(
            deckit.mods
                .runs()
                .filter(({ run }) => run.state !== 'notRunning' || run.relaunches)
                .map(({ run }) => run.mod.id)
        );
    }

    return { start, open };
}
