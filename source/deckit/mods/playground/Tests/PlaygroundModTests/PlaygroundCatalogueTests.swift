//
//  PlaygroundCatalogueTests.swift
//  PlaygroundModTests
//
//  Created by JSilver on 12/18/26.
//

import Testing
import DeckitKit
@testable import PlaygroundMod

@Suite("Playground catalogue")
@MainActor
struct PlaygroundCatalogueTests {
    // MARK: - Public
    @Test("every part has its own id, a name, a line and a kit type")
    func partsAreWhole() {
        let parts = PlaygroundCatalogue.parts
        #expect(Set(parts.map(\.id)).count == parts.count)
        #expect(parts.allSatisfy { !$0.name.isEmpty && !$0.line.isEmpty && !$0.kitType.isEmpty })
    }

    @Test("every group holds a part")
    func groupsAreFilled() {
        let shelves = PlaygroundCatalogue.shelves(PlaygroundCatalogue.parts)
        #expect(shelves.map(\.group) == PlaygroundGroup.allCases)
    }

    @Test("the kit's parts are each in the catalogue by their type")
    func kitTypesAreShown() {
        let types = PlaygroundCatalogue.parts.map(\.kitType).joined(separator: " ")
        let kit = [
            "DeckitButton", "DeckitIconButton", "DeckitIcon", "DeckitAppIcon", "DeckitText", "DeckitSpinner",
            "DeckitNotice", "DeckitEmptyState", "DeckitTitleBar", "DeckitField", "DeckitInlineEdit", "MenuButton",
            "deckitMenu", "deckitContextMenu", "DeckitRow", "DeckitList", "DeckitListbox", "DeckitQuickPick",
            "DeckitModal", "DeckitToast", "press", "wheel", "dragArea", "dragSource", "dropTarget", "dropMark",
            "dragsWindow", "DeckitMotion", "TokenMotion", "TokenLook", "TokenColour", "TokenTypeStep", "DeckitToggle",
            "DeckitSelect", "PartChoice", "DeckitSegmented", "DeckitStepper", "DeckitKeyRecorder", "DeckitChip",
            "DeckitSection", "DeckitSelectableText", "DeckitContents", "ContentsSection", "filesDrop",
            "DeckitWebView", "DeckitSplitView", "DeckitTree", "DeckitCombobox", "DeckitFindBar", "deckitPopover",
            "DeckitColorPicker", "DeckitColorModal"
        ]
        #expect(kit.filter { !types.contains($0) } == [])
    }

    @Test("a blank search finds every part")
    func blankFindsAll() {
        #expect(PlaygroundCatalogue.search("  ") == PlaygroundCatalogue.parts)
    }

    @Test("a search finds by name, kit type and keyword, by any case")
    func searchFinds() {
        #expect(PlaygroundCatalogue.search("quick").map(\.id) == ["quick-pick"])
        #expect(PlaygroundCatalogue.search("DECKITSPINNER").map(\.id) == ["spinner"])
        #expect(PlaygroundCatalogue.search("rename").map(\.id) == ["inline-edit"])
    }

    @Test("every word of a search must be found")
    func searchNeedsEveryWord() {
        #expect(PlaygroundCatalogue.search("menu secondary").map(\.id) == ["context-menu"])
        #expect(PlaygroundCatalogue.search("menu nothing").isEmpty)
    }

    @Test("the shelves keep group order and drop the groups with nothing found")
    func shelvesFollowGroups() {
        let shelves = PlaygroundCatalogue.shelves(PlaygroundCatalogue.search("colour"))
        #expect(shelves.map(\.group) == [.tokens, .browser])
        #expect(shelves.first?.parts.map(\.id) == ["tone", "glass", "seat-colours"])
    }

    @Test("the board picks the first part, keeps the pick a search hides, and Return picks the first found")
    func boardPicks() {
        let board = PlaygroundBoard()
        #expect(board.part?.id == "button")
        board.query = "toast"
        #expect(board.part?.id == "button")
        board.pickFirst()
        #expect(board.part?.id == "toast")
        board.query = "nothing at all"
        board.pickFirst()
        #expect(board.part?.id == "toast")
        #expect(board.shelves.isEmpty)
    }
}
