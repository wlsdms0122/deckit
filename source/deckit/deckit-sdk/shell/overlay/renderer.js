import * as CHANNEL from '../../deckit/channel/index.js';
import * as DECLARED from './protocol.js';

// MARK: - Property
// MARK: - Initializer
// MARK: - Public
// The page's overlay, opened beside it as main lets it: `{ window, document, tell(state), take(), onFrame(listener) }`,
// `state` as the overlay's state channel carries it, `take` asking for the keyboard the page has, and `listener(frame)`
// hearing where the overlay is laid, `{ x, y, width, height }` from the page's top left, as main tells it. It draws
// nothing of its own: what is in it is drawn from here. One the last document of this page opened is found by its
// name. `channels` binds the overlay's channels in the page.
function open({ channels }) {
    const PROTOCOL = CHANNEL.bindAll(channels, DECLARED);
    const opened = window.open('', PROTOCOL.open.invoke().name);
    return Object.freeze({
        window: opened,
        document: opened.document,
        tell: (state) => PROTOCOL.state.send(state),
        take: () => PROTOCOL.take.send({}),
        onFrame: (listener) => PROTOCOL.frame.on(listener),
    });
}

// MARK: - Private

export { open };
