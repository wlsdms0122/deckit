// The parts of the kit's web side (deckit-sdk/shell/ui), one for each of its folders, by group: `id` is its folder,
// `line` what it is, `calls` what a page reaches it by on `shell.ui` (none where the kit uses it inside other parts),
// and `kinds` the kinds, sizes and states the playground shows of it.
const GROUPS = Object.freeze(['basics', 'input', 'lists', 'overlays', 'drag and drop', 'layout', 'motion', 'tokens']);

const PARTS = Object.freeze(
    [
        {
            id: 'button',
            name: 'Button',
            group: 'basics',
            line: 'Buttons of words or an icon, toggles, switches, segmented choices, row actions and tooltips.',
            calls: ['button', 'iconButton', 'toggleButton', 'toggle', 'segmented', 'rowAction', 'tooltip'],
            kinds: [
                'plain',
                'primary',
                'destructive',
                'small',
                'medium',
                'large',
                'icon',
                'muted',
                'disabled',
                'toggle',
                'segmented',
                'tooltip',
            ],
        },
        {
            id: 'icon',
            name: 'Icon',
            group: 'basics',
            line: "The kit's icons by name, drawn as SVG at a size.",
            calls: ['icon', 'iconOf', 'sanitizeIcon'],
            kinds: ['12', '16', '20', '24'],
        },
        {
            id: 'app-icon',
            name: 'App Icon',
            group: 'basics',
            line: "A mod's app icon, or the default one where it has none.",
            calls: ['appIcon'],
            kinds: ['small', 'row', 'lead', 'grid', 'default'],
        },
        {
            id: 'part',
            name: 'Part',
            group: 'basics',
            line: 'Elements made, pressable and selectable, and the title bar of a window.',
            calls: ['element', 'pressable', 'selectable', 'titleBar'],
            kinds: ['element', 'pressable', 'selectable', 'title bar'],
        },
        {
            id: 'section',
            name: 'Section',
            group: 'basics',
            line: 'A heading over a body, folding or not, and a breadcrumb of a path.',
            calls: ['section', 'breadcrumb'],
            kinds: ['plain', 'foldable', 'actions', 'empty', 'breadcrumb'],
        },
        {
            id: 'notice',
            name: 'Notice',
            group: 'basics',
            line: 'What went wrong or what to look out for, where the result would be.',
            calls: ['notice'],
            kinds: ['failure', 'warning', 'details', 'action'],
        },
        {
            id: 'empty-state',
            name: 'Empty State',
            group: 'basics',
            line: 'What a place shows with nothing in it, and what to do about it.',
            calls: ['emptyState'],
            kinds: ['empty', 'hint'],
        },
        {
            id: 'loading',
            name: 'Loading',
            group: 'basics',
            line: 'A spinner, a loading line and the skeleton of a list on its way.',
            calls: ['spinner', 'loading', 'loading.skeleton'],
            kinds: ['spinner', 'small', 'large', 'busy', 'skeleton'],
        },
        {
            id: 'field',
            name: 'Field',
            group: 'input',
            line: 'A text field, a number stepper and a find bar.',
            calls: ['field', 'stepper', 'findBar'],
            kinds: ['text', 'icon', 'small', 'large', 'stepper', 'find'],
        },
        {
            id: 'menu',
            name: 'Menu',
            group: 'input',
            line: 'Menus, a select, a context menu, a floating toolbar and autocomplete.',
            calls: ['menu', 'select', 'contextMenu', 'floatingToolbar', 'autocomplete'],
            kinds: ['menu', 'select', 'context'],
        },
        {
            id: 'inline-edit',
            name: 'Inline Edit',
            group: 'input',
            line: 'Renames a label in place, refusing a name with why.',
            calls: ['inlineEdit'],
            kinds: ['rename'],
        },
        {
            id: 'color-picker',
            name: 'Colour Picker',
            group: 'input',
            line: 'A modal to pick a colour by saturation and value, hue, or its hex.',
            calls: ['colorPicker'],
            kinds: ['modal'],
        },
        {
            id: 'row',
            name: 'Row',
            group: 'lists',
            line: 'A row of a list, the list of rows and tabs.',
            calls: ['row', 'list', 'tabs', 'rowAction'],
            kinds: ['row', 'glyph', 'active', 'actions', 'small', 'large', 'tabs'],
        },
        {
            id: 'list',
            name: 'List',
            group: 'lists',
            line: 'The keyed list rows are drawn in, a listbox and the keys of a tree.',
            calls: ['list', 'listbox', 'tree'],
            kinds: ['keyed', 'tree', 'empty'],
        },
        {
            id: 'file-tree',
            name: 'File Tree',
            group: 'lists',
            line: 'Rows of a tree of files and folders that open, and drops into folders.',
            calls: ['treeRow', 'folderIcon', 'folderDrop', 'treeFolderAt', 'movesInto'],
            kinds: ['folder', 'icon'],
        },
        {
            id: 'scroll',
            name: 'Scroll',
            group: 'lists',
            line: 'What scrolls, faded at its edges, and whether a row is in sight.',
            calls: ['edgeFade', 'isFullyVisible'],
            kinds: ['edge', 'fade'],
        },
        {
            id: 'popover',
            name: 'Popover',
            group: 'overlays',
            line: 'A card about an anchor, put away by a press elsewhere or Escape.',
            calls: ['popover'],
            kinds: ['card'],
        },
        {
            id: 'modal',
            name: 'Modal',
            group: 'overlays',
            line: 'A card over the page that asks to confirm or cancel.',
            calls: ['modal'],
            kinds: ['confirm', 'destructive', 'extra'],
        },
        {
            id: 'dialog',
            name: 'Dialog',
            group: 'overlays',
            line: 'A modal that says something and asks for values; the Trash question.',
            calls: ['dialog', 'confirmTrash'],
            kinds: ['message', 'fields', 'trash'],
        },
        {
            id: 'quick-pick',
            name: 'Quick Pick',
            group: 'overlays',
            line: 'A field over a list of options to pick from by typing.',
            calls: ['quickPick'],
            kinds: ['options'],
        },
        {
            id: 'toast',
            name: 'Toast',
            group: 'overlays',
            line: 'What was just done, told at the bottom right for a while.',
            calls: ['toast'],
            kinds: ['done', 'failure', 'action'],
        },
        {
            id: 'layer',
            name: 'Layer',
            group: 'overlays',
            line: 'What draws over the page, in the order it came.',
            calls: ['layer'],
            kinds: ['over the page'],
        },
        {
            id: 'place',
            name: 'Place',
            group: 'overlays',
            line: 'Where a floating part lies by its anchor, kept in the window.',
            calls: [],
            kinds: ['below', 'at a point'],
        },
        {
            id: 'presentation',
            name: 'Presentation',
            group: 'overlays',
            line: 'What is presented over what, and which one Escape takes first.',
            calls: ['motion.keyed'],
            kinds: ['stacked'],
        },
        {
            id: 'drag',
            name: 'Drag',
            group: 'drag and drop',
            line: 'Things dragged from a source and dropped on a target of their kind.',
            calls: ['dragSource', 'dropTarget'],
            kinds: ['source', 'target'],
        },
        {
            id: 'sortable',
            name: 'Sortable',
            group: 'drag and drop',
            line: 'Rows of a list put in another order by dragging them.',
            calls: ['sortable'],
            kinds: ['reorder'],
        },
        {
            id: 'marquee',
            name: 'Marquee',
            group: 'drag and drop',
            line: 'Rows selected by a rectangle dragged over them.',
            calls: ['marquee'],
            kinds: ['select'],
        },
        {
            id: 'gesture',
            name: 'Gesture',
            group: 'drag and drop',
            line: 'A press that travels past a slop becomes a drag; the kit drags with it.',
            calls: [],
            kinds: ['drag', 'x'],
        },
        {
            id: 'pointer',
            name: 'Pointer',
            group: 'drag and drop',
            line: 'Where the pointer is, its hover intent and its capture during a drag.',
            calls: ['capturePointer'],
            kinds: ['hover intent', 'capture'],
        },
        {
            id: 'split-view',
            name: 'Split View',
            group: 'layout',
            line: 'A sidebar beside content, sized by its edge and folded away.',
            calls: ['splitView'],
            kinds: ['sidebar'],
        },
        {
            id: 'resizer',
            name: 'Resizer',
            group: 'layout',
            line: 'A handle that sizes something by its drag, giving past its bounds.',
            calls: ['resizer'],
            kinds: ['x'],
        },
        {
            id: 'sheet',
            name: 'Sheet',
            group: 'layout',
            line: "A page's own rules, adopted with the kit's.",
            calls: ['addStyle'],
            kinds: ['rules'],
        },
        {
            id: 'kit',
            name: 'Kit',
            group: 'layout',
            line: 'The `ui` a page draws with: every part made for the theme, frozen.',
            calls: ['(shell.ui)'],
            kinds: ['parts'],
        },
        {
            id: 'motion',
            name: 'Motion',
            group: 'motion',
            line: 'What comes, goes, glides, swells or folds, on the springs of the tokens.',
            calls: ['motion.come', 'motion.go', 'motion.glide', 'motion.swell', 'motion.fold', 'motion.appear'],
            kinds: ['come', 'swell', 'fold', 'appear'],
        },
        {
            id: 'token',
            name: 'Token',
            group: 'tokens',
            line: "The theme's custom properties every part is drawn with.",
            calls: [],
            kinds: ['colours', 'sizes'],
        },
        {
            id: 'color',
            name: 'Colour',
            group: 'tokens',
            line: 'Colours mixed, faded and the ink that reads on one.',
            calls: ['alpha', 'mix', 'onColor'],
            kinds: ['alpha', 'mix', 'on colour'],
        },
        {
            id: 'fonts',
            name: 'Fonts',
            group: 'tokens',
            line: 'The fonts installed, those to write text in and the monospaced ones.',
            calls: ['installedFonts', 'textFonts', 'monospacedFonts'],
            kinds: ['text', 'monospaced'],
        },
    ].map((part) => Object.freeze({ ...part, from: `deckit-sdk/shell/ui/${part.id}` }))
);

// The parts found by `text`, in the catalogue's order, a part whose name holds it before one whose group or one of
// whose kinds holds it; every part for nothing typed. Case is not told apart.
function search(text, parts = PARTS) {
    const words = String(text ?? '')
        .toLowerCase()
        .split(/\s+/)
        .filter(Boolean);
    if (!words.length) return [...parts];
    const holds = (fields) => words.every((word) => fields.some((field) => field.toLowerCase().includes(word)));
    const byName = parts.filter((part) => holds([part.name, part.id]));
    const byRest = parts.filter((part) => !byName.includes(part) && holds([part.name, part.group, ...part.kinds]));
    return [...byName, ...byRest];
}

// The parts of `parts` by group, in the order of GROUPS, a group with none left out.
function grouped(parts) {
    return GROUPS.map((group) => ({ group, parts: parts.filter((part) => part.group === group) })).filter(
        ({ parts: held }) => held.length
    );
}

module.exports = { GROUPS, PARTS, search, grouped };
