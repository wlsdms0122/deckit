//
//  NSMenu+MenuBar.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

extension NSMenu {
    // MARK: - Public
    // The app's menu bar: the app's menu, and the Edit menu a text field's keys go through, each item with the action
    // and the key the system gives it. Closing and minimizing a window are the shell's keys, which come after the
    // content, so it has neither.
    @MainActor
    public static func menuBar() -> NSMenu {
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? ProcessInfo.processInfo.processName
        let bar = NSMenu(title: "")
        bar.addItem(menu(name, [
            item("About \(name)", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            item("Hide \(name)", #selector(NSApplication.hide(_:)), key: "h"),
            item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), key: "h", modifiers: [
                .command,
                .option
            ]),
            item("Show All", #selector(NSApplication.unhideAllApplications(_:))),
            .separator(),
            item("Quit \(name)", #selector(NSApplication.terminate(_:)), key: "q")
        ]))
        bar.addItem(menu("Edit", [
            item("Undo", Selector(("undo:")), key: "z"),
            item("Redo", Selector(("redo:")), key: "Z"),
            .separator(),
            item("Cut", #selector(NSText.cut(_:)), key: "x"),
            item("Copy", #selector(NSText.copy(_:)), key: "c"),
            item("Paste", #selector(NSText.paste(_:)), key: "v"),
            item("Select All", #selector(NSText.selectAll(_:)), key: "a")
        ]))

        return bar
    }

    // MARK: - Private
    // An item of the bar titled `title` whose menu holds `items`.
    @MainActor
    private static func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let menu = NSMenu(title: title)
        menu.items = items
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu

        return item
    }

    // An item sending `action` to the first responder that takes it, at `key` held with `modifiers`; a key written in
    // capitals holds shift too.
    @MainActor
    private static func item(
        _ title: String,
        _ action: Selector,
        key: String = "",
        modifiers: NSEvent.ModifierFlags = .command
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers

        return item
    }
}
