const { canonical, isFile, isWeb, placeOf } = require('../address/address.js');
const { tree, isFolder, folderOf } = require('../tree/tree.js');

// The address a tab that has gone nowhere is at.
const START = 'about:blank';

// The open tabs, each with its page, in a tree of folders (`tree.js`), and the session record that brings them back.
// A tab brought back sleeps, with no page, until it first comes to the front, as a browser restoring its tabs does: a
// page loads and runs from when it is made. A web address opens in the web session and a file in the files session. A
// folder stands until it is deleted, empty or not. A tab the Browser opened at START, which goes nowhere, is at the
// start, and shows no page.
function tabList({
    web,
    records,
    area,
    webSession,
    filesSession,
    home,
    onChange,
    onSelect,
    onNavigate,
    onVisit,
    onRelease,
    onFocus,
    onCertificateRefused,
    decidePermission,
    shouldDownload,
    onNotification,
    onFound,
}) {
    const KEPT_CLOSED = 20;

    const saved = records.get('session', { tabs: [], front: null, closed: [] });
    const closed = [...saved.closed];
    // Past every folder a closed tab still names, so reopening one never finds its folder in a newer one.
    const nodes = tree([], Math.max(0, ...closed.map((tab) => tab.parent || 0)));
    let front = null;

    return {
        tree: () => nodes,
        list: () => nodes.items(),
        front: () => front,
        atStart,
        lastClosed: () => closed.at(-1),
        add,
        open,
        select,
        navigate,
        close,
        closeOthers,
        reopen,
        place,
        restore,
        newFolder,
        changeFolder,
        ungroup,
        closeTabsIn,
        deleteFolder,
        openBookmarks,
    };

    // Choosing a tab opens its folders: the folds are given back once the tabs are in and the one in front is chosen.
    function restore() {
        const folds = [];
        const build = (parent, children) => {
            for (const node of children) {
                if (isFolder(node)) {
                    const folder = { ...node, children: [] };
                    folds.push([folder, folder.collapsed]);
                    nodes.insert(folder, parent);
                    build(folder, node.children);
                } else nodes.insert(tabOf(node.url, { ...node, asleep: true }), parent);
            }
        };
        build(nodes.root, saved.tabs);
        const tabs = nodes.items();
        if (!tabs.length) return add();
        select(tabs.find((tab) => tab.id === saved.front) || tabs[0]);
        for (const [folder, collapsed] of folds) folder.collapsed = collapsed;
        changed();
    }

    // At `index` in `parent`, the end of the top level by default.
    function add(url = home(), { title = '', icon = '', background = false, parent = nodes.root, index } = {}) {
        return insert(tabOf(url, { title, icon }), { background, parent, index });
    }

    // An address another mod asked to open, in a new tab at the end, in front unless `activates` is false.
    function open(url, { activates = true } = {}) {
        add(url, { background: !activates });
    }

    // The window a tab's page opened, as a tab after it, and after the tabs it opened just before, in its folder.
    function openWindow(page, { url, activates, opener }) {
        const tab = Object.assign(tabOf(url, { asleep: true }), { opener });
        wake(tab, page);
        const { children } = nodes.parentOf(opener);
        let after = opener;
        while (children[children.indexOf(after) + 1]?.opener === opener) after = children[children.indexOf(after) + 1];
        insert(tab, { background: !activates, ...nodes.beside(after) });
    }

    function insert(tab, { background = false, parent = nodes.root, index } = {}) {
        nodes.insert(tab, parent, index);
        if (background) changed();
        else select(tab);
        return tab;
    }

    // A tab chosen in a folded folder opens it, and the folders it is in.
    function select(tab) {
        const previous = front;
        front = tab;
        wake(tab);
        for (const folder of nodes.ancestorsOf(tab)) folder.collapsed = false;
        changed();
        onSelect(tab, previous);
    }

    // A tab crossing between file and web is given a new page in the other session: a web page's history has no file
    // in it to go back to.
    function navigate(tab, address) {
        onNavigate();
        const url = canonical(address);
        if (!tab.page) {
            Object.assign(tab, { url, title: '', icon: '' });
            wake(tab);
            changed();
            return;
        }
        if (isFile(url) === (tab.page.session === filesSession)) {
            tab.url = url;
            tab.page.load(url);
            changed();
            return;
        }
        const old = tab.page;
        tab.page = pageFor(url);
        old.element.before(tab.page.element);
        release(tab, old);
        Object.assign(tab, { url, title: '', icon: '', loading: true, canGoBack: false, canGoForward: false });
        tab.failure = null;
        listen(tab);
        changed();
    }

    function close(tab) {
        if (nodes.items().includes(tab)) closeTabs([tab]);
    }

    function closeOthers(keep) {
        closeTabs(nodes.items().filter((each) => each !== keep));
    }

    // Back in its folder, where it was, while the folder stands; else at the end of the top level.
    function reopen() {
        const last = closed.pop();
        if (!last) return;
        const folder = last.parent === undefined ? nodes.root : nodes.find(last.parent);
        const where = folder ? { parent: folder, index: Math.min(last.index, folder.children.length) } : {};
        add(last.url, { title: last.title, icon: last.icon, ...where });
    }

    // A tab or a folder goes to `index` in `parent`, read with it still where it was.
    function place(node, parent, index) {
        nodes.move(node, parent, index);
        changed();
    }

    function newFolder(parent, index, node) {
        const folder = nodes.newFolder(parent, index, node);
        changed();
        return folder;
    }

    // `change` is any of `title`, `color`, `collapsed`.
    function changeFolder(folder, change) {
        Object.assign(folder, change);
        changed();
    }

    function ungroup(folder) {
        nodes.ungroup(folder);
        changed();
    }

    // It stays, empty of tabs.
    function closeTabsIn(folder) {
        closeTabs(nodes.items(folder));
    }

    // A bookmark, or a folder of bookmarks with what it holds, opened at the end of `parent`, and its first tab chosen.
    function openBookmarks(node, parent = nodes.root) {
        const opened = (each, into) => {
            if (!isFolder(each))
                return [add(each.url, { title: each.title, icon: each.icon, background: true, parent: into })];
            const folder = { ...folderOf(each), id: nodes.newId(), children: [] };
            nodes.insert(folder, into);
            return each.children.flatMap((child) => opened(child, folder));
        };
        const [first] = opened(node, parent);
        if (first) select(first);
        else changed();
    }

    // Its tabs closed, and it gone with what it holds.
    function deleteFolder(folder) {
        closeTabs(nodes.items(folder));
        nodes.remove(folder);
        changed();
    }

    // Retired together: closed one at a time, each close would bring its neighbour forward on the way. The tab in
    // front, closed, gives way to the nearest one before it, else after it.
    function closeTabs(tabs) {
        const order = nodes.items();
        const at = order.indexOf(front);
        const stays = (tab) => !tabs.includes(tab);
        const next = stays(front) ? front : order.slice(0, at).reverse().find(stays) || order.slice(at).find(stays);
        for (const tab of tabs) retire(tab);
        if (!next) return add();
        if (next !== front) select(next);
        else changed();
    }

    function listen(tab) {
        const { page } = tab;
        const isCurrentPage = () => tab.page === page && nodes.items().includes(tab);
        page.delegate = {
            // A page that failed to load is at the address that failed, with no title or icon of its own. A load that
            // ended, or a move to another address without one, is a visit (`onVisit(tab, { again: false })`); a later
            // change to the page visited is `onVisit(tab, { again: true })`.
            didChange: (state) => {
                if (tab.page !== page) return;
                const wasLoading = tab.loading;
                tab.failure = state.failure || null;
                const url = tab.failure ? tab.failure.url : state.url;
                if (url) tab.url = canonical(url);
                tab.title = tab.failure ? '' : state.title || '';
                if (tab.failure || state.icon || !state.loading) tab.icon = tab.failure ? '' : state.icon || '';
                tab.loading = state.loading;
                tab.canGoBack = state.canGoBack;
                tab.canGoForward = state.canGoForward;
                tab.audible = !!state.audible;
                tab.muted = !!state.muted;
                tab.capture = state.capture || tab.capture;
                if (!tab.loading && !tab.failure && (isWeb(tab.url) || isFile(tab.url))) {
                    onVisit(tab, { again: !wasLoading && tab.url === tab.visited });
                    tab.visited = tab.url;
                }
                changed();
            },
            didFocus: () => onFocus(),
            didRefuseCertificate: (info) => onCertificateRefused(info),
            decidePermission: (request) => (nodes.items().includes(tab) ? decidePermission(tab, request) : false),
            // A tab a page opened that has shown no page was opened for the file alone, so it goes once its question
            // is answered: after the answer is on its way, as a tab gone before its answer refuses the download.
            shouldDownload: async (download) => {
                if (!nodes.items().includes(tab)) return false;
                const save = await shouldDownload(tab, download);
                if (tab.opener && page.state.blank) setTimeout(() => close(tab));
                return save;
            },
            didReceiveNotification: (notification) => onNotification(tab, notification),
            didFind: (result) => {
                if (tab.page === page) onFound(tab, result);
            },
            // A file page following a link to the web: reopened here in the web session.
            shouldLeave: (url) => {
                if (isCurrentPage()) navigate(tab, url);
                return false;
            },
            openWindow: (opened, { url, activates }) => {
                if (!isCurrentPage()) return false;
                openWindow(opened, { url, activates, opener: tab });
            },
            didRequestClose: () => {
                if (isCurrentPage()) close(tab);
            },
        };
    }

    function retire(tab) {
        const { parent, index } = nodes.remove(tab);
        // One whose page has shown no page has nothing to come back to.
        if (tab.url !== START && !tab.page?.state.blank) {
            const { url, title, icon } = tab;
            closed.push({ url, title, icon, parent: parent === nodes.root ? undefined : parent.id, index });
            closed.splice(0, Math.max(0, closed.length - KEPT_CLOSED));
        }
        release(tab, tab.page);
    }

    function release(tab, page) {
        onRelease(tab);
        page?.close();
    }

    // A tab for `url` in no folder yet, its page made and listened to, or asleep, with none until it is woken.
    function tabOf(url, { id = nodes.newId(), title = '', icon = '', asleep = false }) {
        const tab = {
            id,
            page: null,
            url: canonical(url),
            title,
            icon,
            loading: false,
            canGoBack: false,
            canGoForward: false,
            // The tab whose page opened this one.
            opener: null,
            audible: false,
            muted: false,
            capture: { microphone: false, camera: false, screen: false },
            // How its page last failed to load, `{ url, kind }`, while that is what it shows, or null.
            failure: null,
            // The address of its page's last visit, or null.
            visited: null,
        };
        if (!asleep) wake(tab);
        return tab;
    }

    // A tab asleep is given its page, at its address, or `page`, a window a page opened.
    function wake(tab, page) {
        if (tab.page) return;
        tab.page = page ? fill(page) : pageFor(tab.url);
        tab.page.element.style.visibility = 'hidden';
        area.prepend(tab.page.element);
        tab.loading = true;
        listen(tab);
    }

    // Every tab's page fills the area, one over another; only the front one is shown.
    function pageFor(url) {
        return fill(web.page({ session: isFile(url) ? filesSession : webSession, url }));
    }

    function fill(page) {
        Object.assign(page.element.style, { position: 'absolute', inset: '0', width: '100%', height: '100%' });
        return page;
    }

    // Pages out of sight are hidden by visibility: a page element with nothing to draw into (display: none) comes
    // back blank or at the wrong size. The tab in front at the start shows the start page instead, and one whose page
    // failed to load the failure page.
    function showCurrent() {
        for (const tab of nodes.items())
            if (tab.page)
                tab.page.element.style.visibility =
                    tab === front && !atStart(tab) && !tab.failure ? 'visible' : 'hidden';
    }

    // A window a page opened at START is the page's, which may draw in it.
    function atStart(tab) {
        return tab.url === START && !tab.opener;
    }

    function changed() {
        showCurrent();
        onChange();
        persist();
    }

    function persist() {
        records.set('session', { tabs: nodes.root.children.map(recordOf), front: front.id, closed });
    }
}

// What the session record keeps of a node.
function recordOf(node) {
    if (!isFolder(node)) return { id: node.id, url: node.url, title: node.title, icon: node.icon };
    return { ...folderOf(node), children: node.children.map(recordOf) };
}

// What names a tab in a line: its title, else its file or site.
function tabLabel(tab) {
    return tab.title || placeOf(tab.url) || 'New tab';
}

module.exports = { START, tabList, tabLabel };
