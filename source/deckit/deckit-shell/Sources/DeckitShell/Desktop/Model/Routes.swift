//
//  Routes.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// Where what a seat's devices did goes: the route of each kind of event, how a pointer event names its place, and what
// waits for what.
public enum Routes {
    // Where an event goes: `place`, where the seat's pointer is, or `keyboard`, what holds the seat's keyboard.
    public enum Route: String, Sendable {
        case place
        case keyboard
    }

    // How a pointer event names its place: a desktop point, or a ref a reading named.
    public enum Place: String, Sendable {
        case point
        case ref
    }

    // MARK: - Property
    // The route of each kind of event.
    public static let routes: [String: Route] = [
        "pointer": .place,
        "key": .keyboard,
        "text": .keyboard,
        "clipboard": .keyboard
    ]

    // MARK: - Public
    // The route of `event`, or nil for one of no kind.
    public static func routeOf(_ event: JSONValue) -> Route? {
        event["event"]?.string.flatMap { routes[$0] }
    }

    // How a pointer event names its place by its `x`, `y` and `ref`: nil for one that names none or both.
    public static func placeOf(_ event: JSONValue) -> Place? {
        let point = event["x"] != nil || event["y"] != nil
        let ref = event["ref"]
        if point == (ref != nil) { return nil }
        if point { return event["x"]?.finite != nil && event["y"]?.finite != nil ? .point : nil }
        return ref?.string?.isEmpty == false ? .ref : nil
    }

    // The first of `names` whose value in `given` is written and is no count, an integer of 0 or more, or nil.
    public static func noCount(_ given: JSONValue, _ names: [String]) -> String? {
        names.first { name in
            guard let value = given[name], value != .null else { return false }
            guard let number = value.finite else { return true }
            return !(number >= 0 && number == number.rounded())
        }
    }

    // Whether an event waits its turn behind the seat's last: a ref is made a point over time, so one placed by a ref
    // waits, and so does every event that enters while one of the seat's still waits (`waiting`). One the environment
    // carried is in its page already and waits for nothing.
    public static func waits(ref: String?, carried: Bool, waiting: Bool) -> Bool {
        if carried { return false }
        return waiting || ref != nil
    }

    // Whether a pointer event of `type` only moves: a move with no button of the seat's held, `buttons`. It reaches
    // what lies at its place as a press would, and presses nothing.
    public static func hovers(type: String, buttons: [Int]) -> Bool {
        type == "move" && buttons.isEmpty
    }

    // Where the one pointer of each page stands once `seat` moved with no button held into `page`, or into no page
    // where it is nil. `placed` is each page whose pointer a seat's move placed last: a page has one pointer whoever
    // moves it. Answers `left` too, the pages whose pointer that seat placed and that move left.
    public static func hovered<Page: Equatable, Seat: Equatable>(
        _ placed: [(page: Page, seat: Seat)],
        seat: Seat,
        page: Page?
    ) -> (placed: [(page: Page, seat: Seat)], left: [Page]) {
        let left = placed.filter { $0.seat == seat && $0.page != page }.map(\.page)
        let kept = placed.filter { $0.seat != seat && $0.page != page }
        guard let page else { return (kept, left) }
        return (kept + [(page, seat)], left)
    }

    // Whether the window a ref is of comes to the front of the seat's order before the pointer goes to it: `window` is
    // that window, or nil for a ref of no window, and `reached` the window a press at the ref's place reaches in that
    // order now, or nil where it reaches none.
    public static func raises<Window: Equatable>(_ window: Window?, reached: Window?) -> Bool {
        window != nil && reached != nil && reached != window
    }
}
