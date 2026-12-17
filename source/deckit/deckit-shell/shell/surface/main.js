import * as CHANNEL from '../../../deckit-sdk/deckit/channel/index.js';
import * as DECLARED from '../../../deckit-sdk/shell/surface/protocol.js';

// `deckit` is what connect answered. Every page here lays its own content, so no window's content is a surface: what
// a process tells of one is heard and left.
export function createSurface({ deckit }) {
    // MARK: - Property
    const PROTOCOL = CHANNEL.bindAll(deckit.channels, DECLARED);

    // MARK: - Initializer
    // MARK: - Public
    function start() {
        for (const told of [PROTOCOL.show, PROTOCOL.reading, PROTOCOL.cursor]) told.on(() => {});
    }

    // MARK: - Private
    return { start };
}
