//
//  WebPage+Input.swift
//  DeckitWeb
//
//  Created by JSilver on 11/1/26.
//

import AppKit

// Input made for the page as a person's would come: each event is handed to `input` as the app hands it one, and goes
// on to the page unless a page took it there. It reaches the page whether or not the app is the active one. And input
// put into the page for a seat that is not the machine's (`put`), as its view puts it.
extension WebPage {
    // MARK: - Public
    // The key at `code` pressed and let go, or with `isDown` only pressed or only let go, typing `key`, as the web
    // names both, with `modifiers` held, the page given the keyboard first. A modifier's own key pressed or let go
    // apart is a change of the modifiers, as the keyboard sends it.
    func sendKey(
        _ code: KeyCode,
        key: String,
        modifiers: NSEvent.ModifierFlags,
        isDown: Bool?,
        through input: InputMonitor
    ) throws {
        let window = try view.shownWindow()
        view.take()
        let characters = WebPageView.characters[key] ?? key
        let apart = isDown == nil ? nil : Put.modifierKeys[code.name]
        for down in isDown.map { [$0] } ?? [true, false] {
            let type: NSEvent.EventType = apart != nil ? .flagsChanged : down ? .keyDown : .keyUp
            var flags = modifiers
            if let apart { if down { flags.insert(apart) } else { flags.remove(apart) } }
            guard let event = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: apart != nil ? "" : characters,
                charactersIgnoringModifiers: apart != nil ? "" : characters,
                isARepeat: false,
                keyCode: code.value
            ), !input.took(event) else {
                continue
            }
            switch type {
            case .keyDown: view.keyDown(with: event)
            case .keyUp: view.keyUp(with: event)
            default: view.flagsChanged(with: event)
            }
        }
    }

    // The mouse's button pressed (`leftMouseDown`), the page given the keyboard first as its window gives a press,
    // moved held (`leftMouseDragged`) or let go (`leftMouseUp`) at `point`, from the page's top left, or the mouse
    // moved there (`mouseMoved`), which its window hands on.
    func sendMouse(_ type: NSEvent.EventType, at point: CGPoint, through input: InputMonitor) throws {
        let window = try view.shownWindow()
        guard let event = NSEvent.mouseEvent(
            with: type,
            location: view.convert(point, to: nil),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: type == .leftMouseDown || type == .leftMouseDragged ? 1 : 0
        ), !input.took(event) else {
            return
        }
        switch type {
        case .leftMouseDown:
            HeldButtons.hold(true)
            view.take()
            view.mouseDown(with: event)

        case .leftMouseDragged:
            view.mouseDragged(with: event)

        case .mouseMoved:
            window.sendEvent(event)

        default:
            HeldButtons.hold(false)
            view.mouseUp(with: event)
        }
    }

    // `event` put into the page for what `source` names (WebPageView.put): what the page tells of it carries `source`,
    // and a key the document does not handle is handed back to this page alone (InputMonitor).
    func put(_ event: Put, source: String, through input: InputMonitor) throws {
        try view.put(event, source: source) { made in
            switch made.type {
            case .keyDown:
                guard !pressed(made, source: source) else { return true }
                input.putting(made, into: self, source: source)
                return false

            case .keyUp:
                return pressed(made, source: source)

            default:
                pointed(made, source: source)
                return false
            }
        }
    }

    // What a key that types `characters` is named, as the web names it.
    static func key(typing characters: String) -> String {
        WebPageView.characters.first { $0.value == characters }?.key ?? characters
    }

    // `files` dropped at `point`, from the page's top left, as its view drops them (WebPageView.sendDrop).
    func sendDrop(_ files: [URL], at point: CGPoint, settle: Duration = .milliseconds(300)) async throws {
        _ = try view.shownWindow()
        try await view.sendDrop(files, at: point, settle: settle)
    }
}
