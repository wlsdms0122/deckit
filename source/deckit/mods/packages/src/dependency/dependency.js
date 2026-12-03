const { requirementOf, takes } = require('../requirement/requirement.js');

// MARK: - Property
// The kind an install is refused with while a dependency is not installed at a version its requirement takes.
const UNMET = 'UNMET_DEPENDENCY';
// The kind an install is refused with while its folder's package file does not read.
const NOT_LOADABLE = 'NOT_LOADABLE';

// MARK: - Initializer
// MARK: - Public
// The dependencies a package file names in its `[dependencies]` table, mod id -> requirement, in the order written:
// `[{ id, requirement, installed, satisfied }]`, `installed` the version of the mod of that id among `list`, as
// deckit.mods.list() answers it, left out for none or for one refused, and `satisfied` whether the requirement takes
// it. `read` is how the file reads, `{ file, dependencies }`: what it holds, and the pairs `[id, requirement]` of its
// `dependencies` table in the order written. Refused of kind NOT_LOADABLE for a `dependencies` that is no table and for
// a requirement not written in the syntax `requirementOf` reads.
function dependenciesOf(read, list) {
    if (read.file.dependencies !== undefined && !read.dependencies)
        throw refusal(NOT_LOADABLE, 'package.toml: dependencies is no table');
    return (read.dependencies ?? []).map(([id, requirement]) => {
        const range = requirementOf(requirement);
        if (!range)
            throw refusal(
                NOT_LOADABLE,
                `package.toml: ${id} = ${JSON.stringify(requirement)} is no version requirement`
            );
        const installed = list.find((entry) => entry.id === id)?.mod?.version;
        if (installed === undefined) return { id, requirement, satisfied: false };
        return { id, requirement, installed, satisfied: takes(range, installed) };
    });
}

// The refusal of an install while any of `dependencies` is unmet, naming each, or null for none.
function unmetOf(dependencies) {
    const unmet = dependencies.filter((dependency) => !dependency.satisfied);
    if (!unmet.length) return null;
    const each = unmet.map(({ id, requirement, installed }) =>
        installed === undefined
            ? `${id} ${requirement} is not installed`
            : `${id} ${requirement} is installed as ${installed}`
    );
    return refusal(UNMET, `unmet ${unmet.length === 1 ? 'dependency' : 'dependencies'}: ${each.join('; ')}`);
}

// MARK: - Private
function refusal(kind, message) {
    return Object.assign(new Error(message), { kind });
}

module.exports = { dependenciesOf, unmetOf };
