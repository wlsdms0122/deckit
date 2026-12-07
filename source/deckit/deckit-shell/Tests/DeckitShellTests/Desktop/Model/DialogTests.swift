//
//  DialogTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// The dialogs up and where each stands, from cli/test/desktop.js's dialogChecks: each `#expect` one of its checks on
// the same inputs, named as it, the steps run in its order on one set of dialogs.
@Suite("Dialog")
struct DialogTests {
    private typealias Up = Dialog<Int, Int>

    // MARK: - Test
    @Test("the dialogs up, where each stands, its parts, and what answers it")
    func dialogs() {
        // Given
        var dialogs = Dialogs<Int, Int>()
        let content = rect(0, 28, 400, 300)
        let ask = { (dialogs: inout Dialogs<Int, Int>, id: Int, kind: Up.Kind, at: Up.At?) in
            dialogs.ask(id, kind: kind, message: "Sure?", value: "", from: "A", at: at)
        }
        let asks = { (dialogs: Dialogs<Int, Int>, window: Int) in dialogs.inWindow(window).map(\.ask) }

        // When, then
        let whole = ask(&dialogs, 1, .confirm, Up.At(window: 7, content: content))
        // a window's content's dialog stands over the whole content, in the window's coordinates
        #expect(
            whole == Up(
                ask: 1,
                window: 7,
                rect: content,
                whole: true,
                kind: .confirm,
                message: "Sure?",
                value: "",
                from: "A"
            )
        )

        let laid = ask(&dialogs, 2, .alert, Up.At(window: 7, content: content, rect: rect(350, -10, 100, 60)))
        let regionAt = Up.At(window: 8, content: rect(20, 48, 200, 100), rect: rect(10, 10, 50, 40))
        let region = ask(&dialogs, 3, .confirm, regionAt)
        // a page laid in a part of a window has its dialog over its rect, cut to what shows it
        #expect(
            laid?.rect == rect(350, 28, 50, 50) && laid?.whole == false && region?.rect == rect(30, 58, 50, 40)
                && region?.whole == false
        )

        let nowhere = [
            ask(&dialogs, 4, .confirm, nil),
            ask(&dialogs, 5, .confirm, Up.At(window: 7, content: content, rect: rect(500, 0, 10, 10))),
            ask(&dialogs, 6, .confirm, Up.At(window: 7, content: content, rect: rect(0, 0, .nan, .nan))),
            ask(&dialogs, 7, .confirm, Up.At(window: 7, content: rect(0, 28, 0, 0))),
            ask(&dialogs, 1, .confirm, Up.At(window: 9, content: content))
        ]
        // a dialog stands nowhere for a page in no window, one shown outside what shows it, or one asked twice
        #expect(nowhere.allSatisfy { $0 == nil } && asks(dialogs, 7) == [1, 2] && asks(dialogs, 8) == [3])

        let moved = dialogs.move(2, Up.At(window: 8, content: content, rect: rect(0, 0, 40, 30)))
        let stays = dialogs.move(2, nil)
        let unknown = dialogs.move(9, Up.At(window: 7, content: content))
        // a dialog moves with its page, stays where it was while its page shows nowhere, and none moves that is not up
        #expect(
            moved?.rect == rect(0, 28, 40, 30) && moved?.window == 8 && moved?.kind == .alert && stays == moved
                && unknown == nil && asks(dialogs, 7) == [1] && asks(dialogs, 8) == [2, 3]
        )

        let withdrawn = [dialogs.withdraw(2), dialogs.withdraw(2)]
        // a dialog withdrawn is up no more, once
        #expect(withdrawn == [true, false] && dialogs.of(2) == nil && dialogs.of(3) == region)

        let promptAt = Up.At(window: 7, content: content)
        let prompt = dialogs.ask(8, kind: .prompt, message: "Sure?", value: "a", from: "A", at: promptAt)!
        let parts = prompt.parts
        let inside = { (rect: Rect, part: Rect) in
            rect.x >= part.x && rect.y >= part.y && rect.x + rect.width <= part.x + part.width
        }
        let middle = { (rect: Rect) in Point(x: rect.x + rect.width / 2, y: rect.y + rect.height / 2) }
        // a dialog's card stands at the top centre of its rect, holding who asks, the message, a prompt's field and
        // its buttons, Cancel then OK
        #expect(
            parts.card.x - content.x == content.x + content.width - parts.card.x - parts.card.width
                && parts.card.y > content.y
                && ([parts.from, parts.message, parts.field!] + parts.buttons.map(\.rect)).allSatisfy {
                    inside($0, parts.card)
                }
                && parts.buttons.map(\.label) == ["Cancel", "OK"]
                && prompt.partAt(middle(parts.buttons[1].rect)) == "dialog-ok"
                && prompt.partAt(middle(parts.field!)) == "dialog-field"
                && prompt.partAt(Point(x: content.x + 1, y: content.y + content.height - 1)) == "dialog"
        )

        let typed = dialogs.type(8, "abc")!
        let three = dialogs.of(3)!
        let answers = [
            Up.answerOf(typed.kind, value: typed.value, "dialog-ok"),
            Up.answerOf(typed.kind, value: typed.value, "dialog-cancel"),
            Up.answerOf(three.kind, value: three.value, "dialog-ok"),
            Up.answerOf(three.kind, value: three.value, "dialog-leave"),
            Up.answerOf(.leave, "dialog-stay"),
            Up.answerOf(.alert, "dialog-ok"),
            Up.answerOf(typed.kind, value: typed.value, "dialog")
        ]
        let keys = [Up.keyed(typed.kind, "Enter"), Up.keyed(typed.kind, "Escape"), Up.keyed(.leave, "Enter")]
        // a dialog's buttons and keys answer it: OK true or the prompt's text typed, Cancel false or null, Leave and
        // Stay
        #expect(
            answers == [.text("abc"), .null, .flag(true), nil, .flag(false), .flag(true), nil]
                && keys == ["dialog-ok", "dialog-cancel", "dialog-leave"]
                && Up.keyed(.alert, "Escape") == nil && dialogs.type(3, "x") == nil
        )

        // a content's dialog covers every page laid over it, a laid page's the page that asked it alone
        #expect(
            [
                Up.covers(whole: true, asked: false),
                Up.covers(whole: false, asked: true),
                Up.covers(whole: false, asked: false)
            ] == [true, true, false]
        )
    }
}

private func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
    Rect(x: x, y: y, width: width, height: height)
}
