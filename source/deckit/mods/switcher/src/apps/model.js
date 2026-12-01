// MARK: - Property
// How long the chord is held past its first press before the row of apps comes, in ms.
const HOLD_MS = 150;

// MARK: - Initializer
// MARK: - Public
// Going to another app on a chord, as plain data: a switch begins at the first press with the apps open, the one in
// front first, and picks one of them; each further press moves the pick; it ends as the chord is let go, opening
// the pick, as an app is chosen, opening that one, or as it is given up, opening none. `state()` is the switch under
// way, `{ ids, at, shown }`, `at` the index of the pick and `shown` whether the row of apps is up, or null.
function make() {
    let now = null;

    return { begin, step, held, point, release, choose, cancel, state };

    // The first press, `back` for the chord that goes the other way, over `ids`: the pick is the app after the one in
    // front, or with `back` the one before it, wrapping, the one app open where there is no other. No app open begins
    // nothing. Answers whether it began.
    function begin(ids, back) {
        if (now || ids.length < 1) return false;
        now = { ids: [...ids], at: 0, shown: false };
        step(back);
        return true;
    }

    // A further press: the pick moves one on, or one back, wrapping.
    function step(back) {
        if (!now) return;
        const count = now.ids.length;
        now.at = (now.at + (back ? count - 1 : 1)) % count;
    }

    // The chord is still held as HOLD_MS have passed: the row comes, once. Answers whether it comes now.
    function held() {
        if (!now || now.shown) return false;
        now.shown = true;
        return true;
    }

    // The pointer travels onto the app at `index`, which is picked.
    function point(index) {
        if (now && index >= 0 && index < now.ids.length) now.at = index;
    }

    // The chord is let go: answers `{ open, shown }`, the app to open and whether the row was up, or null with none
    // under way.
    function release() {
        return now ? end(now.ids[now.at]) : null;
    }

    // An app of the row chosen by a press: answers as release does, with that app.
    function choose(index) {
        return now && index >= 0 && index < now.ids.length ? end(now.ids[index]) : null;
    }

    // Given up: answers as release does, opening none.
    function cancel() {
        return now ? end(null) : null;
    }

    function state() {
        return now && { ids: [...now.ids], at: now.at, shown: now.shown };
    }

    // MARK: - Private
    function end(open) {
        const { shown } = now;
        now = null;
        return { open, shown };
    }
}

module.exports = { HOLD_MS, make };
