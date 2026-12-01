// The Browser's history (mods/browser/src/history/history.js), as a model over records in memory: a visit keeps one
// entry an address and counts it, a later title or icon is kept, the entries are bounded, a match ranks the closer
// match and then the page visited more often and more lately, the recent sites name each site once, and a clear
// empties it. Exits 1 with a line for each check that failed.
const path = require('path');

const { history, KEPT } = require(
    path.join(__dirname, '..', '..', 'deckit', 'mods', 'browser', 'src', 'history', 'history.js')
);

function main() {
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${JSON.stringify(seen)}`);
    };
    const DAY = 24 * 60 * 60 * 1000;
    let at = 100 * DAY;
    const fresh = () => {
        const kept = new Map();
        const records = {
            get: (key, fallback) => (kept.has(key) ? kept.get(key) : fallback),
            set: (key, value) => kept.set(key, value),
        };
        let changes = 0;
        const model = history({ records, onChange: () => changes++, now: () => at });
        return { model, kept, changes: () => changes };
    };
    const page = (url, title = '', icon = '') => ({ url, title, icon });

    {
        const { model, kept, changes } = fresh();
        model.visit(page('https://example.com', 'Example'));
        at += 1000;
        model.visit(page('https://example.org/', 'Org'));
        at += 1000;
        model.visit(page('https://example.com/', 'Example Domain', 'https://example.com/i.png'));
        const all = model.all();
        check(
            'a visit keeps one entry an address, counted, the latest last, in the records',
            all.length === 2 &&
                all[1].url === 'https://example.com/' &&
                all[1].visits === 2 &&
                all[1].title === 'Example Domain' &&
                all[1].icon === 'https://example.com/i.png' &&
                all[1].visited === at &&
                all[0].visits === 1 &&
                kept.get('history') === all &&
                changes() === 3,
            all
        );
        model.saw(page('https://example.org/', 'Org Home'));
        model.saw(page('https://example.org/', 'Org Home'));
        model.saw(page('https://example.net/', 'Never'));
        check(
            'a later title is kept without a visit, and a page not visited is not added',
            model.all()[0].title === 'Org Home' &&
                model.all()[0].visits === 1 &&
                model.all().length === 2 &&
                changes() === 4,
            { all: model.all(), changes: changes() }
        );
        model.clear();
        check('a clear empties the history and its record', !model.all().length && !kept.get('history').length, kept);
    }
    {
        const { model } = fresh();
        for (let index = 0; index <= KEPT; index++) model.visit(page(`https://site${index}.com/`));
        const all = model.all();
        check(
            `the ${KEPT} addresses visited last are kept`,
            all.length === KEPT && all[0].url === 'https://site1.com/' && all.at(-1).url === `https://site${KEPT}.com/`,
            { length: all.length, first: all[0].url }
        );
    }
    {
        const { model } = fresh();
        model.visit(page('https://news.example.com/', 'Daily News'));
        model.visit(page('https://github.com/', 'GitHub'));
        model.visit(page('https://github.com/', 'GitHub'));
        at += 30 * DAY;
        model.visit(page('https://www.gitlab.com/', 'GitLab'));
        model.visit(page('https://digital.example.com/', 'Digital'));
        const urls = (text) => model.match(text, 8).map((entry) => entry.url);
        check(
            'a match is of the address without its scheme or of the title, the one visited more lately first',
            JSON.stringify(urls('git')) === JSON.stringify(['https://www.gitlab.com/', 'https://github.com/']),
            urls('git')
        );
        check('a match by the title', urls('daily')[0] === 'https://news.example.com/', urls('daily'));
        check('nothing typed matches nothing', !model.match('  ', 8).length, model.match('  ', 8));
        check(
            'a match gives at most the count asked',
            model.match('example', 1).length === 1,
            model.match('example', 1)
        );
        at += 1000;
        model.visit(page('https://github.com/', 'GitHub'));
        model.visit(page('https://github.com/', 'GitHub'));
        check(
            'of matches as close, the one visited more often and as lately comes first',
            urls('git')[0] === 'https://github.com/',
            urls('git')
        );
    }
    {
        const { model } = fresh();
        model.visit(page('https://www.example.com/a', 'A'));
        model.visit(page('https://example.org/', 'Org'));
        model.visit(page('https://example.com/b', 'B'));
        model.visit(page('file:///notes/plan.html', 'Plan'));
        const sites = model.recentSites(3).map((entry) => entry.url);
        check(
            'the recent sites name each site once by the page visited there last, the latest first',
            JSON.stringify(sites) ===
                JSON.stringify(['file:///notes/plan.html', 'https://example.com/b', 'https://example.org/']),
            sites
        );
    }

    for (const line of failed) console.error(line);
    if (failed.length) {
        console.error(`${failed.length} of ${count} browser history checks failed`);
        process.exit(1);
    }
    console.log(`ok: ${count} browser history checks`);
}

main();
