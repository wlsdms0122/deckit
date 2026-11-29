const { styled } = require('../../dom/dom.js');
const { fieldsOf } = require('./workflow-inputs.js');
const { workflowTree } = require('./workflow-tree.js');
const { workflowsOf } = require('./workflow-catalog.js');
const { workflowForm } = require('./workflow-form.js');
const { listDivider } = require('../pane/list-divider.js');
const { installContent, actions, section, values, feedback } = require('../pane/content-ui.js');

const workflowsView = ({ shell, deckit, forge, picker }) => {
    const { ui } = shell;
    installContent(ui);
    let form = null,
        runButton = null;
    const store = deckit.storage.values;
    let instance = picker.current();
    let visible = false,
        epoch = 0,
        timer = null,
        refreshing = null,
        detailRequest = 0;
    let catalog = [],
        selected = null,
        spec = null,
        busy = false,
        available = false;
    const drafts = new Map();
    const call = (name, operation, args) => forge.call(`workflow.${operation}`, args, { instance: name });
    const muted = (text) => styled('div', { color: 'var(--deckit-muted)', font: '12px var(--deckit-font)' }, text);
    const status = muted('');
    const notice = styled('div');
    feedback(notice, '');
    const bar = styled('div', { display: 'none', flex: '1', minWidth: '0', alignItems: 'center', gap: '8px' });
    const search = ui.field({
        placeholder: 'Search workflows',
        icon: ui.icon('search', { size: 14 }),
        onInput: paintCatalog,
    });
    const refreshButton = ui.iconButton({
        icon: ui.icon('reload', { size: 15 }),
        title: 'Refresh workflows',
        onClick: () => {
            refresh();
            if (selected) choose(selected);
        },
    });
    bar.append(search.element, refreshButton.element);
    const pane = styled('div', {
        display: 'none',
        flex: '1',
        minHeight: '0',
        minWidth: '0',
        borderTop: 'var(--deckit-border)',
    });
    const listPane = styled('div', { overflow: 'auto', padding: '8px', borderRight: 'var(--deckit-border)' });
    const divider = listDivider({ ui, store, pane, list: listPane, key: 'workflow-list-width' });
    const content = styled('div', { flex: '1', minWidth: '0', overflow: 'auto', padding: '24px' });
    const runs = styled('div');
    const detail = styled('div');
    detail.className = 'bot-detail';
    status.setAttribute('data-catalog-status', '');
    const page = styled('div');
    page.className = 'bot-content';
    page.append(notice, detail, runs, status);
    content.append(page);
    pane.append(listPane, divider, content);
    ui.edgeFade(listPane);
    ui.edgeFade(content);
    const parts = new WeakMap();
    const paintRow = (element, entry) => {
        const row = parts.get(element);
        element.querySelector('[data-name]').textContent = entry.folder
            ? `${entry.name} · ${entry.count}`
            : entry.item.name;
        element.title = entry.folder || entry.item.path;
        row.setOpen(!!entry.open);
        row.setActive(!entry.folder && entry.item.path === selected);
    };
    const list = ui.list({
        key: (entry) => entry.key + ':' + entry.depth,
        create: (entry) => {
            const row = ui.treeRow({
                depth: entry.depth,
                folder: !!entry.folder,
                open: entry.open,
                name: '',
                glyph: ui.icon('list', { size: 14 }),
            });
            row.element.addEventListener('click', () => {
                if (!entry.folder) return choose(entry.item.path);
                if (search.input.value.trim()) return;
                const all = store.get('workflow-folds', {}),
                    folded = new Set(all[instance] || []);
                if (folded.has(entry.folder)) folded.delete(entry.folder);
                else folded.add(entry.folder);
                store.set('workflow-folds', { ...all, [instance]: [...folded] });
                paintCatalog();
            });
            parts.set(row.element, row);
            paintRow(row.element, entry);
            return row.element;
        },
        update: paintRow,
    });
    const empty = muted('');
    listPane.append(list.element, empty);

    function paintCatalog() {
        const rows = workflowTree(catalog, {
            query: search.input.value,
            folded: store.get('workflow-folds', {})[instance] || [],
        });
        list.set(rows);
        empty.textContent = rows.length ? '' : catalog.length ? 'No matching workflows' : 'No workflows';
    }
    function setInstance(name) {
        instance = name;
        epoch++;
        detailRequest++;
        status.textContent = 'Loading workflows…';
        status.title = '';
        catalog = [];
        selected = null;
        spec = null;
        available = false;
        feedback(notice, '');
        runList.set([]);
        paintCatalog();
        paintDetail();
        clearTimeout(timer);
        refresh();
    }
    async function choose(path) {
        selected = path;
        spec = null;
        const request = ++detailRequest,
            target = instance;
        paintCatalog();
        paintDetail();
        try {
            const described = await call(target, 'describe', { path });
            if (request !== detailRequest || target !== instance) return;
            spec = described;
            paintDetail();
        } catch (error) {
            if (request === detailRequest && target === instance) feedback(notice, error.message, true);
        }
    }
    function paintDetail() {
        detail.replaceChildren();
        form = null;
        runButton = null;
        if (!selected) {
            detail.append(muted('Choose a workflow to see its inputs and run it.'));
            return;
        }
        const header = styled('header', {
            display: 'flex',
            flexWrap: 'wrap',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: '12px',
        });
        header.append(styled('h2', {}, selected));
        const intro = styled('div');
        intro.className = 'bot-intro';
        intro.append(header);
        detail.append(intro);
        if (!spec) {
            detail.append(muted('Loading workflow…'));
            return;
        }
        if (spec.description) intro.append(muted(spec.description));
        const path = selected,
            target = instance,
            key = `${target}:${path}`;
        if (!drafts.has(key)) drafts.set(key, {});
        form = workflowForm({ ui, fields: fieldsOf(spec), draft: drafts.get(key) });
        runButton = ui.button({
            label: 'Run workflow',
            icon: ui.icon('play', { size: 14 }),
            variant: 'primary',
            onClick: () => {
                const inputs = form.read();
                if (inputs === null) return;
                act(target, async () => {
                    const result = await forge.dispatch(path, inputs, { instance: target });
                    return `Dispatched ${path} · ${result.run_id}`;
                });
            },
        });
        const controls = actions();
        controls.append(runButton.element);
        header.append(controls);
        detail.append(section('Inputs', form.element), section('Definition', values({ Returns: spec.returns })));
        updateBusy();
    }
    const runParts = new WeakMap();
    const runList = ui.list({
        key: (run) => run.run_id,
        create: (run) => {
            const row = styled('div', { display: 'flex', alignItems: 'center', gap: '12px', padding: '10px 0' });
            const text = styled('div', { flex: '1', minWidth: '0', overflowWrap: 'anywhere' }),
                state = muted('');
            const cancel = ui.button({
                label: 'Cancel',
                size: 'small',
                onClick: () => {
                    const run = runParts.get(row).run,
                        target = instance;
                    act(target, async () => {
                        await call(target, 'cancel', { run_id: run.run_id });
                        return `Cancellation requested · ${run.run_id}`;
                    });
                },
            });
            row.append(text, state, cancel.element);
            runParts.set(row, { text, state, cancel });
            paintRun(row, run);
            return row;
        },
        update: paintRun,
    });
    function paintRun(row, run) {
        const part = runParts.get(row);
        part.run = run;
        part.text.textContent = run.workflow_name;
        part.text.title = run.run_id;
        part.state.textContent = run.state;
        part.state.style.color = run.state === 'running' ? 'var(--deckit-ok-ink)' : 'var(--deckit-warn-ink)';
        part.cancel.setEnabled(!busy && available && run.state !== 'cancelling');
    }
    const runEmpty = muted('');
    runs.append(section('Active workflows', runList.element, runEmpty));
    function paintRuns(payload) {
        runList.set(payload.runs);
        runEmpty.textContent = payload.runs.length ? '' : 'No queued or running workflows.';
    }
    function updateBusy() {
        runButton?.setEnabled(!busy && available);
        runButton?.setLabel(busy ? 'Working…' : 'Run workflow');
        form?.setBusy(busy);
        for (const row of runList.element.children) {
            const part = runParts.get(row);
            if (part?.run) part.cancel.setEnabled(!busy && available && part.run.state !== 'cancelling');
        }
    }
    async function act(target, action) {
        if (busy) return;
        busy = true;
        updateBusy();
        feedback(notice, '');
        try {
            const message = await action();
            if (target === instance) feedback(notice, message);
        } catch (error) {
            if (target === instance) {
                form?.showError(error.message);
                feedback(notice, error.message, true);
            }
        } finally {
            busy = false;
            updateBusy();
            if (target === instance) {
                epoch++;
                refreshing = null;
            }
            refresh();
        }
    }
    async function refresh() {
        if (!visible || refreshing?.epoch === epoch) return;
        clearTimeout(timer);
        const request = { epoch, instance };
        refreshing = request;
        const current = () => visible && request.epoch === epoch && request.instance === instance;
        try {
            const chosen = await forge.instance(instance);
            if (!current()) return;
            if (!chosen?.up || !chosen.authority)
                throw new Error(
                    !chosen?.up
                        ? 'Daemon stopped. Start it in Services.'
                        : 'No token for this daemon. Manage its authority in Services.'
                );
            const [workflows, active] = await Promise.all([workflowsOf(forge, instance), call(instance, 'active')]);
            if (!current()) return;
            const wasAvailable = available;
            available = true;
            catalog = workflows;
            status.textContent = `${catalog.length} workflows · ${active.free_slots} free slots`;
            if (selected && !catalog.some((item) => item.path === selected)) {
                selected = null;
                spec = null;
                detailRequest++;
                paintDetail();
            }
            paintCatalog();
            paintRuns(active);
            if (selected && !spec) choose(selected);
            else if (!wasAvailable && !form) paintDetail();
            updateBusy();
        } catch (error) {
            if (current()) {
                available = false;
                status.textContent = error.message;
                runList.set([]);
                updateBusy();
            }
        } finally {
            if (refreshing === request) {
                refreshing = null;
                if (visible) timer = setTimeout(refresh, 3000);
            }
        }
    }
    paintDetail();
    return {
        bar,
        pane,
        setInstance,
        show: () => {
            visible = true;
            epoch++;
            refresh();
        },
        hide: () => {
            visible = false;
            epoch++;
            detailRequest++;
            clearTimeout(timer);
        },
    };
};

module.exports = { workflowsView };
