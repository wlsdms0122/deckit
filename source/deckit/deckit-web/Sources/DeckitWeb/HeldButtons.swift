//
//  HeldButtons.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import ObjectiveC

// The mouse's buttons held in the input made here, which WebKit reads with the system's buttons
// (`NSEvent.pressedMouseButtons`) as it makes a page's pointer events: the left one held as the machine's would be,
// beside the system's own, and those each seat holds, by its source, answered alone while an event of that seat is made
// into a page's.
enum HeldButtons {
    nonisolated(unsafe) private static var machine = 0
    nonisolated(unsafe) private static var seats: [String: Int] = [:]
    nonisolated(unsafe) private static var putting: Int?
    private static let answered: Void = {
        let selector = #selector(getter: NSEvent.pressedMouseButtons)
        guard let method = class_getClassMethod(NSEvent.self, selector) else { return }

        typealias Getter = @convention(c) (AnyClass, Selector) -> Int
        let system = unsafeBitCast(method_getImplementation(method), to: Getter.self)
        let pressed: @convention(block) (AnyClass) -> Int = { type in putting ?? (system(type, selector) | machine) }
        method_setImplementation(method, imp_implementationWithBlock(pressed))
    }()

    static func hold(_ on: Bool) {
        _ = answered
        machine = on ? 1 : 0
    }

    // The buttons `seat` holds once `change` is made to them.
    static func held(by seat: String, _ change: (inout Int) -> Void) -> Int {
        var held = seats[seat] ?? 0
        change(&held)
        seats[seat] = held == 0 ? nil : held

        return held
    }

    // `work` done while the system's buttons are answered as `buttons`.
    static func `while`(_ buttons: Int, _ work: () -> Void) {
        _ = answered
        putting = buttons
        defer { putting = nil }
        work()
    }
}
