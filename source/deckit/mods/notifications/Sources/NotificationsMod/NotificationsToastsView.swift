//
//  NotificationsToastsView.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The toasts at the top right, newest at the top: each slides in and out, and those staying glide over its place.
struct NotificationsToastsView: View {
    // MARK: - Property
    let board: NotificationsBoard
    @Environment(\.accessibilityReduceMotion) private var isReduced

    var body: some View {
        VStack(spacing: NotificationsModel.gap) {
            ForEach(board.toasts) { record in
                NotificationCard(
                    record: record,
                    icon: board.icons[record.sender.id] ?? "",
                    isRow: false,
                    onPress: { board.onPress(record.id, $0) },
                    onRemove: { board.onRemove(record.id) }
                )
                .contentShape(Rectangle())
                .onTapGesture { board.onPress(record.id, nil) }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(NotificationsBoard.name(record))
                .transition(DeckitMotion.way(x: NotificationsModel.slide, reduced: isReduced))
            }
        }
        .animation(DeckitToken.move.animation, value: board.toasts.map(\.id))
        .padding(NotificationsModel.room)
    }
}
