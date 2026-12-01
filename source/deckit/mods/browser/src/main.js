const { parseAddress, hostOf } = require('./address/address.js');
const { bookmarkEditor } = require('./bookmark-editor/bookmark-editor.js');
const { itemOf } = require('./candidates/candidates.js');
const { downloadList } = require('./downloads/downloads.js');
const { findInPage } = require('./find-in-page/find-in-page.js');
const { history } = require('./history/history.js');
const { loadFailure } = require('./load-failure/load-failure.js');
const { settingsOf } = require('./settings/settings.js');
const { sitePrompter } = require('./site-prompter/site-prompter.js');
const { sidebar } = require('./sidebar/sidebar.js');
const { startPage } = require('./start-page/start-page.js');
const { store } = require('./store/store.js');
const { switcher, inFront } = require('./switcher/switcher.js');
const { START, tabList } = require('./tabs/tab-list.js');
const { toolbar } = require('./toolbar/toolbar.js');
const { viewKeys } = require('./keys/keys.js');

// The sites' notifications kept for a press, the latest.
const NOTICES_KEPT = 100;

class Browser {
    // What attach has put on screen for the commands, the addresses and didOpen() to reach, while it is attached:
    // `openWindow()` opens the Browser's window, or orders it front where it is open.
    screen = null;

    // The commands its manifest declares to `deckit/commands`, and the `http` and `https` addresses it declares to
    // `deckit/urls`, each taken from the exports for its id and run on the tabs in its window, open or not:
    // `show-notification` brings the window front, and `new-tab` at no address opens it where it is closed, as the
    // address is typed in it. A command run while the Browser is not attached says so, and an address that comes then
    // is passed on.
    start(deckit) {
        const onScreen = () => {
            if (!this.screen) throw new Error('Browser has no window to open');
            return this.screen;
        };
        const commands = {
            'new-tab': ({ url }) => onScreen().newTab(url),
            'reopen-tab': () => onScreen().reopenTab(),
            'show-notification': (args) => onScreen().showNotification(args),
            'switch-to-tab': (args) => onScreen().switchToTab(args),
            'open-bookmark': (args) => onScreen().openBookmark(args),
            'clear-history': () => onScreen().clearHistory(),
        };
        deckit.exports.register({
            connect: () => ({
                runCommand: async (id, args) => {
                    if (!Object.hasOwn(commands, id)) throw new Error(`Browser has no command ${id}`);
                    await commands[id](args ?? {});
                },
                openURL: async (url, { activates }) => {
                    const address = parseAddress(url);
                    if (!address) return false;
                    return !!this.screen && this.screen.openURL(address, { activates });
                },
            }),
        });
    }

    attach(shell, deckit, { web }) {
        const { theme, ui } = shell;
        const { storage } = deckit;
        const { values, records } = storage;
        const settings = settingsOf();
        deckit.dependencies.onConnect('deckit/configuration', (configuration) => settings.connect(configuration));

        let shown = false;
        // The owner of deckit/notifications while one is connected, and the sites' notifications posted to it, by the
        // key a press names, the latest kept.
        let notifications = null;
        const notices = new Map();
        let noticeSequence = 0;
        deckit.dependencies.onConnect('deckit/notifications', (connected) => {
            notifications = connected;
            return () => (notifications = null);
        });

        // Files get a session of their own (system.files), so a file page never holds the web's cookies.
        const webSession = web.session('web');
        const filesSession = web.session('files');
        const { bookmarks, certificates, sitePermissions } = store({ records, onBookmarksChange: showBookmarks });
        const visited = history({ records, onChange: () => start.showRecent() });
        const editor = bookmarkEditor({ ui, bookmarks });
        // The content is the toolbar, the window's title bar, over the area of pages.
        const content = ui.element('div', {
            style: { display: 'flex', flexDirection: 'column', width: '100%', height: '100%', overflow: 'hidden' },
        });
        const area = ui.element('div', { style: { position: 'relative', flex: '1 1 auto', overflow: 'hidden' } });
        const prompter = sitePrompter({
            ui,
            webSession,
            certificates,
            sitePermissions,
            isShown: () => shown,
            listTabs: () => tabs.list(),
            onAsk: (tab) => {
                if (tab !== tabs.front()) tabs.select(tab);
            },
        });
        const bar = toolbar({
            ui,
            trailing: downloadList({ ui, downloads: web.downloads, reveal: shell.reveal }).element,
            onBack: goBack,
            onForward: goForward,
            onReload: reload,
            onSitePermissions: () => prompter.editSitePermissions(tabs.front().url),
            onBookmark: () => editor.show(tabs.front()),
            onSubmit: go,
            offersFor: (text, count) => visited.match(text, count),
        });
        const find = findInPage({ ui, area, frontTab: () => tabs.front() });
        const start = startPage({ ui, history: visited, onOpen: (page) => go(page.url) });
        const failed = loadFailure({ ui, theme, values, onRetry: reload });
        const tabs = tabList({
            web: shell.web,
            records,
            area,
            webSession,
            filesSession,
            home,
            onChange: showTabs,
            onSelect: (tab, previous) => {
                if (tab !== previous) find.hide();
                prompter.askPending(tab);
            },
            onNavigate: () => prompter.clearAskedCertificates(),
            onVisit: (tab, { again }) => (again ? visited.saw(tab) : visited.visit(tab)),
            onRelease: (tab) => {
                prompter.release(tab);
                find.release(tab);
            },
            // A press in a page reaches this document only as the page taking the focus.
            onFocus: () => {
                editor.close();
            },
            onCertificateRefused: (info) => prompter.askCertificate(info),
            decidePermission: (tab, request) => prompter.askPermission(tab, request),
            shouldDownload: (tab, download) => prompter.askDownload(tab, download),
            onNotification: notify,
            onFound: (tab, result) => find.showCount(tab, result),
        });
        const sidePanel = sidebar({
            ui,
            chordOf: (name) => keys.chordOf(name),
            clipboard: deckit.clipboard,
            values,
            bookmarks,
            notAnAddress,
            onNewTab: (url, options) => tabs.add(url, options),
            onSelectTab: (tab) => tabs.select(tab),
            onCloseTab: (tab) => tabs.close(tab),
            onCloseOtherTabs: (tab) => tabs.closeOthers(tab),
            onPlaceTab: (node, parent, index) => tabs.place(node, parent, index),
            onNewTabFolder: (parent, index, node) => tabs.newFolder(parent, index, node),
            onChangeTabFolder: (folder, change) => tabs.changeFolder(folder, change),
            onUngroupTabs: (folder) => tabs.ungroup(folder),
            onCloseTabsIn: (folder) => tabs.closeTabsIn(folder),
            onDeleteTabFolder: (folder) => tabs.deleteFolder(folder),
            onOpenBookmark: (bookmark) => tabs.navigate(tabs.front(), bookmark.url),
            onOpenBookmarks: (node, parent) => tabs.openBookmarks(node, parent),
            onEditBookmark: (tab) => editor.show(tab),
        });

        area.append(start.element, failed.element);
        content.append(bar.element, area);
        // What was kept is handed back whole, and one entry the session does not take refuses all of it.
        const restored = (what) => (error) =>
            console.warn(`[browser] the ${what} kept were not restored: ${error.message}`);
        webSession.trust(certificates.all()).catch(restored('certificates'));
        webSession.allow(sitePermissions.all()).catch(restored('site permissions'));
        tabs.restore();
        showBookmarks();
        start.showRecent();

        // The window's own keys, while it is key.
        const keys = viewKeys(
            {
                newTab: { key: 'mod+t', run: () => newTab() },
                reopenTab: { key: 'mod+shift+t', run: reopenTab },
                find: { key: 'mod+f', run: openFind },
                closeTab: { key: 'mod+w', run: closeTab },
                address: { key: 'mod+l', run: editAddress },
                reload: { key: 'mod+r', run: reload },
                back: { key: 'mod+[', run: goBack },
                forward: { key: 'mod+]', run: goForward },
                ...Object.fromEntries(
                    [1, 2, 3, 4, 5, 6, 7, 8].map((number) => [
                        `tab${number}`,
                        { key: `mod+${number}`, run: () => showTab(number - 1) },
                    ])
                ),
                lastTab: { key: 'mod+9', run: () => showTab(-1) },
            },
            { log: 'browser', within: content }
        );
        this.endKeys = () => keys.listen(false);
        this.endFailure = () => failed.release();

        // The pages beside the sidebar's tabs and bookmarks, whose width and fold are kept as the person leaves them.
        const split = ui.splitView({
            sidebar: sidePanel.element,
            content,
            ...values.get('sidebar', {}),
            onChange: (kept) => values.set('sidebar', kept),
        });
        const openWindow = () =>
            shell.windows.open({
                name: 'main',
                titleBar: 'unified',
                content: split.element,
                didAppear() {
                    shown = true;
                    prompter.askPending(tabs.front());
                },
                didBecomeKey: () => {
                    keys.listen(true);
                    failed.setKey(true);
                },
                didResignKey: () => {
                    keys.listen(false);
                    failed.setKey(false);
                },
                didDisappear() {
                    shown = false;
                    failed.setKey(false);
                },
            });

        const actions = switcher({
            ui,
            tabs,
            bookmarks,
            show: openWindow,
            does: inFront({
                'new-tab': ({ url }) => newTab(url),
                'reopen-tab': reopenTab,
                'switch-to-tab': switchToTab,
                'open-bookmark': openBookmark,
                'clear-history': clearHistory,
                'close-tab': closeTab,
                'find-in-page': openFind,
                'edit-address': editAddress,
                reload,
                back: goBack,
                forward: goForward,
            }),
        });
        deckit.dependencies.onConnect('switcher/actions', (quickSwitcher) => quickSwitcher.setActions(actions));
        this.screen = {
            openWindow,
            // One at no address has its address typed in the window, opened where it is closed.
            newTab: (url) => {
                if (url === undefined && !shell.windows.list().length) openWindow();
                newTab(url);
            },
            reopenTab,
            showNotification,
            switchToTab,
            openBookmark,
            clearHistory,
            openURL,
        };

        function home() {
            return parseAddress(settings.get('homepage')) || START;
        }

        function showTabs() {
            sidePanel.showTabs(tabs.tree(), tabs.front());
            const front = tabs.front();
            start.setShown(tabs.atStart(front));
            failed.show(tabs.atStart(front) ? null : front.failure, { loading: front.loading });
            showBar();
        }

        function showBookmarks() {
            sidePanel.showBookmarks(bookmarks.tree());
            start.show(bookmarks.tree());
            showBar();
        }

        function showBar() {
            const tab = tabs.front();
            bar.show(tab, { bookmarked: bookmarks.has(tab.url) });
        }

        // One opened at no address given has its address edited.
        function newTab(url) {
            const address = url === undefined ? home() : parseAddress(url);
            if (!address) throw new Error(`${url} is not a web address`);
            tabs.add(address);
            if (url === undefined) editAddress();
        }

        function reopenTab() {
            if (!tabs.lastClosed()) throw new Error('No tab was closed');
            tabs.reopen();
        }

        function switchToTab({ tab }) {
            const found = itemOf(tabs.tree(), tab);
            if (!found) throw new Error(`There is no tab ${tab}`);
            tabs.select(found);
        }

        function openBookmark({ bookmark }) {
            const found = itemOf(bookmarks.tree(), bookmark);
            if (!found) throw new Error(`There is no bookmark ${bookmark}`);
            tabs.add(found.url);
        }

        // Forgets the pages visited, and says so.
        function clearHistory() {
            visited.clear();
            ui.toast('History cleared.');
        }

        // Counted from 0, or from the end when negative; a number past the last tab shows none.
        function showTab(index) {
            const tab = tabs.list().at(index);
            if (tab) tabs.select(tab);
        }

        function closeTab() {
            tabs.close(tabs.front());
        }

        // An address another mod asked to open, in a new tab, in front unless `activates` is false.
        function openURL(address, { activates }) {
            const front = activates !== false;
            if (front) openWindow();
            tabs.open(address, { activates: front });
            return true;
        }

        // The page goes to the address typed, or searches for the text, and takes the keyboard. Words typed before the
        // settings are read are searched nowhere.
        function go(text) {
            const tab = tabs.front();
            const address = parseAddress(text);
            const engine = settings.get('searchEngine');
            if (!address && !engine) return;
            tabs.navigate(tab, address || engine + encodeURIComponent(text));
            tab.page.focus();
        }

        // The address is edited with the bookmark editor gone.
        function editAddress() {
            editor.close();
            bar.edit();
        }

        function goBack() {
            tabs.front().page.back();
        }

        function goForward() {
            tabs.front().page.forward();
        }

        // A deliberate retry asks about a certificate again.
        function reload() {
            prompter.clearAskedCertificates();
            tabs.front().page.reload();
        }

        // A tab at the start, or at a page that failed to load, has no page to find in.
        function openFind() {
            const front = tabs.front();
            if (!tabs.atStart(front) && !front.failure) find.show();
        }

        // A site's notification, posted while an owner of deckit/notifications is connected and dropped while none is.
        async function notify(tab, notification) {
            if (!notifications) return;
            const site = hostOf(tab.url);
            const key = String(++noticeSequence);
            notices.set(key, notification);
            for (const old of [...notices.keys()].slice(0, -NOTICES_KEPT)) notices.delete(old);
            try {
                await notifications.post({
                    title: notification.title || site,
                    body: notification.body ? notification.body + ' · ' + site : site,
                    silent: notification.silent,
                    command: 'show-notification',
                    args: { tab: String(tab.id), notification: key },
                });
            } catch {
                notices.delete(key);
            }
        }

        // A press on a site's notification: its tab comes forward, and the site hears the press.
        function showNotification({ tab, notification }) {
            const found = tabs.list().find((each) => String(each.id) === tab);
            if (!found) throw new Error('The tab the notification came from is closed');
            openWindow();
            tabs.select(found);
            notices.get(notification)?.click();
            notices.delete(notification);
        }

        // What the bookmark dialog was given that is no address: it has closed, so a failure toast says so, and Try
        // Again opens it again with what was typed.
        function notAnAddress(text, retry) {
            ui.toast(`“${text}” is not a web address.`, {
                kind: 'failure',
                action: { label: 'Try Again', run: retry },
            });
        }
    }

    // Its window, opened as the app is opened with none open, as it launches too.
    didOpen() {
        this.screen?.openWindow();
    }

    detach() {
        this.screen = null;
        this.endFailure?.();
        this.endFailure = null;
        this.endKeys?.();
        this.endKeys = null;
    }
}

module.exports = Browser;
