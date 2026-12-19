//
//  Put.swift
//  DeckitWeb
//
//  Created by JSilver on 11/15/26.
//

import AppKit

// An event put into a page for a seat that is not the machine's hardware (WebPageView+Put), as UI Events names its
// parts: a button 0 (main), 1 (middle) or 2 (secondary), a key by its code.
public enum Put {
    case pointer(Pointer)
    case key(Key)
    case text(Text)
    // Plain text pasted from the seat's clipboard.
    case paste(String)

    // The pointer moved to, pressed, let go or scrolled at `point`, from the page's top left: `button` the one
    // pressed or let go, `buttons` those held once it is, the seat's own as the page was put them where none is given,
    // `count` the click count of a press, `delta` how far a scroll goes, down and to the right.
    public struct Pointer {
        enum Kind: String {
            case move
            case down
            case up
            case scroll
        }

        let kind: Kind
        public let point: CGPoint
        let button: Int
        let buttons: [Int]?
        let modifiers: NSEvent.ModifierFlags
        let count: Int
        let delta: CGVector

        // MARK: - Public
        // How far a scroll goes, down and to the right; nil for any other.
        public var scroll: CGVector? { kind == .scroll ? delta : nil }

        // The event of the machine's pointer this is at `location` in the window `number`: none for a scroll.
        public func event(at location: CGPoint, window number: Int) -> NSEvent? {
            let held = buttons ?? []
            let type: NSEvent.EventType? = switch (kind, button) {
            case (.down, 0): .leftMouseDown
            case (.down, 2): .rightMouseDown
            case (.down, _): .otherMouseDown
            case (.up, 0): .leftMouseUp
            case (.up, 2): .rightMouseUp
            case (.up, _): .otherMouseUp
            case (.move, _): held.contains(0) ? .leftMouseDragged : held.contains(2) ? .rightMouseDragged : .mouseMoved
            case (.scroll, _): nil
            }
            guard let type else { return nil }
            return NSEvent.mouseEvent(
                with: type,
                location: location,
                modifierFlags: modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: number,
                context: nil,
                eventNumber: 0,
                clickCount: max(count, kind == .move ? 0 : 1),
                pressure: kind == .down ? 1 : 0
            )
        }
    }

    // A key pressed or let go, typing `key`, with `modifiers` held.
    public struct Key {
        let isDown: Bool
        let code: KeyCode
        let key: String
        let modifiers: NSEvent.ModifierFlags
        let isRepeat: Bool

        // MARK: - Public
        // The event of the machine's keyboard this is in the window `number`: a change of the modifiers for a key that
        // is one.
        @MainActor public func event(window number: Int) -> NSEvent? {
            let modifier = Put.modifierKeys[code.name]
            let type: NSEvent.EventType = modifier != nil ? .flagsChanged : isDown ? .keyDown : .keyUp
            let characters = modifier != nil ? "" : WebPageView.characters[key] ?? key
            var flags = modifiers
            if let modifier { if isDown { flags.insert(modifier) } else { flags.remove(modifier) } }
            return NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: number,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: isRepeat,
                keyCode: code.value
            )
        }
    }

    // Text committed, the composition as it is now, and the composition committed as it is or given up.
    public enum Text {
        case insert(String)
        case compose(String)
        case commit
        case cancel
    }

    // MARK: - Property
    static let modifiers: [(name: String, flag: NSEvent.ModifierFlags)] = [
        ("alt", .option), ("control", .control), ("meta", .command), ("shift", .shift)
    ]
    // The modifier each key that is one holds.
    static let modifierKeys: [String: NSEvent.ModifierFlags] = [
        "AltLeft": .option, "AltRight": .option, "ControlLeft": .control, "ControlRight": .control,
        "MetaLeft": .command, "MetaRight": .command, "ShiftLeft": .shift, "ShiftRight": .shift,
        "CapsLock": .capsLock, "Fn": .function
    ]

    // MARK: - Public
    // The bit of a button in the buttons the system says are pressed.
    static func bit(of button: Int) -> Int {
        switch button {
        case 1: 4
        case 2: 2
        default: 1
        }
    }

    static func names(of flags: NSEvent.ModifierFlags) -> [Any?] {
        modifiers.filter { flags.contains($0.flag) }.map(\.name)
    }

    static func buttons(of pressed: Int) -> [Any?] {
        [0, 1, 2].filter { pressed & bit(of: $0) != 0 }
    }
}
