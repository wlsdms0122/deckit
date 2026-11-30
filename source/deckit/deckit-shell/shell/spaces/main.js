import * as CHANNEL from '../../../deckit-sdk/deckit/channel/index.js';
import * as DECLARED from '../../../deckit-sdk/shell/spaces/protocol.js';

// `deckit` is what connect answered, `DESKTOP` the desktop, whose `spaces` keeps the spaces and acts on them, and
// `SEATS` the seats' member, whose `idOf(seat)` is the id a seat is told under.
export function createSpaces({ deckit, DESKTOP, SEATS }) {
    // MARK: - Property
    const PROTOCOL = CHANNEL.bindAll(deckit.channels, DECLARED);
    const pages = new Set(); // the pages told each change
    let untaken = 0; // how many changes told a page it has not yet answered it heard

    // MARK: - Initializer
    // MARK: - Public
    // What a mod with deckit.spaces knows of the spaces and does to them (sdk: shell/spaces). Each request answers the
    // spaces once it is done, a seat in them told under the id a mod with deckit.seats knows it by; what it asks is done
    // whichever seat's press made it ask, `go` for the seat the mod acts for.
    function start() {
        const SPACES = DESKTOP.spaces;
        PROTOCOL.read.handle(told);
        PROTOCOL.watch.handle((_payload, sender) => {
            if (!pages.has(sender)) deckit.pages.whenEnds(sender, () => pages.delete(sender));
            pages.add(sender);
        });
        PROTOCOL.add.handle(({ name }) => done(() => SPACES.add(name)));
        PROTOCOL.remove.handle(({ space }) =>
            done(() => {
                found(space);
                if (!SPACES.remove(space)) throw refusal('REFUSED', 'the one space there is is not removed');
            })
        );
        PROTOCOL.rename.handle(({ space, name }) => done(() => found(space) && SPACES.rename(space, name)));
        PROTOCOL.setBackground.handle(({ space, background = null }) =>
            done(() => found(space) && SPACES.setBackground(space, background))
        );
        PROTOCOL.reorder.handle(({ spaces }) =>
            done(() => {
                spaces.forEach(found);
                if (spaces.length !== SPACES.now().spaces.length)
                    throw refusal('NOT_FOUND', "the order does not hold every space's id");
                SPACES.reorder(spaces);
            })
        );
        PROTOCOL.go.handle(({ space }, sender) =>
            done(() => found(space) && SPACES.go(deckit.mods.modOf(sender), space))
        );
        PROTOCOL.moveWindow.handle(({ window, space }) =>
            done(() => {
                found(space);
                if (!SPACES.moveWindow(window, space)) throw refusal('NOT_FOUND', `no normal window ${window} is open`);
            })
        );
        SPACES.onChange(() => {
            for (const page of pages) tell(page);
        });
    }

    // How many changes of the spaces the shell told a mod's page of its own accord and the page has not yet taken: a
    // page takes one once its every listener heard it, and a page gone takes none.
    function untakenChanges() {
        return untaken;
    }

    // MARK: - Private
    // The spaces as a mod is told them.
    function told() {
        const { spaces, size } = DESKTOP.spaces.now();
        return { spaces: spaces.map((space) => ({ ...space, seats: space.seats.map(SEATS.idOf) })), size };
    }

    // What `change()` does, then the spaces as a mod is told them.
    function done(change) {
        change();
        return told();
    }

    // Refused NOT_FOUND where `space` is no space's id: answers true.
    function found(space) {
        if (!DESKTOP.spaces.has(space)) throw refusal('NOT_FOUND', `no space has the id ${space}`);
        return true;
    }

    function refusal(kind, message) {
        return Object.assign(new Error(message), { stage: 'call', kind });
    }

    function tell(page) {
        untaken++;
        PROTOCOL.changed
            .invoke(page, {})
            .catch(() => {})
            .finally(() => untaken--);
    }

    return { start, untaken: untakenChanges };
}
