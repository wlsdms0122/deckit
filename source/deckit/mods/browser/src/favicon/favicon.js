const { hrefOf } = require('../address/address.js');

// The icon of a page ({ url, icon, loading }) in a 16px box: its favicon, or a globe where it has none or its favicon
// fails. `show(page)` draws the page in the box as it is now: an icon the same as the one drawn stays as it is, and
// another one takes its place once it has loaded, so the box holds an icon throughout a load. A box with nothing
// drawn yet shows a 12px spinner while the page loads, once the load has taken the kit's wait.
function favicon({ ui }) {
    const element = ui.element('span', {
        style: {
            flex: '0 0 auto',
            width: '16px',
            height: '16px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
        },
    });
    let source = null; // the address of the icon drawn or on its way, '' for the globe, null before the first

    return { element, show };

    function show(page) {
        if (source === null && page.loading) {
            if (!element.firstChild) element.append(ui.spinner({ size: 12, wait: true }).element);
            return;
        }
        const wanted = faviconOf(page);
        if (wanted === source) return;
        source = wanted;
        if (!wanted) return globe();
        const image = ui.element('img', {
            style: { width: '16px', height: '16px', objectFit: 'contain', borderRadius: '3px' },
        });
        image.alt = '';
        image.draggable = false;
        image.src = wanted;
        image.decode().then(
            () => source === wanted && draw(image),
            () => source === wanted && globe()
        );
    }

    function globe() {
        element.style.color = 'var(--deckit-muted)';
        element.innerHTML = ui.icon('globe', { size: 16 });
    }

    function draw(image) {
        element.style.color = '';
        element.replaceChildren(image);
    }
}

// The icon of a tab or a bookmark. A page that names no icon usually has /favicon.ico; a file has none.
function faviconOf({ url, icon }) {
    if (icon) return icon;
    if (!/^https?:/i.test(url)) return '';
    return hrefOf('/favicon.ico', url) ?? '';
}

module.exports = { favicon, faviconOf };
