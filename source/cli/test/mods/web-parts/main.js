// A web mod whose window draws the kit's parts the walk reads how a web page draws and moves, on both hosts: a sidebar
// with its toggle beside a content with a title bar, text nothing styles, a primary button, a switch, a select of
// every face installed at the window's right edge and a short select under it, set to its middle choice so a key
// moving either way picks another. Its window opens as the app is opened.
class WebParts {
    attach(shell) {
        const { ui } = shell;
        ui.addStyle(`
            .parts-page { display: flex; flex-direction: column; width: 100%; height: 100%; overflow: hidden; }
            .parts-body { flex: 1 1 auto; min-height: 0; overflow-y: auto; padding: 4px 14px 16px; }
            .parts-row { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin: 8px 0; }
        `);
        const row = (...elements) => {
            const made = ui.element('div', { className: 'parts-row' });
            made.append(...elements);
            return made;
        };
        // A select reports a choice and its caller sets it, as an app keeps what is picked.
        const choice = ui.select({
            label: 'Choice',
            options: ['One', 'Two', 'Three'].map((label) => ({ value: label.toLowerCase(), label })),
            value: 'two',
            onChange: (value) => choice.set(value),
        });
        const body = ui.element('div', { className: 'parts-body' });
        body.append(
            row(
                ui.element('span', { text: 'Font' }),
                ui.select({ label: 'Font', options: ui.textFonts(), value: '' }).element
            ),
            row(ui.element('span', { text: 'Choice' }), choice.element),
            row(ui.element('span', { text: 'Wrap' }), ui.toggle({ label: 'Wrap', value: true }).element),
            row(
                ui.element('span', { text: 'Text nothing styles.' }),
                ui.button({ label: 'Save', variant: 'primary' }).element
            )
        );
        const page = ui.element('div', { className: 'parts-page' });
        page.append(ui.titleBar({ title: 'Web Parts', scroller: body }).element, body);
        const sidebar = ui.element('div', { text: 'Sidebar' });
        const split = ui.splitView({ sidebar, content: page });
        this.openWindow = () =>
            shell.windows.open({ name: 'main', titleBar: 'unified', content: split.element, width: 640, height: 480 });
    }

    open() {
        this.openWindow?.();
    }

    detach() {
        this.openWindow = null;
    }
}

module.exports = WebParts;
