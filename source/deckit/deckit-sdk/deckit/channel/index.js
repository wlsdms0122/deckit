// How a channel between main and a page is declared, as plain data with nothing of an environment's: whichever
// environment carries it reads the same declaration.
// MARK: - Property
// What a field may be, written as is, or ending in `?` when it may be absent. An `integer` is a number with no
// fraction that a number holds exactly: what counts or numbers something.
const KINDS = Object.freeze(['string', 'number', 'integer', 'boolean', 'object', 'array', 'any']);
// Who may send on a channel a page sends main, besides a permission's id or a picker (pageToMain): ANY, any page, what
// it may ask judged by what answers it; MOD, a mod's page. A permission's id has a dot, so it is neither.
const GUARD = Object.freeze({ ANY: 'any', MOD: 'mod' });
// What a picker reads of its field besides the value itself: the scheme of the URL it holds.
const PARTS = Object.freeze(['scheme']);
// A field that lets every key the other fields do not name pass, of any kind: what answers the channel holds them.
const REST = '...';

// MARK: - Initializer
// MARK: - Public
// What a page asks or tells main. `fields` is what it may send, each one of KINDS, optional when it ends in `?`, and
// REST beside them where what answers holds the rest. A page runs code main does not trust, so main holds what
// arrives to them; nothing else checks. `guard` is who may send it: GUARD.ANY, GUARD.MOD, a permission's id, a mod's
// page granted it, or a picker, `{ field, part, by, otherwise }`: the id of the permission guarding a call is `by`'s
// under the value of the payload's `field` (or its `part`, one of PARTS), and `otherwise` where `by` names none of it,
// a permission's id or null for none, a mod's page.
function pageToMain(channel, fields, { reply = false, sync = false, guard } = {}) {
    return Object.freeze({ channel, to: 'main', fields: Object.freeze({ ...fields }), reply, sync, guard });
}

// What main tells or asks a page.
function mainToPage(channel, { reply = false } = {}) {
    return Object.freeze({ channel, to: 'page', reply });
}

// The id of the permission `guard` holds a call with `payload` to, or null for none.
function permissionOf(guard, payload) {
    if (guard === GUARD.ANY || guard === GUARD.MOD) return null;
    if (typeof guard === 'string') return guard;
    if (kindOf(guard) !== 'object') return null;
    const value = partOf(fieldOf(payload, guard.field), guard.part);
    return typeof value === 'string' && Object.hasOwn(guard.by, value) ? guard.by[value] : guard.otherwise;
}

// What `payload` holds under `key` as its own, or undefined for anything else: what a picker reads.
function fieldOf(payload, key) {
    return kindOf(payload) === 'object' && Object.hasOwn(payload, key) ? payload[key] : undefined;
}

// Why `payload` is not what the channel carries, or ''.
function problemOf({ channel, fields }, payload) {
    if (kindOf(payload) !== 'object') return `${channel} carries an object, not ${kindOf(payload)}`;
    for (const key of Object.keys(payload)) {
        if (!Object.hasOwn(fields, key) && !Object.hasOwn(fields, REST)) return `${channel} has no field ${key}`;
    }
    for (const [key, written] of Object.entries(fields)) {
        const optional = written.endsWith('?');
        const type = optional ? written.slice(0, -1) : written;
        const value = payload[key];
        if (value === undefined || value === null) {
            if (!optional) return `${channel} needs ${key}`;
            continue;
        }
        const whole = type === 'integer' && Number.isSafeInteger(value);
        if (type !== 'any' && !whole && kindOf(value) !== type)
            return `${channel}'s ${key} is ${kindOf(value)}, not ${type}`;
    }
    return '';
}

// Why `declared` is not a channel declared as above, or '': what is bound may come from code that is not trusted.
function declarationProblem(declared) {
    if (kindOf(declared) !== 'object') return `a channel is declared as an object, not ${kindOf(declared)}`;
    const { channel, to, fields, reply, sync = false, guard } = declared;
    if (typeof channel !== 'string' || !channel) return 'a channel is declared with its name';
    if (to !== 'main' && to !== 'page') return `${channel} goes to main or to a page`;
    if (typeof reply !== 'boolean' || typeof sync !== 'boolean') return `${channel} says whether it is answered`;
    if (sync && (to !== 'main' || !reply)) return `${channel} is sync only as a page asks main`;
    if (to === 'page') return '';
    if (kindOf(fields) !== 'object') return `${channel} is declared with its fields`;
    for (const [key, written] of Object.entries(fields))
        if (typeof written !== 'string' || !KINDS.includes(written.replace(/\?$/, '')))
            return `${channel}'s ${key} is none of ${KINDS.join(', ')}`;
    if (!(typeof guard === 'string' && guard !== '') && !isPicker(guard))
        return `${channel} is declared with its guard`;
    return '';
}

// Each of `declarations` (a protocol.js), by its name, bound with `channels`.
function bindAll(channels, declarations) {
    return Object.freeze(
        Object.fromEntries(Object.entries(declarations).map(([name, declared]) => [name, channels.bind(declared)]))
    );
}

// What a value is, as a field names it: `null`, `array`, or what `typeof` says.
function kindOf(value) {
    if (value === null) return 'null';
    if (Array.isArray(value)) return 'array';
    return typeof value;
}

// MARK: - Private
// Whether `guard` is a picker as pageToMain says.
function isPicker(guard) {
    if (kindOf(guard) !== 'object' || typeof guard.field !== 'string' || kindOf(guard.by) !== 'object') return false;
    if (guard.part !== undefined && !PARTS.includes(guard.part)) return false;
    const permission = (id) => typeof id === 'string' && id !== '';
    return Object.values(guard.by).every(permission) && (guard.otherwise === null || permission(guard.otherwise));
}

// `part` of `value`, or `value` itself for none: the scheme of a URL, without its colon and in lower case.
function partOf(value, part) {
    if (part !== 'scheme') return value;
    return typeof value === 'string' && URL.canParse(value) ? new URL(value).protocol.slice(0, -1) : undefined;
}

export { GUARD, REST, pageToMain, mainToPage, permissionOf, fieldOf, problemOf, declarationProblem, bindAll, kindOf };
