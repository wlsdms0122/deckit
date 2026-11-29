// The Bot mod's forge views over what forge answers: the inputs `workflow describe` gives as the fields of a form and
// what the fields hold as forge takes them (mods/bot/src/forge/workflows/workflow-inputs.js), the workflows among the
// files `resource list` gives (workflow-catalog.js), and the rows of a tree of workflows and of schedules
// (workflow-tree.js). Exits 1 with a line for each check that failed.
const path = require('path');

const WORKFLOWS = path.join(__dirname, '..', '..', 'deckit', 'mods', 'bot', 'src', 'forge', 'workflows');
const { fieldsOf, inputsOf } = require(path.join(WORKFLOWS, 'workflow-inputs.js'));
const { workflowsOf } = require(path.join(WORKFLOWS, 'workflow-catalog.js'));
const { workflowTree, scheduleTree } = require(path.join(WORKFLOWS, 'workflow-tree.js'));

async function main() {
    const failed = [];
    let count = 0;
    const check = (name, ok, seen) => {
        count++;
        if (!ok) failed.push(`FAIL ${name}: ${JSON.stringify(seen)}`);
    };
    const json = JSON.stringify;

    const fields = fieldsOf({
        inputs: {
            name: { type: 'String?' },
            count: { type: 'Int', hint: 'how many' },
            dry: { type: 'Bool' },
            tags: { type: 'Array<String>?' },
        },
    });
    check(
        'an input is a field of its type, one that ends in ? optional',
        json(fields.map(({ name, type, optional }) => [name, type, optional])) ===
            json([
                ['name', 'String', true],
                ['count', 'Int', false],
                ['dry', 'Bool', false],
                ['tags', 'Array<String>', true],
            ]),
        fields
    );
    check('a field keeps its hint', fields[1].hint === 'how many', fields[1]);
    const inputs = inputsOf(fields, { name: 'a b', count: '3', dry: 'true', tags: '["x"]' });
    check(
        'a String is sent as typed, any other type from its JSON',
        json(inputs) === json({ name: 'a b', count: 3, dry: true, tags: ['x'] }),
        inputs
    );
    const left = inputsOf(fields, { count: '3', dry: 'false' });
    check('an optional input left empty is left out', json(left) === json({ count: 3, dry: false }), left);
    let refusal = null;
    try {
        inputsOf(fields, { count: 'three', dry: 'true' });
    } catch (error) {
        refusal = error.message;
    }
    check('what is no JSON is refused by its field', refusal === 'count: enter Int as JSON', refusal);

    const asked = [];
    const forge = {
        call: async (operation, args, options) => {
            asked.push([operation, options.instance]);
            return {
                resources: [{ path: 'bot/review.yaml' }, { path: 'greeting.txt' }, { path: 'host.yml' }],
            };
        },
    };
    const workflows = await workflowsOf(forge, 'dev');
    check(
        'the workflows are the YAML files of the working directory',
        json(workflows) === json([{ path: 'bot/review.yaml' }, { path: 'host.yml' }]),
        workflows
    );
    check('asked of the instance given', json(asked) === json([['resource.list', 'dev']]), asked);

    const told = (rows) => rows.map((row) => `${row.key}@${row.depth}`).join(' ');
    const catalog = [{ path: 'bot/review.yaml' }, { path: 'host.yaml' }, { path: 'bot/a/x.yaml' }];
    const rows = workflowTree(catalog);
    check(
        'a workflow lies in the folders its path names, items before folders',
        told(rows) === 'item:host.yaml@0 folder:bot@0 item:bot/review.yaml@1 folder:bot/a@1 item:bot/a/x.yaml@2',
        told(rows)
    );
    check('a row is named by the last part of its path', rows[2].item.name === 'review.yaml', rows[2]);
    const folded = workflowTree(catalog, { folded: ['bot'] });
    check('a folded folder lists nothing under it', told(folded) === 'item:host.yaml@0 folder:bot@0', told(folded));
    const found = workflowTree(catalog, { query: 'X.YAML', folded: ['bot'] });
    check(
        'a search lists what it is found in, every folder open',
        told(found) === 'folder:bot@0 folder:bot/a@1 item:bot/a/x.yaml@2',
        told(found)
    );
    const schedule = { id: 'daily/report', workflow: 'bot/review.yaml' };
    const scheduled = scheduleTree([schedule], { query: 'review' });
    check(
        'a schedule lies where its id does and is found by its workflow',
        told(scheduled) === 'folder:daily@0 item:daily/report@1' && scheduled[1].item === schedule,
        scheduled
    );

    for (const line of failed) console.error(line);
    if (failed.length) process.exit(1);
    console.log(`ok: ${count} bot checks`);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
