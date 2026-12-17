//
//  NotificationsCenterView.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The center under the item: the recent notifications as a listbox, newest first, or a word that there are none.
struct NotificationsCenterView: View {
    // MARK: - Property
    @Bindable var board: NotificationsBoard

    var body: some View {
        VStack(alignment: .leading, spacing: NotificationsModel.gap) {
            HStack {
                Text("Notifications")
                    .font(.headline)
                Spacer()
                if !board.records.isEmpty {
                    DeckitButton("Clear", size: .small) { board.onClear() }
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
                        name: "Notifications",
                        label: NotificationsBoard.name,
                        choose: board.choose,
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
                }
            }
        }
        .padding(NotificationsModel.room)
    }
}
