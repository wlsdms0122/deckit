//
//  WebPageView+Put.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import WebKit

// Input put into the view for a seat that is not the machine's: straight to the view, which is not given the keyboard,
// and never through the window, so what has the window's keyboard and the order of its views stay.
extension WebPageView {
    // MARK: - Property
    // The options of a clipboard event a seat's copy, cut or paste makes, carrying the transfer `data`.
    static let clipboardEvent = "{ clipboardData: data, bubbles: true, cancelable: true, composed: true }"

    // What a key the web names by a word types, as AppKit's events carry it.
    static let characters: [String: String] = [
        "Enter": "\r",
        "Tab": "\t",
        "Escape": "\u{1B}",
        "Backspace": "\u{7F}",
        "ArrowUp": String(UnicodeScalar(NSUpArrowFunctionKey)!),
        "ArrowDown": String(UnicodeScalar(NSDownArrowFunctionKey)!),
        "ArrowLeft": String(UnicodeScalar(NSLeftArrowFunctionKey)!),
        "ArrowRight": String(UnicodeScalar(NSRightArrowFunctionKey)!),
        "Delete": String(UnicodeScalar(NSDeleteFunctionKey)!),
        "Home": String(UnicodeScalar(NSHomeFunctionKey)!),
        "End": String(UnicodeScalar(NSEndFunctionKey)!),
        "PageUp": String(UnicodeScalar(NSPageUpFunctionKey)!),
        "PageDown": String(UnicodeScalar(NSPageDownFunctionKey)!)
    ]

    // MARK: - Public
    // `event` put into the page for what `source` names: each key and each press or let go of the main button made for
    // it is handed to `handing` before the view has it, a key going no further where `handing` answers it was taken.
    func put(_ event: Put, source: String, handing: (NSEvent) -> Bool) throws {
        let window = try shownWindow()
        Self.step()
        switch event {
        case let .pointer(pointer):
            try put(pointer, source: source, in: window, handing: handing)

        case let .key(key):
            let modifier = Put.modifierKeys[key.code.name]
            let type: NSEvent.EventType = modifier != nil ? .flagsChanged : key.isDown ? .keyDown : .keyUp
            let characters = modifier != nil ? "" : Self.characters[key.key] ?? key.key
            var flags = key.modifiers
            if let modifier { if key.isDown { flags.insert(modifier) } else { flags.remove(modifier) } }
            guard let made = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: key.isRepeat,
                keyCode: key.code.value
            ) else {
                throw PutError("no event of the key")
            }
            switch type {
            case .flagsChanged:
                flagsChanged(with: made)

            case .keyDown:
                guard !handing(made) else { return }
                keyDown(with: made)

            default:
                guard !handing(made) else { return }
                keyUp(with: made)
            }

        case let .paste(text):
            paste(text)

        case let .text(text):
            guard let client = self as AnyObject as? NSTextInputClient else {
                throw PutError("the page takes no text")
            }
            let none = NSRange(location: NSNotFound, length: 0)
            switch text {
            case let .insert(text):
                client.insertText(text, replacementRange: none)

            case let .compose(text):
                let end = NSRange(location: (text as NSString).length, length: 0)
                client.setMarkedText(text, selectedRange: end, replacementRange: none)

            case .commit:
                client.unmarkText()

            case .cancel:
                client.setMarkedText("", selectedRange: NSRange(location: 0, length: 0), replacementRange: none)
                client.unmarkText()
            }
        }
    }

    // `text` pasted for a seat: the page's focused element hears a paste of it as the machine's, and where the page
    // does not prevent it the text goes in at the selection, an edit the view's undo takes back. An empty one does
    // nothing.
    func paste(_ text: String) {
        guard !text.isEmpty, let json = try? JSONEncoder().encode(text), let given = String(data: json, encoding: .utf8)
        else { return }
        let script = """
            const text = \(given);
            const data = new DataTransfer();
            data.setData('text/plain', text);
            const event = new ClipboardEvent('paste', \(Self.clipboardEvent));
            (document.activeElement ?? document).dispatchEvent(event);
            if (!event.defaultPrevented) document.execCommand('insertText', false, text);
            """
        callAsyncJavaScript(script, arguments: [:], in: nil, in: .world(name: "deckit"))
    }

    // What the app's menu does for `event`, a key down put for a seat, had it been the machine's key: the action of the
    // menu's item whose key equivalent it is, sent to the view, where the view takes that action. One the view does
    // not take, as the app's own are, is done nowhere. A copy, a cut and a paste reach no clipboard of the machine's:
    // a copy or a cut is heard by the page, its text handed to `copied`, and a paste is done nowhere, a seat pasting
    // only by the event (paste(_:)).
    func edit(_ event: NSEvent, copied: @escaping @MainActor (String) -> Void) {
        guard event.type == .keyDown,
              let item = NSApp.mainMenu.flatMap({ Self.item(of: event, in: $0) }),
              let action = item.action,
              responds(to: action) else { return }
        switch action {
        case #selector(NSText.copy(_:)): copy("copy", copied: copied)
        case #selector(NSText.cut(_:)): copy("cut", copied: copied)
        case #selector(NSText.paste(_:)), #selector(NSTextView.pasteAsPlainText(_:)): return
        default: NSApp.sendAction(action, to: self, from: item)
        }
    }

    // The window the view shows in, which takes input made for it; none while it is off screen.
    func shownWindow() throws -> NSWindow {
        guard let window, !isHiddenOrHasHiddenAncestor else {
            throw OffScreen()
        }

        return window
    }

    // MARK: - Private
    // A copy or a cut, `kind`, heard by the page's focused element as the machine's: the text, what the page set for it
    // where it prevented the event or else what is selected, is handed to `copied`, and a cut the page did not prevent
    // deletes what is selected, an edit the view's undo takes back.
    private func copy(_ kind: String, copied: @escaping @MainActor (String) -> Void) {
        let script = """
            const data = new DataTransfer();
            const event = new ClipboardEvent('\(kind)', \(Self.clipboardEvent));
            (document.activeElement ?? document).dispatchEvent(event);
            if (event.defaultPrevented) return data.getData('text/plain');
            const text = getSelection().toString();
            if (event.type === 'cut') document.execCommand('delete');
            return text;
            """
        callAsyncJavaScript(script, arguments: [:], in: nil, in: .world(name: "deckit")) { result in
            MainActor.assumeIsolated {
                guard case let .success(text as String) = result else { return }
                copied(text)
            }
        }
    }

    // The item of `menu` or of a menu under it whose key equivalent `event` is.
    private static func item(of event: NSEvent, in menu: NSMenu) -> NSMenuItem? {
        let held: NSEvent.ModifierFlags = [.command, .control, .option, .shift]
        let typed = (event.charactersIgnoringModifiers ?? "").lowercased()
        guard !typed.isEmpty else { return nil }
        for item in menu.items {
            if let found = item.submenu.flatMap({ Self.item(of: event, in: $0) }) { return found }
            let equivalent = item.keyEquivalent
            guard !equivalent.isEmpty, equivalent.lowercased() == typed else { continue }
            // An equivalent written in capitals holds shift, whatever its mask says.
            var mask = item.keyEquivalentModifierMask.intersection(held)
            if equivalent != equivalent.lowercased() { mask.insert(.shift) }
            if mask == event.modifierFlags.intersection(held) { return item }
        }

        return nil
    }

    // An event of the app's own that carries nothing: the app ends the undo step of the edits before it, as it does
    // at each event of the machine's devices.
    private static func step() {
        guard let event = NSEvent.otherEvent(
            with: .applicationDefined,
            location: .zero,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: 0,
            context: nil,
            subtype: 0,
            data1: 0,
            data2: 0
        ) else { return }
        NSApp.postEvent(event, atStart: false)
    }

    // The buttons the seat holds are the system's while its event is made into the page's, and no other seat's: the
    // page's event is made before the view answers (WebPageView.put).
    private func put(
        _ pointer: Put.Pointer,
        source: String,
        in window: NSWindow,
        handing: (NSEvent) -> Bool
    ) throws {
        let held = HeldButtons.held(by: source) { held in
            if let buttons = pointer.buttons {
                held = buttons.reduce(0) { $0 | Put.bit(of: $1) }
            } else if pointer.kind == .down {
                held |= Put.bit(of: pointer.button)
            } else if pointer.kind == .up {
                held &= ~Put.bit(of: pointer.button)
            }
        }
        let location = convert(pointer.point, to: nil)
        if pointer.kind == .scroll {
            let made = try Self.scroll(by: pointer.delta, at: location, modifiers: pointer.modifiers, in: window)
            return HeldButtons.while(held) { scrollWheel(with: made) }
        }
        let side = pointer.kind == .move ? (held & 1 != 0 ? 0 : held & 2 != 0 ? 2 : 1) : pointer.button
        let type: NSEvent.EventType = switch (pointer.kind, side) {
        case (.down, 0): .leftMouseDown
        case (.down, 2): .rightMouseDown
        case (.down, _): .otherMouseDown
        case (.up, 0): .leftMouseUp
        case (.up, 2): .rightMouseUp
        case (.up, _): .otherMouseUp
        case (_, 0) where held != 0: .leftMouseDragged
        case (_, 2) where held != 0: .rightMouseDragged
        case (_, _) where held != 0: .otherMouseDragged
        default: .mouseMoved
        }
        guard let made = NSEvent.mouseEvent(
            with: type,
            location: location,
            modifierFlags: pointer.modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: pointer.kind == .move ? 0 : max(pointer.count, 1),
            pressure: pointer.kind == .down || (pointer.kind == .move && held != 0) ? 1 : 0
        ) else {
            throw PutError("no event of the pointer")
        }
        if type == .leftMouseDown || type == .leftMouseUp { _ = handing(made) }
        HeldButtons.while(held) {
            put {
                switch type {
                case .leftMouseDown: self.mouseDown(with: made)
                case .rightMouseDown: self.rightMouseDown(with: made)
                case .otherMouseDown: self.otherMouseDown(with: made)
                case .leftMouseUp: self.mouseUp(with: made)
                case .rightMouseUp: self.rightMouseUp(with: made)
                case .otherMouseUp: self.otherMouseUp(with: made)
                case .leftMouseDragged: self.mouseDragged(with: made)
                case .rightMouseDragged: self.rightMouseDragged(with: made)
                case .otherMouseDragged: self.otherMouseDragged(with: made)
                default: self.moved(put: made)
                }
            }
        }
    }

    // A turn of the wheel by `delta` points at `location` in `window`. An event made of one the system would send has
    // no window, so its place in the window is read as the screen's and given as such.
    private static func scroll(
        by delta: CGVector,
        at location: CGPoint,
        modifiers: NSEvent.ModifierFlags,
        in window: NSWindow
    ) throws -> NSEvent {
        guard let made = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: Int32(-delta.dy),
            wheel2: Int32(-delta.dx),
            wheel3: 0
        ) else {
            throw PutError("no event of the scroll")
        }
        made.location = CGPoint(x: location.x, y: (NSScreen.screens.first?.frame.height ?? 0) - location.y)
        made.flags = CGEventFlags(rawValue: UInt64(modifiers.rawValue))
        made.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: Int64(window.windowNumber))
        made.setIntegerValueField(
            .mouseEventWindowUnderMousePointerThatCanHandleThisEvent,
            value: Int64(window.windowNumber)
        )
        guard let event = NSEvent(cgEvent: made) else { throw PutError("no event of the scroll") }

        return event
    }
}
