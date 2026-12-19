//
//  SpacesView.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI
import Deck
import DeckitKit

// The map: a listbox of the spaces' miniatures in a grid of `SpacesModel.columns`, each with its windows' icons and
// its seats, then the cell that adds.
struct SpacesView: View {
    // MARK: - Property
    private static let kind = "spaces-window"

    @Environment(\.shellLook) private var look
    @Bindable var board: SpacesBoard

    var body: some View {
        DeckitListbox(
            board.cells,
            key: \.id,
            active: $board.active,
            name: SpacesModel.name,
            label: \.name,
            choose: board.choose,
            columns: SpacesModel.columns,
            spacing: SpacesModel.gap
        ) { cell, _ in
            VStack(spacing: 0) {
                miniature(cell)
                name(cell)
                    .frame(height: SpacesModel.nameHeight)
            }
            .deckitContextMenu { board.onMenu(cell) }
        }
        .padding(SpacesModel.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .dragArea()
    }

    // MARK: - Private
    @ViewBuilder
    private func miniature(_ cell: SpacesCell) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        ZStack(alignment: .topLeading) {
            shape.fill(fill(cell))
            if cell.space == nil {
                Image(systemName: "plus")
                    .frame(width: SpacesModel.miniature.width, height: SpacesModel.miniature.height)
            }
            ForEach(cell.outlines) { outline in
                window(outline, in: cell)
            }
            HStack(spacing: 2) {
                ForEach(Array(cell.seats.enumerated()), id: \.offset) { _, colour in
                    Circle()
                        .fill(look.token.seats[colour]?.color ?? look.token.muted.color)
                        .frame(width: 6, height: 6)
                }
            }
            .padding(4)
        }
        .frame(width: SpacesModel.miniature.width, height: SpacesModel.miniature.height)
        .overlay(shape.strokeBorder(cell.isHere ? look.token.text.color : Color.clear, lineWidth: 1.5))
        .dropTarget(kind: Self.kind) { _, payload in
            guard let space = cell.space else { return nil }
            return DropPlace(mark: cell.id, stays: SpacesCarried(payload)?.space == space)
        } onDrop: { payload, _ in
            guard let space = cell.space, let window = SpacesCarried(payload)?.window else { return }
            board.onMove(window, space)
        }
        .dropMark(cell.id)
    }

    private func window(_ outline: SpacesOutline, in cell: SpacesCell) -> some View {
        let frame = outline.frame
        let side = min(frame.width, frame.height, 24)
        return RoundedRectangle(cornerRadius: 3)
            .strokeBorder(look.token.muted.color, lineWidth: 1)
            .overlay(DeckitAppIcon(board.icons[outline.mod] ?? "", size: .small).frame(width: side, height: side))
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
            .dragSource(
                cell.space.map { space in
                    DragCarried(
                        kind: Self.kind,
                        payload: .array([.number(Double(outline.id)), .string(space)]),
                        text: outline.mod
                    )
                }
            )
    }

    @ViewBuilder
    private func name(_ cell: SpacesCell) -> some View {
        if let space = cell.space {
            DeckitInlineEdit(cell.name, isEditing: editing(cell), name: "Name", selectStem: false) { name in
                board.onRename(space, name)
                return nil
            }
        } else {
            DeckitText(cell.name)
                .foregroundStyle(look.token.muted.color)
        }
    }

    private func editing(_ cell: SpacesCell) -> Binding<Bool> {
        Binding(
            get: { board.editing == cell.id },
            set: { board.editing = $0 ? cell.id : nil }
        )
    }

    // The background's seat colour at a third, or the plain one.
    private func fill(_ cell: SpacesCell) -> Color {
        let colour = SpacesModel.colours.first { cell.background == SpacesModel.background($0) }
        guard let colour, let token = look.token.seats[colour] else { return look.token.muted.color.opacity(0.16) }
        return token.color.opacity(0.32)
    }

}
