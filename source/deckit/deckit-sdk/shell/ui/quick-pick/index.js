import * as ICON from '../icon/index.js';
import * as APP_ICON from '../app-icon/index.js';
import * as LIST from '../list/index.js';
import * as LISTBOX from '../list/listbox.js';
import * as TOKEN from '../token/index.js';

// MARK: - Property
const STYLE = `
    .deckit-quick-pick-bar { display: flex; align-items: center; }
    .deckit-quick-pick-chip {
        display: flex;
        align-items: center;
        gap: 6px;
        flex: 0 0 auto;
        height: 28px;
        margin-left: 8px;
        padding: 0 10px;
        border-radius: var(--deckit-radius-control);
        background: var(--deckit-selected);
        font: 600 var(--deckit-type-body);
        white-space: nowrap;
    }
    .deckit-quick-pick-chip[hidden] { display: none; }
    .deckit-quick-pick-chip svg { width: 15px; height: 15px; color: var(--deckit-muted); }
    .deckit-quick-pick-field {
        flex: 1 1 auto;
        min-width: 0;
        width: 100%;
        box-sizing: border-box;
        height: 48px;
        padding: 0 12px;
        border: 0;
        border-radius: var(--deckit-radius-medium);
        outline: none;
        background: transparent;
        color: inherit;
        font: var(--deckit-type-title);
        letter-spacing: var(--deckit-tracking-title);
    }
    .deckit-quick-pick-rule { margin: 2px 0 4px; border-top: var(--deckit-border); }
    .deckit-quick-pick-list { max-height: 44vh; overflow-y: auto; }
    .deckit-modal[data-align='fill'] .deckit-quick-pick-list { flex: 1 1 auto; min-height: 0; max-height: none; }
    .deckit-modal[data-drags] .deckit-quick-pick-field { --app-region: drag; }
    .deckit-modal[data-drags] .deckit-quick-pick-list { --app-region: no-drag; }
    .deckit-quick-pick-message { display: flex; align-items: center; gap: 8px; padding: 10px 12px; color: var(--deckit-muted); }
    .deckit-quick-pick-message:empty { display: none; }
    .deckit-quick-pick-message[data-alert] { color: var(--deckit-alert-ink); }
    .deckit-quick-pick-note {
        margin-top: 4px;
        padding: 6px 12px 2px;
        border-top: var(--deckit-border);
        color: var(--deckit-muted);
        font: var(--deckit-type-small);
    }
    .deckit-quick-pick-note:empty { display: none; }
`;

// MARK: - Initializer
// MARK: - Public
function make(theme, ui) {
    return { quickPick: (options) => quickPick(ui, options) };
}

// MARK: - Private
// A field over a list to pick from, on a modal at the top of the page. The caller says what the list holds
// (`set`), and hears what is typed (`onInput(text)`) and what is picked (`onPick(item, index)`). Items are drawn
// by `key`, `create` and `update`, as a keyed list draws them; `optionOf(item)` is null for an item that is no
// option (a heading), or else `{ disabled }`. The arrows move the active option and Enter picks it, or with
// `onEnter({ item, text })` hands both to the caller. `onKey(event)` has a key first and returns whether it took
// it. `onActive(item, index, { pointer })` hears the active option move, and `onCommandKey(held)` the Command
// key held down in it or let go. The field keeps the focus: a press anywhere else on the card leaves it there.
// With `fills` it is all the page draws, filling it, and with `drags` it drags the window it is in from anywhere but
// its list, the field too, which keeps the keyboard all the same, and `onHeight(px)` hears the height the page needs, for
// a window to fit it: the card as tall as its content with every row shown, `tallest` at most, past which the list
// scrolls, and the room around it. The card's height moves to a new one by `move`: the page is told before the card
// grows and once it has shrunk, so it moves inside it. `glass` is the modal's.
function quickPick(
    ui,
    {
        placeholder = '',
        value = '',
        fills = false,
        drags = false,
        glass = null,
        width = 'min(520px, calc(100vw - 48px))',
        key,
        create,
        update = null,
        optionOf = () => ({ disabled: false }),
        onInput = () => {},
        onPick,
        onEnter = null,
        onKey = () => false,
        onActive = () => {},
        onCommandKey = () => {},
        onHeight = null,
        tallest = Infinity,
        onClose,
    }
) {
    const chip = element('span', 'deckit-quick-pick-chip');
    chip.hidden = true;
    const field = element('input', 'deckit-quick-pick-field');
    field.spellcheck = false;
    field.placeholder = placeholder;
    field.setAttribute('role', 'combobox');
    field.setAttribute('aria-expanded', 'true');
    if (placeholder) field.setAttribute('aria-label', placeholder);
    field.value = value;
    const box = element('div', 'deckit-quick-pick-list');
    const message = element('div', 'deckit-quick-pick-message');
    const note = element('div', 'deckit-quick-pick-note');
    // A row that is no option, a heading, is no line of its own to whoever reads the list.
    const made = (item) => {
        const row = create(item);
        if (!optionOf(item) && !row.hasAttribute('role')) row.setAttribute('role', 'presentation');
        return row;
    };
    const rows = LIST.list({ element: box, key, create: made, update });
    let options = []; // the items that are options, as the listbox counts them
    const listbox = LISTBOX.listbox(box, {
        onPick: (index) => onPick(options[index], index),
        onActivate: (index, { pointer }) => onActive(options[index], index, { pointer }),
    });
    field.addEventListener('input', () => onInput(field.value));
    field.addEventListener('keyup', (event) => event.key === 'Meta' && onCommandKey(false));
    field.addEventListener('blur', () => onCommandKey(false));
    const modal = ui.modal({
        chrome: false,
        align: fills ? 'fill' : 'top',
        clear: true,
        drags,
        glass,
        width,
        onKey: handleKey,
        onClose,
        fill: (card) => {
            card.addEventListener('mousedown', (event) => event.target !== field && event.preventDefault());
            const bar = element('div', 'deckit-quick-pick-bar');
            bar.append(chip, field);
            card.append(bar, element('div', 'deckit-quick-pick-rule'), box, message, note);
            return field;
        },
    });

    // A key that composes text in an input method is the method's.
    function handleKey(event) {
        if (event.isComposing) return false;
        if (event.key === 'Meta') onCommandKey(true);
        if (onKey(event)) return true;
        if ((event.key === 'ArrowDown' || event.key === 'ArrowUp') && options.length) {
            listbox.move(event.key === 'ArrowDown' ? 1 : -1);
            return true;
        }
        if (event.key !== 'Enter') return false;
        const index = listbox.active();
        const item = index >= 0 ? options[index] : null;
        if (onEnter) onEnter({ item, text: field.value });
        else if (item) onPick(item, index);
        return true;
    }

    // `active` is the option made active, -1 for none; `message` is said under the list, after a spinner while
    // `loading` and as a failure with `alert`; `note` is at its foot.
    function set(items, { active = 0, message: said = '', note: noted = '', loading = false, alert = false } = {}) {
        rows.set(items);
        options = items.filter((item) => optionOf(item));
        listbox.set(
            options.map((item) => ({
                element: rows.elementOf(key(item)),
                disabled: !!optionOf(item).disabled,
            })),
            { active }
        );
        message.replaceChildren(...(loading ? [ui.spinner().element] : []), said);
        message.toggleAttribute('data-alert', alert);
        note.textContent = noted;
        measure();
    }

    // What the field searches in, shown before it: `{ icon, label }`, the icon as SVG markup, or null for none.
    function setScope(scope) {
        chip.hidden = !scope;
        const mark = scope?.appIcon
            ? APP_ICON.appIcon(scope.icon, { size: 'small' })
            : ICON.sanitize(scope?.icon ?? '');
        chip.replaceChildren(...(scope ? [mark, scope.label] : []));
    }

    // A row that changes size, as a face or an icon comes in, changes the height too: measured in a frame of its own,
    // as the window it tells changes the list's size again.
    let drawn = 0; // the card's height as it is set
    let shrinking = null; // the page told its new height once the card has shrunk to it
    if (fills && onHeight) {
        const view = box.ownerDocument.defaultView;
        new view.ResizeObserver(() => view.requestAnimationFrame(measure)).observe(box);
    }

    // What the card takes with every row shown, `tallest` at most: what is over the list and under it, and the rows in
    // it; nothing while it is not drawn. The room around the card is as wide below it as above.
    function measure() {
        const card = box.parentElement;
        if (!fills || !onHeight || !card?.isConnected) return;
        const outer = card.getBoundingClientRect();
        const list = box.getBoundingClientRect();
        const last = box.lastElementChild?.getBoundingClientRect();
        const rows = last ? last.bottom + box.scrollTop - list.top : 0;
        const height = Math.min(tallest, Math.ceil(list.top - outer.top + rows + outer.bottom - list.bottom));
        if (!(height > 0) || height === drawn) return;
        const page = height + 2 * Math.max(0, outer.top);
        const grows = height > drawn;
        drawn = height;
        clearTimeout(shrinking);
        if (grows) onHeight(page);
        card.style.height = height + 'px';
        if (!grows) shrinking = setTimeout(() => onHeight(page), TOKEN.MOTION.move.length);
    }

    // The text typed is the caller's to set too; one it sets is not heard as typed.
    return {
        text: () => field.value,
        setText: (text) => (field.value = text),
        setPlaceholder: (text) => {
            field.placeholder = text;
            field.setAttribute('aria-label', text);
        },
        setScope,
        // The field takes the keyboard with its text selected, to type over.
        focus: () => field.select(),
        set,
        move: (by) => listbox.move(by),
        active: () => listbox.active(),
        close: () => modal.close(),
    };
}

function element(tag, className) {
    const made = document.createElement(tag);
    made.className = className;
    return made;
}

export { STYLE, make };
