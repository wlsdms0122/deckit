//
//  SwitcherApps.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

// The apps gone through on the commands to the next app and the one before: the first press begins at the app after
// the one in front, each later one moves the pick, and the chord let go ends it on the pick.
final class SwitcherApps {
    // MARK: - Property
    // How long the chord is held before the row shows.
    static let hold: Duration = .milliseconds(150)

    private(set) var state: SwitcherSwitch?

    // MARK: - Public
    func begin(_ ids: [String], back: Bool) -> Bool {
        guard state == nil, !ids.isEmpty else { return false }
        state = SwitcherSwitch(ids: ids, at: 0, isShown: false)
        step(back: back)
        return true
    }

    func step(back: Bool) {
        guard var now = state else { return }
        let count = now.ids.count
        now.at = (now.at + (back ? count - 1 : 1)) % count
        state = now
    }

    // The row is due: true the first time only.
    func held() -> Bool {
        guard var now = state, !now.isShown else { return false }
        now.isShown = true
        state = now
        return true
    }

    func point(_ index: Int) {
        guard let now = state, now.ids.indices.contains(index) else { return }
        state?.at = index
    }

    func release() -> SwitcherSwitchEnd? {
        guard let now = state else { return nil }
        return end(now.ids[now.at])
    }

    func choose(_ index: Int) -> SwitcherSwitchEnd? {
        guard let now = state, now.ids.indices.contains(index) else { return nil }
        return end(now.ids[index])
    }

    func cancel() -> SwitcherSwitchEnd? {
        guard state != nil else { return nil }
        return end(nil)
    }

    // MARK: - Private
    private func end(_ open: String?) -> SwitcherSwitchEnd {
        let ended = SwitcherSwitchEnd(open: open, wasShown: state?.isShown ?? false)
        state = nil
        return ended
    }
}
