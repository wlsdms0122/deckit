// The UI Playground mod's catalogue and search (mods/playground/src/catalogue): a part for each folder of the kit's web
// side (deckit-sdk/shell/ui), each in one of the groups with its kinds and a demo, and the search, which finds a part
// by its name, its group and its kinds, a name found before the rest. Exits 1 with a line for each check that failed.
const fs = require('fs');
const path = require('path');

async function main() {
    const deckit = path.join(__dirname, '..', '..', 'deckit');
    const mod = path.join(deckit, 'mods', 'playground', 'src');
    const { GROUPS, PARTS, search, grouped } = require(path.join(mod, 'catalogue', 'catalogue.js'));
    const demos = fs.readFileSync(path.join(mod, 'demos', 'demos.js'), 'utf8');
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${JSON.stringify(seen)}`);
    };
    const ids = (parts) => parts.map(({ id }) => id).join(',');

    const folders = fs
        .readdirSync(path.join(deckit, 'deckit-sdk', 'shell', 'ui'), { withFileTypes: true })
        .filter((entry) => entry.isDirectory())
        .map(({ name }) => name)
        .sort();
    const fromKit = (part) => part.from === `deckit-sdk/shell/ui/${part.id}`;
    const catalogued = PARTS.filter(fromKit)
        .map(({ id }) => id)
        .sort();
    check('every part of shell/ui is catalogued, once', catalogued.join() === folders.join(), { folders, catalogued });
    check(
        'each part is in one of the groups, with a name, a line, where it comes from and kinds',
        PARTS.every(
            (part) =>
                GROUPS.includes(part.group) &&
                part.name &&
                part.line &&
                (part.group === 'web' ? part.from === 'deckit-sdk/web' && part.on === 'shell.web' : fromKit(part)) &&
                part.kinds.length > 0
        ),
        PARTS.filter((part) => !GROUPS.includes(part.group) || !part.kinds.length).map(({ id }) => id)
    );
    const undrawn = PARTS.filter(
        ({ id }) => !demos.includes(`'${id}'(ui, kind`) && !demos.includes(`    ${id}(ui, kind`)
    );
    check('each part has a demo', undrawn.length === 0, ids(undrawn));
    check(
        'every group holds a part',
        GROUPS.every((group) => PARTS.some((part) => part.group === group)),
        GROUPS
    );

    check('nothing typed finds every part', search('').length === PARTS.length && search('  ').length === PARTS.length);
    const byName = ids(search('Button'));
    check('a part is found by its name, case aside', byName.split(',')[0] === 'button', byName);
    const byGroup = ids(search('overlays'));
    check('a part is found by its group', byGroup === ids(PARTS.filter(({ group }) => group === 'overlays')), byGroup);
    const byKind = ids(search('skeleton'));
    check('a part is found by one of its kinds', byKind === 'loading', byKind);
    const ranked = ids(search('modal'));
    check(
        'a name found ranks before a kind found',
        ranked.startsWith('modal,') && ranked.includes('color-picker'),
        ranked
    );
    const both = ids(search('drag source'));
    check('every word is found in the part', both === 'drag', both);
    const none = ids(search('zzz'));
    check('what matches nothing finds nothing', none === '', none);
    const groups = grouped(search('drag')).map(({ group }) => group);
    check(
        'the parts found are grouped in the groups order, a group with none left out',
        groups.join() !== '' &&
            groups.every((group, index) => index === 0 || GROUPS.indexOf(groups[index - 1]) < GROUPS.indexOf(group)),
        groups
    );

    if (failed.length) {
        for (const line of failed) console.error(line);
        process.exit(1);
    }
    console.log(`ok: ${count} playground checks`);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
