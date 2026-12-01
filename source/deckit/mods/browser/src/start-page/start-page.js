const { placeOf } = require('../address/address.js');
const { favicon, faviconOf } = require('../favicon/favicon.js');
const { isFolder } = require('../tree/tree.js');

// The recent sites shown at the start.
const RECENT = 8;

// What a tab at the start shows (tab-list.js), drawn in the area of pages where its page is not shown: the sites
// visited last, from `history` (history.js), then the bookmarks, those at the top level first and then each folder's
// own, all as tiles, a press on one going to its page (`onOpen(page)`).
function startPage({ ui, history, onOpen }) {
    ui.addStyle(`
        .browser-start { position: absolute; inset: 0; overflow-y: auto; display: none; }
        .browser-start[data-shown] { display: block; }
        .browser-start-body { box-sizing: border-box; max-width: 720px; margin: 0 auto; padding: 56px 24px 40px; }
        .browser-start-group + .browser-start-group { margin-top: 32px; }
        .browser-start-heading {
            margin: 0 0 14px 4px;
            color: var(--deckit-muted);
            font: var(--deckit-type-label);
        }
        .browser-start-tiles { display: grid; grid-template-columns: repeat(auto-fill, 84px); gap: 18px 14px; }
        .browser-start-tile {
            display: flex;
            flex-direction: column;
            align-items: center;
            gap: 8px;
            padding: 0;
            border-radius: var(--deckit-radius-large);
            border: 0;
            background: none;
            color: var(--deckit-text);
            cursor: default;
        }
        .browser-start-icon {
            box-sizing: border-box;
            width: 64px;
            height: 64px;
            display: flex;
            align-items: center;
            justify-content: center;
            border-radius: var(--deckit-radius-large);
            background: var(--deckit-fill);
            color: var(--deckit-muted);
            font: var(--deckit-type-large);
            font-weight: 600;
            transition: background var(--deckit-press-fade) var(--deckit-press-curve);
        }
        .browser-start-icon img { width: 32px; height: 32px; object-fit: contain; border-radius: var(--deckit-radius-control); }
        .browser-start-favicon { transform: scale(2); }
        .browser-start-tile:hover .browser-start-icon { background: var(--deckit-hover); }
        .browser-start-title {
            width: 100%;
            font: var(--deckit-type-small);
            text-align: center;
            overflow: hidden;
            display: -webkit-box;
            -webkit-line-clamp: 2;
            -webkit-box-orient: vertical;
            overflow-wrap: anywhere;
        }
        .browser-start-empty { position: absolute; inset: 0; }
    `);
    const element = ui.element('div', { className: 'browser-start' });
    const body = ui.element('div', { className: 'browser-start-body' });
    const recent = ui.element('div');
    const marked = ui.element('div');
    body.append(recent, marked);
    const empty = ui.emptyState({
        icon: ui.icon('star', { size: 44 }),
        title: 'No pages yet',
        hint: 'Pages you visit, and pages you bookmark with the star in the address bar, show here.',
    });
    empty.element.classList.add('browser-start-empty');
    // Each recent site's icon box, by its address, kept while it is shown.
    let recentIcons = new Map();

    return { element, show, showRecent, setShown };

    // The bookmarks as they are now.
    function show(bookmarks) {
        const top = bookmarks.root.children;
        const groups = [
            { title: 'Bookmarks', items: top.filter((node) => !isFolder(node)) },
            ...top.filter(isFolder).map((folder) => ({ title: folder.title, items: folder.children })),
        ].map(({ title, items }) => ({ title, items: items.filter((node) => !isFolder(node)) }));
        marked.replaceChildren(...groups.filter(({ items }) => items.length).map(groupOf));
        fill();
    }

    // The recent sites as the history has them now.
    function showRecent() {
        const pages = history.recentSites(RECENT);
        const icons = new Map(pages.map((page) => [page.url, recentIcons.get(page.url) ?? favicon({ ui })]));
        recentIcons = icons;
        const tiles = pages.map((page) => {
            const icon = icons.get(page.url);
            icon.show(page);
            icon.element.classList.add('browser-start-favicon');
            return tileOf(page, icon.element);
        });
        recent.replaceChildren(...(tiles.length ? [groupOf({ title: 'Recently Visited', tiles })] : []));
        fill();
    }

    function fill() {
        element.replaceChildren(recent.childElementCount || marked.childElementCount ? body : empty.element);
    }

    function setShown(on) {
        element.toggleAttribute('data-shown', on);
    }

    // `tiles`, or a tile of each of `items`.
    function groupOf({ title, items, tiles = items.map((item) => tileOf(item)) }) {
        const group = ui.element('section', { className: 'browser-start-group' });
        const grid = ui.element('div', { className: 'browser-start-tiles' });
        grid.append(...tiles);
        group.append(ui.element('h2', { className: 'browser-start-heading', text: title }), grid);
        return group;
    }

    // A page's tile, `drawn` in its icon's place, or the page's favicon, or the first letter of its site.
    function tileOf(page, drawn) {
        const name = page.title || placeOf(page.url) || page.url;
        const tile = ui.element('button', { className: 'browser-start-tile' });
        tile.title = page.url;
        const icon = ui.element('span', { className: 'browser-start-icon' });
        const letter = () => (icon.textContent = (placeOf(page.url) || name).replace(/^www\./, '').charAt(0));
        const source = faviconOf(page);
        if (drawn) icon.append(drawn);
        else if (source) {
            const image = ui.element('img');
            Object.assign(image, { alt: '', draggable: false });
            image.addEventListener('error', letter);
            image.src = source;
            icon.append(image);
        } else letter();
        tile.append(icon, ui.element('span', { className: 'browser-start-title', text: name }));
        tile.addEventListener('click', () => onOpen(page));
        return tile;
    }
}

module.exports = { startPage };
