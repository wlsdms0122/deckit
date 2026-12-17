//
//  NotificationCard.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// One notification as a row of the center or a toast: its sender's icon, its title and body, its actions, and a
// button that takes it away.
struct NotificationCard: View {
    // MARK: - Property
    let record: NotificationRecord
    let icon: String
    let isRow: Bool
    let onPress: (Int?) -> Void
    let onRemove: () -> Void

    private var title: String { record.title.isEmpty ? record.sender.name : record.title }

    var body: some View {
        HStack(alignment: .top, spacing: NotificationsModel.inset) {
            DeckitAppIcon(icon, alt: record.sender.name)
            VStack(alignment: .leading, spacing: NotificationsModel.gap) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .read(role: "text", name: title)
                if !record.body.isEmpty {
                    Text(record.body)
                        .lineLimit(2)
                        .read(role: "text", name: record.body)
                }
                if !record.actions.isEmpty {
                    HStack(spacing: NotificationsModel.gap) {
                        ForEach(Array(record.actions.enumerated()), id: \.offset) { place, action in
                            DeckitButton(action.title, size: .small) { onPress(place) }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            DeckitIconButton(symbol: "xmark", title: isRow ? "Remove" : "Close", size: .small, muted: true) {
                onRemove()
            }
        }
        .padding(NotificationsModel.inset)
        .frame(width: NotificationsModel.width - 2 * NotificationsModel.room, alignment: .leading)
    }
}
