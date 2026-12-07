//
//  WindowManagerTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The window manager, from cli/test/desktop.js: each test plays one of its scenarios, each `#expect` one of its checks
// on the same inputs, named as it.
@Suite("WindowManager")
struct WindowManagerTests {
    private typealias Manager = WindowManager<String, Int, String>

    // MARK: - Property
    private let minimum = Size(width: 100, height: 50)

    // MARK: - Test
    @Test("two seats at one desktop, me and you")
    func seats() {
        // Given
        var manager = Manager()
        manager.addSeat("me", space: "a")
        manager.addSeat("you", space: "a")
        let at = { (x: Double) in Rect(x: x, y: 0, width: 300, height: 200) }
        let order = { (manager: Manager, seat: String) in
            manager.viewOf(seat).map { "\($0.id)" }.joined(separator: ",")
        }

        // When, then
        manager.open(by: "me", 1, frame: at(0), minimum: minimum, space: "a")
        let opened = manager.orderFront(by: "me", 1)
        manager.open(by: "me", 2, frame: at(10), minimum: minimum, space: "a")
        #expect(
            order(manager, "me") == "2,1" && order(manager, "you") == "1,2" && manager.keyOf("me") == 1
                && manager.keyOf("you") == nil,
            "a window opens right behind each seat's key window, or in front for a seat with none, and is no key window"
        )
        manager.orderFront(by: "me", 2)
        #expect(
            opened && order(manager, "me") == "1,2" && manager.keyOf("me") == 2,
            "a window a seat orders front is in front, its key window"
        )
        #expect(
            manager.seatsOf(2) == ["me"] && manager.seatsOf(1).isEmpty && manager.keyOf("you") == nil,
            "a key window is the key window of the seat that made it key, and of no seat that did not"
        )
        let both = manager.orderFront(by: "you", 2)
        #expect(
            both && order(manager, "you") == "1,2" && manager.keyOf("you") == 2 && manager.seatsOf(2) == ["me", "you"],
            "a window is the key window of two seats at once, named in the order they sat"
        )
        let yours = manager.orderFront(by: "you", 1)
        #expect(
            yours && order(manager, "you") == "2,1" && order(manager, "me") == "1,2" && manager.keyOf("you") == 1,
            "each seat has its own order and key window: one's front may be behind for another"
        )
        #expect(
            manager.keyOf("me") == 2 && manager.seatsOf(2) == ["me"],
            "a seat that makes another window key leaves a window the other seat's key window"
        )
        manager.open(by: "me", 3, frame: at(20), minimum: minimum, space: "a")
        #expect(
            manager.keyOf("me") == 2 && order(manager, "me") == "1,3,2" && order(manager, "you") == "2,3,1",
            "a window opened leaves each seat's key window where it is, in front of it"
        )
        manager.orderFront(by: "me", 3)
        #expect(
            manager.seatsOf(2).isEmpty && manager.keyOf("me") == 3,
            "making another window key lets go of the one before"
        )

        manager.minimize(by: "me", 3)
        #expect(
            order(manager, "me") == "1,2" && order(manager, "you") == "2,3,1" && manager.isMinimized("me", 3)
                && manager.isShown(3) && manager.keyOf("me") == 2,
            "a seat's minimized window leaves its view alone, and its key window is the next it does not minimize"
        )
        manager.minimize(by: "you", 3)
        #expect(!manager.isShown(3), "a window every seat minimized is on no screen")
        manager.orderFront(by: "me", 3)
        #expect(
            order(manager, "me") == "1,2,3" && manager.keyOf("me") == 3 && !manager.isMinimized("me", 3)
                && manager.isShown(3),
            "brought to front, a minimized window is back in front, the key window"
        )
        manager.minimize(by: "me", 3)
        manager.minimize(by: "me", 2)
        #expect(
            manager.keyOf("me") == 1 && manager.seatsOf(1) == ["me", "you"] && !manager.makeKey(by: "me", 2),
            "the next key window is the front-most the seat has not minimized, another seat's key window or not"
        )
        manager.orderFront(by: "me", 2)
        manager.close(by: "you", 1)
        #expect(
            order(manager, "me") == "2" && order(manager, "you") == "2" && manager.keyOf("you") == 2
                && manager.keyOf("me") == 2,
            "a window closed closes for every seat, and a seat whose key window it was takes the next in its order"
        )
        manager.removeSeat("you")
        manager.addSeat("you", space: "a")
        #expect(
            manager.seatsOf(2) == ["me"] && manager.keyOf("you") == nil,
            "a seat that leaves is no more among the seats whose key window a window is"
        )

        manager.setFrame(by: "you", 2, Rect(x: 5, y: 6, width: 20, height: 400))
        #expect(
            manager.frameOf(2) == Rect(x: 5, y: 6, width: 100, height: 400)
                && manager.viewOf("me").first?.frame == manager.frameOf(2),
            "a frame one seat sets every seat sees, no smaller than the window's minimum"
        )
        let area = Rect(x: 6, y: 40, width: 994, height: 660)
        manager.zoom(by: "me", 2, area: area)
        let zoomed = manager.frameOf(2)
        manager.zoom(by: "me", 2, area: area)
        #expect(
            zoomed == area && manager.frameOf(2) == Rect(x: 5, y: 6, width: 100, height: 400),
            "zoom fills the area it is given, and zoomed again goes back to the frame it had"
        )
        manager.zoom(by: "me", 2, area: area)
        manager.setFrame(by: "me", 2, Rect(x: 1, y: 2, width: 300, height: 300))
        #expect(
            !manager.isZoomed(2) && manager.standardFrameOf(2) == manager.frameOf(2),
            "a frame set ends the zoom"
        )
        let taken = manager.orderFront(by: "you", 3)
        manager.removeSeat("you")
        #expect(
            taken && manager.orderFront(by: "me", 3) && manager.seatsOf(3) == ["me"],
            "a seat that leaves changes nothing of another's: the window that was its key window is made key as before"
        )
        manager.addSeat("late", space: "a")
        #expect(order(manager, "late") == "2,3", "a seat that sits down sees every window open")
    }

    @Test("a window ordered behind the key window, as a mod that may not activate brings one forward")
    func behind() {
        // Given
        var manager = Manager()
        manager.addSeat("me", space: "a")
        for id in [1, 2, 3] {
            manager.open(by: "me", id, frame: Rect(x: 0, y: 0, width: 300, height: 200), minimum: minimum, space: "a")
        }

        // When, then
        manager.orderFront(by: "me", 2)
        manager.minimize(by: "me", 1)
        manager.orderBehindKey(by: "me", 1)
        #expect(
            manager.orderOf("me") == [3, 1, 2] && manager.keyOf("me") == 2 && !manager.isMinimized("me", 1),
            "a window ordered behind the key window is right behind it, out of what the seat minimized, not key"
        )
        manager.orderFront(by: "me", 3, activates: false)
        manager.orderBehindKey(by: "me", 3)
        #expect(
            manager.orderOf("me") == [1, 2, 3] && manager.keyOf("me") == 2,
            "a window in front of the key window already stays there"
        )
    }

    @Test("two seats and three windows in the spaces a and b")
    func spaces() {
        // Given
        var manager = Manager()
        manager.addSeat("me", space: "a")
        manager.addSeat("you", space: "a")
        let frame = Rect(x: 0, y: 0, width: 300, height: 200)
        for (id, space) in [(1, "a"), (2, "a"), (3, "b")] {
            manager.open(by: "me", id, frame: frame, minimum: minimum, space: space)
        }
        let view = { (manager: Manager, seat: String) in manager.viewOf(seat).map(\.id) }

        // When, then
        manager.orderFront(by: "me", 2)
        manager.orderFront(by: "you", 1)
        #expect(
            manager.orderOf("me", every: true).count == 3 && view(manager, "me") == [1, 2] && !manager.isShown(3),
            "a seat's order holds every window, and it sees those of its space alone"
        )
        manager.orderFront(by: "me", 3)
        #expect(
            manager.spaceOfSeat("me") == "b" && view(manager, "me") == [3] && manager.keyOf("me") == 3
                && manager.spaceOfSeat("you") == "a" && manager.isShown(3),
            "a window made key in another space takes the seat there, and no other seat"
        )
        manager.go(by: "me", to: "a")
        #expect(
            manager.keyOf("me") == 2 && view(manager, "me") == [1, 2],
            "a seat that goes to another space has the front window there it did not minimize key"
        )
        manager.moveWindow(1, to: "b")
        #expect(
            manager.keyOf("you") == 2 && manager.keyOf("me") == 2 && view(manager, "you") == [2]
                && manager.frameOf(1) == frame,
            "a window that leaves a seat's space gives its key to the front window there, its frame kept"
        )
        manager.go(by: "you", to: "c")
        #expect(manager.keyOf("you") == nil, "a seat in a space with no window has no key window")
        manager.moveSpace(from: "b", to: "a")
        #expect(
            manager.windowsIn("a") == [1, 2, 3] && manager.seatsIn("a") == ["me"] && manager.spaceOf(3) == "a",
            "the windows and seats of a space removed go to another"
        )
    }

    @Test("a window tiled in the tile area, zoomed and retaken as the desktop changes size")
    func tiling() {
        // Given
        let area = Rect(x: 6, y: 28, width: 1195, height: 773)
        let tile = { (tile: Layout.Tile, area: Rect) in Layout.tileOf(tile, area: area) }
        var manager = Manager()
        manager.addSeat("me", space: "a")
        let own = Rect(x: 100, y: 100, width: 500, height: 400)
        manager.open(by: "me", 1, frame: own, minimum: minimum, space: "a")

        // When, then
        manager.tile(by: "me", 1, .left, frame: tile(.left, area))
        manager.tile(by: "me", 1, .topRight, frame: tile(.topRight, area))
        let tiled = manager.frameOf(1)
        manager.zoom(by: "me", 1, area: area)
        let filled = manager.frameOf(1)
        manager.zoom(by: "me", 1, area: area)
        #expect(
            tiled == tile(.topRight, area) && filled == area && manager.frameOf(1) == tile(.topRight, area)
                && manager.tileNameOf(1) == .topRight && manager.standardFrameOf(1) == own,
            Comment(
                rawValue: "a tiled window is not zoomed, keeps the frame it had before its first tile, fills the tile "
                    + "area as it zooms and goes back to its tile zoomed again"
            )
        )
        var wider = area
        wider.width = 1395
        manager.open(by: "me", 2, frame: own, minimum: minimum, space: "a")
        manager.retake(area: wider) { _, frame in
            Rect(x: frame.x + 1, y: frame.y, width: frame.width, height: frame.height)
        }
        let retaken = manager.frameOf(1)
        let reached = manager.frameOf(2)
        manager.zoom(by: "me", 1, area: area)
        manager.retake(area: area) { _, frame in frame }
        let zoomedBack = manager.frameOf(1)
        manager.zoom(by: "me", 1, area: area)
        manager.close(by: "me", 2)
        #expect(
            reached == Rect(x: 101, y: 100, width: 500, height: 400) && retaken == tile(.topRight, wider)
                && zoomedBack == area && manager.frameOf(1) == tile(.topRight, area)
                && manager.standardFrameOf(1) == own,
            Comment(
                rawValue: "a tiled window takes its tile again as the desktop changes size, any other brought into "
                    + "reach, and zoomed takes the area again and its tile there, and keeps its frame before"
            )
        )
        manager.untile(by: "me", 1)
        #expect(
            manager.frameOf(1) == own && manager.tileNameOf(1) == nil,
            "a tiled window leaves its tile for the frame it had"
        )
    }
}
