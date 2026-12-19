//
//  SwitcherMarks.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// What the runs of the actions picked while the list is open show, as the web's list does: each row's status, and what
// the last one said under the list. Both last until something is typed, a run under way past that.
struct SwitcherMarks: Equatable {
    // MARK: - Property
    static let noMatch = "No match"

    private(set) var marks: [SwitcherMark] = []
    private(set) var said: SwitcherSaid?

    // The actions whose run is under way.
    var running: [SwitcherAction] {
        marks.filter { $0.status == .running }.map(\.action)
    }

    // MARK: - Public
    func status(of action: SwitcherAction?) -> SwitcherStatus? {
        marks.first { $0.action == action }?.status
    }

    // What is said under a list of `items`: what a run said, or that nothing matches where it holds no row.
    func message(under items: [SwitcherItem]) -> String {
        said?.text ?? (items.contains { $0.kind != .heading } ? "" : Self.noMatch)
    }

    mutating func mark(_ action: SwitcherAction, _ status: SwitcherStatus) {
        marks.removeAll { $0.action == action }
        marks.append(SwitcherMark(action: action, status: status))
    }

    // The run of `action` ended: failed where what it said is an alert, done otherwise, and that said under the list.
    mutating func end(_ action: SwitcherAction, saying said: SwitcherSaid?) {
        mark(action, said?.isAlert == true ? .failed : .done)
        if let said {
            self.said = said
        }
    }

    // Forgets what was said and each run that ended, as typing does.
    mutating func forgetSettled() {
        said = nil
        marks.removeAll { $0.status != .running }
    }
}
