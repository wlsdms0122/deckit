const { TIER, matchFields } = require('deckit-sdk/match');
const { canonical, placeOf } = require('../address/address.js');

// The 2000 addresses visited last are kept.
const KEPT = 2000;
// A visit counts half as much each week that passes.
const HALF_LIFE = 7 * 24 * 60 * 60 * 1000;

// The pages visited, in the mod's records, one entry an address `{ url, title, icon, visited, visits }`: `visited` is
// when it was last visited, in milliseconds, and `visits` how many times. The entries are kept oldest first.
// `onChange()` hears every change.
function history({ records, onChange = () => {}, now = Date.now }) {
    let entries = records.get('history', []);

    return { all: () => entries, visit, saw, match, recentSites, clear };

    // A page that loaded, `{ url, title, icon }`.
    function visit(page) {
        const url = canonical(page.url);
        const had = entries.find((entry) => entry.url === url);
        const entry = { url, title: page.title, icon: page.icon, visited: now(), visits: (had?.visits ?? 0) + 1 };
        entries = [...entries.filter((each) => each !== had), entry].slice(-KEPT);
        save();
    }

    // A page visited whose title or icon changed after its load.
    function saw(page) {
        const entry = entries.find((each) => each.url === canonical(page.url));
        if (!entry || (entry.title === page.title && entry.icon === page.icon)) return;
        Object.assign(entry, { title: page.title, icon: page.icon });
        save();
    }

    // The entries whose title or address matches `text`, at most `count`: the closer match first, and of matches as
    // close, the one visited more often and more lately.
    function match(text, count) {
        if (!text.trim()) return [];
        const at = now();
        return entries
            .map((entry) => ({
                entry,
                found: matchFields(
                    [
                        { text: entry.title, name: true },
                        { text: entry.url.replace(/^[a-z]+:\/\/(www\.)?/i, ''), weight: 0.9, cap: TIER.PREFIX },
                    ],
                    text
                ),
                weight: entry.visits * 0.5 ** ((at - entry.visited) / HALF_LIFE),
            }))
            .filter(({ found }) => found && found.tier >= TIER.WORD)
            .sort((left, right) => right.found.tier - left.found.tier || right.weight - left.weight)
            .slice(0, count)
            .map(({ entry }) => entry);
    }

    // The page visited last of each of the sites visited last, at most `count`, the latest first.
    function recentSites(count) {
        const sites = new Map();
        for (const entry of [...entries].reverse()) {
            const site = placeOf(entry.url).replace(/^www\./, '');
            if (!sites.has(site)) sites.set(site, entry);
            if (sites.size === count) break;
        }
        return [...sites.values()];
    }

    function clear() {
        entries = [];
        save();
    }

    function save() {
        records.set('history', entries);
        onChange();
    }
}

module.exports = { history, KEPT };
