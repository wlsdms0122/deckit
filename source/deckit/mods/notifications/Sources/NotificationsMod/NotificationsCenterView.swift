//
//  NotificationsCenterView.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The center under the item, a region read as "Notifications": the recent notifications as a listbox, newest first,
// each row pressed as it is let go, or a word that there are none. Command-Delete removes the active row.
struct NotificationsCenterView: View {
    // MARK: - Property
    @Bindable var board: NotificationsBoard

    var body: some View {
        VStack(alignment: .leading, spacing: NotificationsModel.gap) {
            HStack {
                Text("Notifications")
                    .font(.headline)
                    .read(role: "text", name: "Notifications")
                Spacer()
                if !board.records.isEmpty {
                    DeckitButton("Clear All", size: .small) { board.onClear() }
                }
            }
            .frame(height: NotificationsModel.head)
            if board.records.isEmpty {
                DeckitEmptyState(title: "No notifications") {
                    Image(systemName: "bell")
                        .font(.system(size: 44))
                } actions: {
                    EmptyView()
                }
            } else {
                ScrollView {
                    DeckitListbox(
                        board.records,
                        key: \.id,
                        active: $board.active,
                        label: NotificationsBoard.name,
                        choose: board.choose,
                        choosesOnPress: false,
                        spacing: NotificationsModel.gap
                    ) { record, _ in
                        NotificationCard(
                            record: record,
                            icon: board.icons[record.sender.id] ?? "",
                            isRow: true,
                            onPress: { board.onPress(record.id, $0) },
                            onRemove: { board.onRemove(record.id) }
                        )
                    }
                    .onKeyPress(.delete, phases: .down) { press in
                        guard press.modifiers.contains(.command), board.removeActive() else { return .ignored }
                        return .handled
                    }
                }
            }
        }
        .padding(NotificationsModel.room)
        .read(role: "region", name: "Notifications")
    }
}
