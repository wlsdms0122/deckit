//
//  SwitcherView.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The main window: a card of the quick pick of apps and actions.
struct SwitcherView: View {
    // MARK: - Property
    @ObservedObject var board: SwitcherBoard

    // MARK: - Public
    var body: some View {
        let numbered = board.isNumbered ? SwitcherList.numbered(board.items) : []
        DeckitModal(name: "Switcher") {
            DeckitQuickPick(
                board.items,
                key: \.id,
                text: $board.text,
                active: $board.active,
                placeholder: board.placeholder,
                message: board.marks.message(under: board.items),
                isAlert: board.marks.said?.isAlert == true,
                kind: { $0.kind == .heading || $0.kind == .apps ? .heading : .option },
                label: \.label,
                pick: { board.onPick($0) },
                commandKey: { board.isNumbered = $0 },
                height: { board.onHeight($0) },
                tallest: SwitcherScreen.tallest,
                scope: board.scope,
                drags: true,
                onKey: { take($0) },
                onEnter: { item, _ in board.enter(item) },
                onClose: { board.onClose() }
            ) { item, _ in
                if item.kind == .apps {
                    SwitcherCellsView(board: board)
                } else {
                    row(item, numbered: numbered)
                }
            }
        }
    }

    // MARK: - Private
    private func row(_ item: SwitcherItem, numbered: [String]) -> some View {
        SwitcherRow(
            item: item,
            modIcon: board.icons[item.action?.mod ?? ""] ?? "",
            status: board.marks.status(of: item.action),
            number: numbered.firstIndex(of: item.id).map { $0 + 1 },
            onQuit: { board.onQuit(item) }
        )
    }

    // The keys the board takes before the list: ⌘ with a number, the arrows through the row of apps, Escape and
    // Backspace in an empty field turning its grid back, and Shift-F10 opening the Quit menu of an open app's cell.
    private func take(_ press: KeyPress) -> Bool {
        if press.modifiers == .shift, press.key == Self.functionTen { return board.quitMenu() }
        guard press.modifiers.isEmpty else { return board.takeNumber(Self.number(press)) }
        switch press.key {
        case .leftArrow, .rightArrow:
            return board.across(press.key == .rightArrow ? 1 : -1)

        case .upArrow, .downArrow:
            return board.move(press.key == .downArrow ? 1 : -1)

        case .escape:
            return board.back()

        case .delete:
            return board.erase()

        default:
            return false
        }
    }

    // F10, as the keyboard tells a function key.
    private static var functionTen: KeyEquivalent {
        KeyEquivalent("\u{F70D}")
    }

    // The number ⌘ with a digit from 1 to 9 names, none for any other key.
    private static func number(_ press: KeyPress) -> Int? {
        guard press.modifiers == .command, let digit = Int(press.characters), (1...9).contains(digit) else {
            return nil
        }
        return digit
    }
}
