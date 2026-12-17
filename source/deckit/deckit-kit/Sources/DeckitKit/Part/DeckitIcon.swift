//
//  DeckitIcon.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

// The kit's icons by the names the web kit's `ui.icon` draws them under, each as the symbol that draws it here.
public enum DeckitIcon {
    public static let symbols: [String: String] = [
        "plus": "plus", "minus": "minus", "pencil": "pencil", "x": "xmark",
        "chevronDown": "chevron.down", "chevronUp": "chevron.up", "chevronsUpDown": "chevron.up.chevron.down",
        "filter": "line.3.horizontal.decrease", "replace": "arrow.left.arrow.right",
        "replaceAll": "arrow.triangle.swap", "chevronLeft": "chevron.left", "chevronRight": "chevron.right",
        "folder": "folder", "folderOpen": "folder", "folderPlus": "folder.badge.plus", "filePlus": "doc.badge.plus",
        "trash": "trash", "home": "house", "download": "arrow.down.to.line", "grid": "square.grid.2x2",
        "eye": "eye", "eyeOff": "eye.slash", "arrowUp": "arrow.up", "ellipsis": "ellipsis",
        "reload": "arrow.clockwise", "star": "star", "bookmark": "bookmark", "window": "rectangle",
        "externalWindow": "arrow.up.forward.app", "dockWindow": "dock.rectangle", "panelLeft": "sidebar.left",
        "panelTop": "rectangle.topthird.inset.filled", "puzzle": "puzzlepiece", "calendar": "calendar",
        "calendarDays": "calendar", "clock": "clock", "info": "info.circle", "keyboard": "keyboard",
        "layers": "square.3.layers.3d", "columns": "rectangle.split.3x1", "list": "list.bullet",
        "search": "magnifyingglass", "server": "server.rack", "play": "play", "square": "square",
        "power": "power", "globe": "globe", "gear": "gearshape", "sliders": "slider.horizontal.3",
        "link": "link", "mic": "mic", "video": "video", "monitor": "display", "mapPin": "mappin",
        "door": "door.left.hand.open", "shieldCheck": "checkmark.shield", "bell": "bell", "bellOff": "bell.slash",
        "volume": "speaker.wave.2", "volumeOff": "speaker.slash", "messageSquare": "message",
        "copy": "doc.on.doc", "check": "checkmark", "fileText": "doc.text", "wrapText": "text.alignleft",
        "grip": "line.3.horizontal", "anvil": "hammer", "brain": "brain", "layoutDashboard": "square.grid.2x2",
        "rocket": "airplane", "folders": "folder", "tableOfContents": "list.bullet.indent", "users": "person.2"
    ]

    // Whether the kit draws an icon of the name.
    public static func draws(_ name: String) -> Bool {
        symbols[name] != nil
    }
}
