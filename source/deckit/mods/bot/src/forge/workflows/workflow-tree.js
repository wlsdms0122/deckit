// The rows of a tree of `items`, each `{ path, description }`: an item lies in the folders its path names, the items of
// a folder before its folders, both by name. Only the items `query` is found in are listed, with every folder open.
const workflowTree = (items, { query = '', folded = [] } = {}) => {
    const root = { folders: new Map(), items: [], count: 0 };
    const match = query.trim().toLowerCase();
    for (const item of items) {
        if (!`${item.path} ${item.description || ''}`.toLowerCase().includes(match)) continue;
        const parts = item.path.split('/');
        let node = root;
        node.count++;
        for (const folder of parts.slice(0, -1)) {
            if (!node.folders.has(folder)) node.folders.set(folder, { folders: new Map(), items: [], count: 0 });
            node = node.folders.get(folder);
            node.count++;
        }
        node.items.push({ ...item, name: parts.at(-1) });
    }
    const rows = [],
        closed = new Set(folded);
    const walk = (node, path, depth) => {
        for (const item of node.items.sort((a, b) => a.name.localeCompare(b.name)))
            rows.push({ key: 'item:' + item.path, item, depth });
        for (const [name, child] of [...node.folders].sort(([a], [b]) => a.localeCompare(b))) {
            const here = path ? path + '/' + name : name,
                open = !!match || !closed.has(here);
            rows.push({ key: 'folder:' + here, folder: here, name, depth, open, count: child.count });
            if (open) walk(child, here, depth + 1);
        }
    };
    walk(root, '', 0);
    return rows;
};
// A schedule lies where its id does, and is found by its workflow too.
const scheduleTree = (schedules, options) =>
    workflowTree(
        schedules.map((schedule) => ({ path: schedule.id, description: schedule.workflow, schedule })),
        options
    ).map((row) => (row.folder ? row : { ...row, item: row.item.schedule }));
module.exports = { workflowTree, scheduleTree };
