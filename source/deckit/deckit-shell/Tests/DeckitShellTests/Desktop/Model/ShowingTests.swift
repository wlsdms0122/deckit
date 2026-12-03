//
//  ShowingTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The showing rule, from cli/test/desktop.js's showingChecks: each `#expect` one of its checks on the same inputs,
// named as it, the steps run in its order on one showing.
@Suite("Showing")
struct ShowingTests {
    // MARK: - Test
    @Test("on which seats' screens a view is after each thing that shows it and each that puts it away")
    func showing() {
        // Given
        var showing = Showing<String, Int>()
        let holds = { (showing: Showing<String, Int>, view: Int) in showing.seatsOf(view).joined(separator: ",") }
        let on = { (showing: Showing<String, Int>, view: Int) in
            ["me", "you", "late"].filter { showing.isOn($0, view) }.joined(separator: ",")
        }
        for seat in ["me", "you"] { showing.addSeat(seat) }

        // When, then
        showing.open(1, seat: "you")
        // a view opened is shown for the seat its mod acts for and no other, whose keyboard it holds
        #expect(
            on(showing, 1) == "you" && showing.of("you") == 1 && showing.of("me") == nil && holds(showing, 1) == "you"
        )

        showing.open(2, activates: false, seat: "me")
        showing.addSeat("late")
        // a view opened with activates false is shown for every seat, one that sits later too, and takes no keyboard
        #expect(
            on(showing, 2) == "me,you,late" && showing.of("me") == nil && holds(showing, 2) == ""
                && showing.isShown(2)
        )

        showing.removeSeat("late")
        for seat in ["me", "nobody", nil] { showing.show(1, seat) }
        // a view shown again is shown for a second seat too and for no seat where its mod acts for none, and holds
        // the keyboard of both, in the order they sat
        #expect(
            on(showing, 1) == "me,you" && holds(showing, 1) == "me,you" && showing.of("me") == 1
                && showing.of("you") == 1
        )

        showing.toggle(1, "me")
        let off = on(showing, 1)
        showing.toggle(1, "me")
        let both = on(showing, 1)
        showing.toggle(1, "you")
        // a toggle puts a view away for one seat and shows it for that seat again, the other seat's screen left as it
        // is, so two seats each keep it by their own toggles, and it holds the keyboard of the seat it is still shown
        // for
        #expect(off == "you" && both == "me,you" && on(showing, 1) == "me" && holds(showing, 1) == "me")

        showing.toggle(1, "me")
        showing.toggle(1, "you")
        let apart = on(showing, 1)
        for seat in [nil, "nobody"] { showing.toggle(1, seat) }
        let still = on(showing, 1)
        showing.toggle(1, "you")
        showing.toggle(1, "me")
        // a seat that put a view away does not get it by another seat's toggle, and a toggle for no seat does nothing
        #expect(apart == "you" && still == "you" && on(showing, 1) == "me" && holds(showing, 1) == "me")

        showing.open(3)
        let unseen = showing.isShown(3)
        showing.show(3, "me")
        // another view shown for a seat puts away the one it had, one a seat, and a view is shown from its first seat
        #expect(
            !unseen && showing.isShown(3) && on(showing, 3) == "me" && on(showing, 1) == "" && holds(showing, 1) == ""
        )

        let spared = showing.pressed("me", spared: [3])
        let stays = on(showing, 3)
        let outside = showing.pressed("me", spared: [1, 2])
        // a press down a view is spared by leaves it, one outside puts it away for that seat, and it is shown to its
        // last seat
        #expect(!spared && stays == "me" && outside && on(showing, 3) == "" && !showing.isShown(3))

        showing.show(3, "me")
        let first = showing.putAway("me")
        let second = showing.putAway("me")
        // a seat's view is put away as a window becomes its key window, at Escape, at Close Window and as it begins to
        // follow: once, its keyboard the view's no more
        #expect(first && !second && showing.of("me") == nil && holds(showing, 3) == "")

        for seat in ["me", "you"] { showing.show(3, seat) }
        let gone = showing.unanchored(3)
        let goneOn = on(showing, 3)
        let goneHolds = holds(showing, 3)
        let again = showing.unanchored(3)
        let everyone = showing.unanchored(2)
        // a view whose anchor goes is put away for every seat it was shown for by activation, and one shown for every
        // seat is left
        #expect(gone && goneOn == "" && goneHolds == "" && !again && !everyone && on(showing, 2) == "me,you")

        for seat in ["me", "you"] { showing.show(1, seat) }
        showing.removeSeat("you")
        let left = [holds(showing, 1), on(showing, 1), showing.of("you").map(String.init) ?? "null"]
        showing.close(1)
        showing.close(2)
        // a view holds the keyboard of a seat that leaves no more, the other seat's still, and a view that closes is
        // on no screen
        #expect(
            left == ["me", "me", "null"] && showing.of("me") == nil && on(showing, 1) == "" && on(showing, 2) == ""
                && holds(showing, 1) == ""
        )
    }

    // on a seat's screen the view shown for it by activation lies over those shown for every seat, which lie in the
    // order they opened
    @Test("on a seat's screen the view shown for it by activation lies over those shown for every seat")
    func stacked() {
        // Given
        var stack = Showing<String, Int>()
        for seat in ["me", "you"] { stack.addSeat(seat) }

        // When
        stack.open(1, seat: "me")
        stack.open(2, activates: false)
        stack.open(3, activates: false)
        stack.show(3, "you")

        // Then
        #expect(
            [stack.stackedOn("me", [1, 2, 3]), stack.stackedOn("you", [2, 3]), stack.stackedOn(nil, [1, 2])]
                == [[2, 3, 1], [2, 3], [1, 2]]
        )
    }
}
