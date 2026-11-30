const { TIER, matchFields } = require('deckit-sdk/match');

// MARK: - Property
const SEARCH_LIMIT = 60;
const RECENT_SHOWN = 8;
const NUMBERED = 9;
// The apps shown in the row before it turns to every app, and the cells across a line of the grid it turns to, the
// last one of every line the control that turns it.
const ROW = 5;
const COLUMNS = ROW + 1;

// MARK: - Initializer
// MARK: - Public
// What the switcher shows and what its keys do, apart from how it is drawn. `items` are what the list holds, `now`
// the rows of the Now strip; an item with `run` can be chosen, one with `submenu` opens a list to search inside it.
// `onQuery(raw, submenuId)` asks for answers, which come back through `setResolved`; `onPick(item)` runs a choice,
// `mark(item, status)` shows on its row that it is `running`, `done` or `failed`, and `say(text, { alert })` puts what
// came of it under the list; both until something is typed, a run under way past that. `state()` is what to
// draw; `onChange` hears that it changed.
// Over the list is the row of apps, `apps` as `setApps` gives them, `[{ id, name, icon, keywords, running,
// attention }]`, the order they are shown in: with nothing typed the first ROW of them and a cell that turns the row to
// a grid of every app and back, typed the apps whose name or keywords match, ranked. The pick is a cell of the row or a
// row of the list: with nothing typed the list's first, typed the first app that matches, or the list's first where
// none does. A cell picked opens its app, `onOpen(id)`; the turning cell turns.
function make({ placeholder, items, now, apps: given = [], onQuery, onPick, onOpen }) {
    let nowItems = now.map((item) => ({ ...item, lead: true }));
    let shown = [];
    let headings = new Map(); // row index -> the headings over it, outermost first
    let lit = new Map(); // item -> the letters of its label the query matched
    let numbers = []; // the row indexes ⌘1 to ⌘9 take
    let active = -1;
    let asked = '';
    // Once the person has typed or moved, a late Now answer no longer redraws the list.
    let touched = false;
    // A row was aimed at since the query changed, so a late answer does not move the choice.
    let aimed = false;
    const answers = new Map(); // submenu id and query -> the entries answered
    // A submenu opened to search inside it: { id, label, icon, appIcon }.
    let inside = null;
    // While a submenu has not answered what is typed, its last answer stays up and the list is provisional: a row aimed
    // at is only remembered (`aimedId`), and Enter or a number waits for the answer (`held`).
    let lastAnswer = [];
    let aimedId = null;
    let held = null;
    let said = null; // { text, alert }
    const statuses = new Map(); // item id -> running, done or failed
    const listeners = new Set();
    let apps = given;
    let grid = false; // the row turned to every app
    let cells = []; // what the row shows: `{ key, app }`, or `{ key, turns: true }` for the cell that turns it
    let cell = -1; // the cell picked, or -1 where the pick is in the list
    let matched = new Map(); // app id -> the letters of its name the query matched

    browse();
    active = firstActionable();
    layCells();

    function state() {
        const seen = new Map();
        const rows = shown.map((item, index) => {
            const count = (seen.get(item.id) || 0) + 1;
            seen.set(item.id, count);
            return {
                key: count > 1 ? `${item.id}#${count}` : String(item.id),
                item,
                headings: headings.get(index) || [],
                lit: lit.get(item) || [],
                number: numbers.indexOf(index) + 1,
                actionable: isActionable(item),
                status: statuses.get(item.id) || null,
                // Laid out, a heading says whose a row is; ranked, the row says it itself.
                hint: item.hint || (headings.size || item.lead ? '' : placeOf(item)),
            };
        });
        return {
            placeholder: inside ? 'Search…' : placeholder,
            submenu: inside && { id: inside.id, label: inside.label, icon: inside.icon, appIcon: inside.appIcon },
            query: asked,
            rows: grid ? [] : rows,
            active: cell >= 0 || grid ? -1 : active,
            apps: { grid, at: cell, cells: cells.map((each) => ({ ...each, lit: matched.get(each.app?.id) || [] })) },
            said,
        };
    }

    // The apps changed, as running, attention or the order: the cell picked stays on its app.
    function setApps(next) {
        const picked = cells[cell]?.key;
        apps = next;
        layCells();
        if (picked !== undefined)
            cell = Math.max(
                0,
                cells.findIndex((each) => each.key === picked)
            );
        if (!cells.length) cell = -1;
        changed();
    }

    // Left and Right along the row, or the grid's lines.
    function across(by) {
        if (cell < 0) return false;
        cell = Math.min(cells.length - 1, Math.max(0, cell + by));
        changed();
        return true;
    }

    // A pointer that travels onto a cell picks it.
    function pointCell(index) {
        if (index === cell || !cells[index]) return;
        touched = true;
        aimed = true;
        cell = index;
        changed();
    }

    // A cell picked: its app opens, or the row turns.
    function chooseCell(index) {
        const chosen = cells[index];
        if (!chosen) return;
        if (!chosen.turns) return onOpen?.(chosen.app.id);
        grid = !grid;
        layCells();
        cell = cells.length - 1;
        changed();
    }

    function type(raw) {
        touched = true;
        aimed = false;
        asked = raw.trim();
        said = null;
        forgetSettled();
        held = null;
        aimedId = null;
        onQuery?.(asked, inside?.id || null);
        apply();
    }

    // Steps over the rows that cannot be chosen. Down a line of the row's cells and on into the list, and Up from the
    // list's first row into the row.
    function move(by) {
        touched = true;
        if (cell >= 0) {
            aimed = true;
            const to = cell + by * COLUMNS;
            if (to >= 0 && to < cells.length) cell = to;
            else if (by > 0 && !grid && firstActionable() >= 0) {
                cell = -1;
                active = firstActionable();
            } else if (by > 0) cell = cells.length - 1;
            return changed();
        }
        if (by < 0 && cells.length && active === firstActionable()) {
            aimed = true;
            cell = 0;
            return changed();
        }
        for (let offset = 1; offset <= shown.length; offset++) {
            const index = (((active + by * offset) % shown.length) + shown.length) % shown.length;
            if (!isActionable(shown[index])) continue;
            active = index;
            aim();
            break;
        }
        changed();
    }

    function point(index) {
        if ((index === active && cell < 0) || !isActionable(shown[index])) return;
        touched = true;
        cell = -1;
        active = index;
        aim();
        changed();
    }

    // Enter: the cell picked, the active row, or once the provisional list has its answer.
    function confirm() {
        if (cell >= 0) return chooseCell(cell);
        chooseOrHold(null);
    }

    function takeNumber(number) {
        chooseOrHold(number);
    }

    // A row whose run is under way is not run again until it ends.
    function choose(index) {
        const item = shown[index];
        if (!isActionable(item) || statuses.get(item.id) === 'running') return;
        if (!item.submenu) return onPick?.(item);
        // Through onPick too, so opening a submenu counts as a use.
        onPick?.(item);
        enter(item);
    }

    // Turns the grid back to the row, or leaves the submenu searched in, if one is open. Whether it did.
    function back() {
        if (grid) {
            chooseCell(cells.length - 1);
            return true;
        }
        if (!inside) return false;
        inside = null;
        reset();
        apply();
        return true;
    }

    function setNow(rows) {
        if (touched) return;
        nowItems = rows.map((item) => ({ ...item, lead: true }));
        browse();
        active = firstActionable();
        changed();
    }

    // What the row shows, as `apps`, the query and the grid have it; typed, the first app that matches is picked.
    function layCells() {
        matched = new Map();
        const query = asked.toLowerCase();
        if (inside) cells = [];
        else if (query) {
            const found = apps
                .map((app) => ({ app, found: matchFields(appFields(app), query) }))
                .filter((candidate) => candidate.found)
                .sort((left, right) => right.found.tier - left.found.tier || right.found.score - left.found.score)
                .slice(0, ROW);
            matched = new Map(found.map(({ app, found: { at } }) => [app.id, at]));
            cells = found.map(({ app }) => ({ key: app.id, app }));
        } else
            cells = [
                ...(grid ? apps : apps.slice(0, ROW)).map((app) => ({ key: app.id, app })),
                ...(grid || apps.length > ROW ? [{ key: '', turns: true }] : []),
            ];
        if (query || inside) grid = false;
    }

    // Drawn only for the query it answers and only while nothing is aimed at: answers can go on top, and
    // folding them in would move the choice out from under Enter.
    function setResolved(raw, entries, submenuId) {
        answers.set(answerKey(submenuId, raw), entries);
        if (aimed || (submenuId || null) !== (inside?.id || null) || raw !== asked) return;
        apply();
        if (aimedId != null) {
            const index = shown.findIndex((item) => item.id === aimedId && isActionable(item));
            if (index >= 0) {
                active = index;
                aimed = true;
                changed();
            }
            // What Enter was held for is not in the answer: nothing to run. A number picks by place, so it
            // still runs.
            else if (held?.number == null) held = null;
            aimedId = null;
        }
        if (held && held.raw === raw) {
            const { number } = held;
            held = null;
            chooseOrHold(number);
        }
    }

    function mark(item, status) {
        statuses.set(item.id, status);
        changed();
    }

    function say(text, { alert = false } = {}) {
        said = { text, alert };
        changed();
    }

    function onChange(listener) {
        listeners.add(listener);
    }

    // MARK: - Private
    function changed() {
        for (const listener of listeners) listener();
    }

    function forgetSettled() {
        for (const [id, status] of statuses) if (status !== 'running') statuses.delete(id);
    }

    function enter(item) {
        inside = { id: item.id, label: item.label, icon: item.submenu.icon || '', appIcon: !!item.submenu.appIcon };
        reset();
        touched = true;
        onQuery?.('', inside.id); // what the submenu shows before anything is typed
        apply();
    }

    function reset() {
        lastAnswer = [];
        held = null;
        aimedId = null;
        said = null;
        forgetSettled();
        asked = '';
        aimed = false;
    }

    function apply() {
        layCells();
        cell = asked && !inside && cells.length ? 0 : -1;
        // Resolvers get the query as typed: lowercasing is for ranking and would break an id in a URL.
        const query = asked.toLowerCase();
        if (inside) {
            // A submenu's list is its answer to the raw text.
            const key = answerKey(inside.id, asked);
            if (answers.has(key)) lastAnswer = answers.get(key);
            lit = new Map();
            setList(lastAnswer);
        } else if (!query) {
            browse();
        } else {
            // Answers for this query go on top unranked (a pasted URL is in no list to rank), and `fallback`
            // ones (somewhere else to look) go last so they never stand over every command. The Now strip is
            // left out under a query.
            const offered = answers.get(answerKey(null, asked)) || [];
            setList(
                offered
                    .filter((item) => !item.fallback)
                    .concat(
                        rank(items, query),
                        offered.filter((item) => item.fallback)
                    )
            );
        }
        active = firstActionable();
        changed();
    }

    // On a provisional list the aimed row is only remembered; otherwise a later answer does not move it.
    function aim() {
        if (isProvisional()) aimedId = shown[active]?.id ?? null;
        else aimed = true;
    }

    function chooseOrHold(number) {
        if (number != null) cell = -1;
        if (isProvisional()) {
            held = { raw: asked, number };
            return;
        }
        if (number == null) choose(active);
        else if (numbers[number - 1] != null) choose(numbers[number - 1]);
    }

    function isProvisional() {
        return !!inside && !answers.has(answerKey(inside.id, asked));
    }

    function firstActionable() {
        return shown.findIndex(isActionable);
    }

    function browse() {
        lit = new Map();
        const { list, at } = layout();
        setList(list, at);
    }

    function setList(list, at = null) {
        shown = at ? list : list.slice(0, SEARCH_LIMIT);
        headings = at || new Map();
        numbers = shown
            .map((item, index) => (isActionable(item) ? index : -1))
            .filter((index) => index >= 0)
            .slice(0, NUMBERED);
    }

    // Now, then Recent, then every mod's section with its groups.
    function layout() {
        const list = [];
        const at = new Map();
        const heading = (entry) => {
            if (!at.has(list.length)) at.set(list.length, []);
            at.get(list.length).push(entry);
        };
        if (nowItems.length) {
            heading({ kind: 'block', label: 'Now' });
            list.push(...nowItems);
        }
        const recent = items
            .filter((item) => item.used > 0)
            .sort((left, right) => right.used - left.used)
            .slice(0, RECENT_SHOWN);
        if (recent.length) {
            heading({ kind: 'block', label: 'Recent' });
            list.push(...recent);
        }
        const sections = new Map();
        for (const item of items) {
            const id = item.section?.id || '';
            if (!sections.has(id)) sections.set(id, { section: item.section, groups: new Map([['', []]]) });
            const { groups } = sections.get(id);
            if (!groups.has(item.group || '')) groups.set(item.group || '', []);
            groups.get(item.group || '').push(item);
        }
        for (const { section, groups } of sections.values()) {
            heading({ kind: 'section', label: section?.name || '', icon: section?.icon || '' });
            for (const [group, members] of groups) {
                if (!members.length) continue;
                if (group) heading({ kind: 'group', label: group });
                list.push(...members);
            }
        }
        return { list, at };
    }

    // Sets `lit` too: the letters each row draws heavier.
    function rank(list, query) {
        const ranked = list
            .map((item) => ({ item, found: matchFields(fieldsOf(item, TIER), query) }))
            .filter((candidate) => candidate.found)
            .sort((left, right) => byRelevance(left, right, TIER));
        lit = new Map(ranked.map((candidate) => [candidate.item, candidate.found.at]));
        return ranked.map((candidate) => candidate.item);
    }

    return {
        state,
        type,
        move,
        across,
        point,
        pointCell,
        chooseCell,
        confirm,
        takeNumber,
        choose,
        back,
        setNow,
        setApps,
        setResolved,
        mark,
        say,
        onChange,
    };
}

// MARK: - Private
function answerKey(submenuId, raw) {
    return (submenuId || '') + '\0' + raw;
}

function isActionable(item) {
    return typeof item?.run === 'function';
}

function placeOf(item) {
    return [item.section?.name, item.group].filter(Boolean).join(' › ');
}

// An app is found by its name, and by its keywords, which never beat a match found in it.
function appFields({ name, keywords }) {
    return [
        { text: name, name: true },
        { text: keywords.join(' '), weight: 0.8, cap: TIER.INSIDE },
    ];
}

// Its section and its group may fill a word but never beat a match found in a name.
function fieldsOf(item, TIER) {
    return [
        { text: item.label, name: true },
        { text: [item.section?.name, item.group].filter(Boolean).join(' '), weight: 0.9, cap: TIER.WORD },
        { text: item.keywords || '', weight: 0.8, cap: TIER.INSIDE },
    ];
}

// Tier first, so the order is predictable. Use counts only when the query is at least a word of the name (its
// tier before any cap), so a used entry whose letters are merely scattered does not jump ahead. Then the score,
// then the shorter label.
function byRelevance(left, right, TIER) {
    return (
        right.found.tier - left.found.tier ||
        (Math.min(left.found.raw, right.found.raw) >= TIER.WORD ? (right.item.used || 0) - (left.item.used || 0) : 0) ||
        right.found.score - left.found.score ||
        left.item.label.length - right.item.label.length
    );
}

module.exports = { make };
