//
//  PlaygroundCatalogue.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

// Every public part of DeckitKit the playground shows, in list order, and the search over them.
enum PlaygroundCatalogue {
    static let parts: [PlaygroundPart] = [
        PlaygroundPart(
            "button",
            name: "Button",
            line: "A labelled button, plain or primary, in two sizes.",
            kitType: "DeckitButton",
            group: .basics,
            keywords: ["ButtonVariant", "ButtonSize", "press"]
        ),
        PlaygroundPart(
            "icon-button",
            name: "Icon button",
            line: "A button that is a kit icon, named for reading.",
            kitType: "DeckitIconButton",
            group: .basics,
            keywords: ["muted", "symbol"]
        ),
        PlaygroundPart(
            "icon",
            name: "Icon",
            line: "The kit's icon names and the symbols they draw.",
            kitType: "DeckitIcon",
            group: .basics,
            keywords: ["symbol", "glyph"]
        ),
        PlaygroundPart(
            "app-icon",
            name: "App icon",
            line: "An app's picture from its icon, in each size an app list uses.",
            kitType: "DeckitAppIcon",
            group: .basics,
            keywords: ["AppIconSize", "image"]
        ),
        PlaygroundPart(
            "text",
            name: "Text",
            line: "Words in the kit's body type, read as text.",
            kitType: "DeckitText",
            group: .basics,
            keywords: ["label", "words"]
        ),
        PlaygroundPart(
            "spinner",
            name: "Spinner",
            line: "A turning mark while something is busy.",
            kitType: "DeckitSpinner",
            group: .basics,
            keywords: ["loading", "busy"]
        ),
        PlaygroundPart(
            "notice",
            name: "Notice",
            line: "A failure or a warning in place, with details and an action.",
            kitType: "DeckitNotice",
            group: .basics,
            keywords: ["NoticeKind", "PartAction", "error", "alert"]
        ),
        PlaygroundPart(
            "empty-state",
            name: "Empty state",
            line: "What a place with nothing in it says, with a hint and actions.",
            kitType: "DeckitEmptyState",
            group: .basics,
            keywords: ["empty", "blank"]
        ),
        PlaygroundPart(
            "title-bar",
            name: "Title bar",
            line: "A window's title with its leading and trailing controls.",
            kitType: "DeckitTitleBar",
            group: .basics,
            keywords: ["header", "window"]
        ),
        PlaygroundPart(
            "field",
            name: "Field",
            line: "A text field with a glyph, clearable, telling its text on Return.",
            kitType: "DeckitField",
            group: .input,
            keywords: ["input", "textbox", "search"]
        ),
        PlaygroundPart(
            "inline-edit",
            name: "Inline edit",
            line: "Words that turn into a field to rename them, refusing what the owner refuses.",
            kitType: "DeckitInlineEdit",
            group: .input,
            keywords: ["rename", "edit"]
        ),
        PlaygroundPart(
            "toggle",
            name: "Toggle",
            line: "A switch, checked or not, and one that is disabled.",
            kitType: "DeckitToggle",
            group: .form,
            keywords: ["switch", "checkbox", "on"]
        ),
        PlaygroundPart(
            "select",
            name: "Select",
            line: "A button that opens its choices and shows the chosen one.",
            kitType: "DeckitSelect, PartChoice",
            group: .form,
            keywords: ["combobox", "popup", "choice"]
        ),
        PlaygroundPart(
            "segmented",
            name: "Segmented",
            line: "A few choices side by side, the chosen one on a thumb.",
            kitType: "DeckitSegmented",
            group: .form,
            keywords: ["radiogroup", "radio", "tabs"]
        ),
        PlaygroundPart(
            "stepper",
            name: "Stepper",
            line: "A number with a step down and up, kept in a range, with a unit.",
            kitType: "DeckitStepper",
            group: .form,
            keywords: ["spinbutton", "number"]
        ),
        PlaygroundPart(
            "key-recorder",
            name: "Key recorder",
            line: "A key cell that records the next key pressed through the shell.",
            kitType: "DeckitKeyRecorder",
            group: .form,
            keywords: ["shortcut", "keystroke", "ShellKeys"]
        ),
        PlaygroundPart(
            "chip",
            name: "Chip",
            line: "Words on a capsule, removable or not.",
            kitType: "DeckitChip",
            group: .form,
            keywords: ["tag", "badge", "token"]
        ),
        PlaygroundPart(
            "section",
            name: "Section",
            line: "A titled card that holds a section's rows.",
            kitType: "DeckitSection",
            group: .form,
            keywords: ["well", "card", "group"]
        ),
        PlaygroundPart(
            "selectable-text",
            name: "Selectable text",
            line: "Words a person can select and copy.",
            kitType: "DeckitSelectableText",
            group: .form,
            keywords: ["copy", "selection"]
        ),
        PlaygroundPart(
            "contents",
            name: "Contents",
            line: "A split view whose table of contents scrolls to each section and marks the one in view.",
            kitType: "DeckitContents, ContentsSection",
            group: .form,
            keywords: ["split", "sidebar", "navigation", "table of contents"]
        ),
        PlaygroundPart(
            "files-drop",
            name: "Files drop",
            line: "A view that takes files dropped on the window from outside the app.",
            kitType: "filesDrop",
            group: .form,
            keywords: ["drop", "files", "ShellFiles"]
        ),
        PlaygroundPart(
            "menu-button",
            name: "Menu button",
            line: "A button that opens a menu of items under it.",
            kitType: "MenuButton",
            group: .input,
            keywords: ["MenuItem", "select", "dropdown"]
        ),
        PlaygroundPart(
            "menu",
            name: "Menu",
            line: "A menu opened by the owner, below the view it is on.",
            kitType: "View.deckitMenu",
            group: .input,
            keywords: ["MenuItem", "anchored", "checked"]
        ),
        PlaygroundPart(
            "context-menu",
            name: "Context menu",
            line: "A menu on a secondary click, at the pointer or at a point.",
            kitType: "View.deckitContextMenu",
            group: .input,
            keywords: ["MenuItem", "right click", "secondary"]
        ),
        PlaygroundPart(
            "row",
            name: "Row",
            line: "A row of a list with its glyph, active or not, in two sizes.",
            kitType: "DeckitRow",
            group: .lists,
            keywords: ["RowSize", "item"]
        ),
        PlaygroundPart(
            "list",
            name: "List",
            line: "Rows by key, scrolling past a number of rows.",
            kitType: "DeckitList",
            group: .lists,
            keywords: ["maxRows", "scroll"]
        ),
        PlaygroundPart(
            "listbox",
            name: "Listbox",
            line: "Rows one of which is picked, stepped by the arrows, in columns.",
            kitType: "DeckitListbox",
            group: .lists,
            keywords: ["pick", "grid", "columns", "keys"]
        ),
        PlaygroundPart(
            "quick-pick",
            name: "Quick pick",
            line: "A field over a list it filters, with headings and options it does not pick.",
            kitType: "DeckitQuickPick",
            group: .overlays,
            keywords: ["QuickPickKind", "QuickPickScope", "palette", "search"]
        ),
        PlaygroundPart(
            "modal",
            name: "Modal",
            line: "A card on glass that fills its window and holds every press.",
            kitType: "DeckitModal",
            group: .overlays,
            keywords: ["dialog", "card", "glass"]
        ),
        PlaygroundPart(
            "toast",
            name: "Toast",
            line: "A short word on what happened, done or failed, with an action.",
            kitType: "DeckitToast",
            group: .overlays,
            keywords: ["ToastKind", "status", "message"]
        ),
        PlaygroundPart(
            "press",
            name: "Press",
            line: "A press on a view, let go over it, as the kit's controls take one.",
            kitType: "View.press",
            group: .dragAndDrop,
            keywords: ["click", "tap", "modifier"]
        ),
        PlaygroundPart(
            "wheel",
            name: "Wheel",
            line: "The wheel's scroll over a view, told as a distance.",
            kitType: "View.wheel",
            group: .dragAndDrop,
            keywords: ["scroll", "modifier"]
        ),
        PlaygroundPart(
            "drag-and-drop",
            name: "Drag and drop",
            line: "In a drag area, a source carries a kind and a payload; a target of that kind takes it.",
            kitType: "View.dragArea, View.dragSource, View.dropTarget, View.dropMark",
            group: .dragAndDrop,
            keywords: ["DragCarried", "DropPlace", "drag", "drop", "modifier"]
        ),
        PlaygroundPart(
            "drags-window",
            name: "Drags window",
            line: "A view a drag on moves its window, as a title bar does.",
            kitType: "View.dragsWindow",
            group: .dragAndDrop,
            keywords: ["move", "window", "modifier"]
        ),
        PlaygroundPart(
            "motion",
            name: "Motion",
            line: "How a view comes on screen and goes, by the enter and exit springs.",
            kitType: "DeckitMotion",
            group: .motion,
            keywords: ["transition", "animation", "way", "reduced"]
        ),
        PlaygroundPart(
            "springs",
            name: "Springs",
            line: "The kit's springs: enter, exit, move and press.",
            kitType: "DeckitToken, TokenMotion",
            group: .motion,
            keywords: ["animation", "spring", "enter", "exit"]
        ),
        PlaygroundPart(
            "tone",
            name: "Tone",
            line: "The look's colours, dark and light.",
            kitType: "TokenLook, TokenColour",
            group: .tokens,
            keywords: ["colour", "color", "theme", "ShellLook"]
        ),
        PlaygroundPart(
            "glass",
            name: "Glass",
            line: "The look's glass colour and how much of it lies over the material.",
            kitType: "TokenLook",
            group: .tokens,
            keywords: ["material", "blur", "glassColour"]
        ),
        PlaygroundPart(
            "seat-colours",
            name: "Seat colours",
            line: "The colour of each seat, in the look.",
            kitType: "DeckitToken",
            group: .tokens,
            keywords: ["seats", "colour", "color"]
        ),
        PlaygroundPart(
            "sizes",
            name: "Sizes and type",
            line: "The kit's radii, margins and its body type step.",
            kitType: "DeckitToken, TokenTypeStep",
            group: .tokens,
            keywords: ["radius", "margin", "font", "type"]
        ),
        PlaygroundPart(
            "web-view",
            name: "Web view",
            line: "A web page laid in the view, here the Playground's own page from its folder.",
            kitType: "DeckitWebView, ShellWeb, WebPage",
            group: .web,
            keywords: ["page", "browser", "site", "html"]
        ),
        PlaygroundPart(
            "split-view",
            name: "Split view",
            line: "A sidebar beside the content, folded by its toggle and sized by its divider.",
            kitType: "DeckitSplitView",
            group: .browser,
            keywords: ["sidebar", "divider", "fold"]
        ),
        PlaygroundPart(
            "tree",
            name: "Tree",
            line: "Items and the groups they are in, the arrows stepping, unfolding and folding.",
            kitType: "DeckitTree, TreeNode",
            group: .browser,
            keywords: ["outline", "group", "tabs", "disclosure"]
        ),
        PlaygroundPart(
            "combobox",
            name: "Address field",
            line: "A field whose candidates open under it as one types, the arrows picking and Return choosing.",
            kitType: "DeckitCombobox",
            group: .browser,
            keywords: ["autocomplete", "candidates", "suggestions", "url"]
        ),
        PlaygroundPart(
            "find-bar",
            name: "Find bar",
            line: "A field to find in a page, with its count, previous and next, and a button to put it away.",
            kitType: "DeckitFindBar",
            group: .browser,
            keywords: ["search", "match", "count", "find in page"]
        ),
        PlaygroundPart(
            "popover",
            name: "Popover",
            line: "A card under its anchor, put away by a press outside it or Escape.",
            kitType: "deckitPopover",
            group: .browser,
            keywords: ["dialog", "card", "downloads", "anchor"]
        ),
        PlaygroundPart(
            "color-picker",
            name: "Colour picker",
            line: "An area and a hue strip to pick a colour by a press and its drag, and a field of its hex.",
            kitType: "DeckitColorPicker, DeckitColorModal, PickedColour",
            group: .browser,
            keywords: ["color", "hue", "hex", "swatch", "modal"]
        )
    ]

    // The parts every word of `query` finds, all of them for a blank query.
    static func search(_ query: String) -> [PlaygroundPart] {
        parts.filter { $0.matches(query) }
    }

    // The groups holding any of `parts`, in group order, each with its parts in list order.
    static func shelves(_ parts: [PlaygroundPart]) -> [PlaygroundShelf] {
        PlaygroundGroup.allCases.compactMap { group in
            let found = parts.filter { $0.group == group }
            return found.isEmpty ? nil : PlaygroundShelf(group: group, parts: found)
        }
    }

    // The part of `id`.
    static func part(_ id: String) -> PlaygroundPart? {
        parts.first { $0.id == id }
    }
}
