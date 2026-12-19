//
//  NotificationCard.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// One notification as a row of the center or a toast, as the page draws its item: its sender's icon, its title and,
// in a row, when it came, its body, its actions, and a button at the top trailing corner that takes it away.
struct NotificationCard: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    let record: NotificationRecord
    let icon: String
    let isRow: Bool
    let onPress: (Int?) -> Void
    let onRemove: () -> Void

    private var title: String { record.title.isEmpty ? record.sender.name : record.title }

    var body: some View {
        HStack(alignment: .top, spacing: NotificationsModel.inset) {
            DeckitAppIcon(icon, alt: record.sender.name)
            VStack(alignment: .leading, spacing: NotificationsModel.wordsGap) {
                HStack(alignment: .firstTextBaseline, spacing: NotificationsModel.inset) {
                    Text(title)
                        .font(DeckitToken.body.font.weight(.semibold))
                        .lineLimit(1)
                        .read(role: "text", name: title)
                    Spacer(minLength: 0)
                    if isRow {
                        let time = NotificationTime.text(record.posted)
                        Text(time)
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(look.token.muted.color)
                            .read(role: "text", name: time)
                    }
                }
                .frame(height: NotificationsModel.titleHeight)
                if !record.body.isEmpty {
                    Text(record.body)
                        .font(DeckitToken.body.font)
                        .lineSpacing(DeckitToken.body.lineSpacing)
                        .padding(.vertical, DeckitToken.body.lineSpacing / 2)
                        .foregroundStyle(look.token.muted.color)
                        .lineLimit(2)
                        .read(role: "text", name: record.body)
                }
                if !record.actions.isEmpty {
                    HStack(spacing: NotificationsModel.actionsGap) {
                        ForEach(Array(record.actions.enumerated()), id: \.offset) { place, action in
                            DeckitButton(action.title, size: .small) { onPress(place) }
                        }
                    }
                    .padding(.top, NotificationsModel.actionsRoom)
                }
            }
        }
        .padding(.vertical, NotificationsModel.inset)
        .padding(.leading, NotificationsModel.inset)
        .padding(.trailing, NotificationsModel.closeRoom)
        .frame(width: NotificationsModel.width - 2 * NotificationsModel.room, alignment: .leading)
        .contentShape(Rectangle())
        .press { onPress(nil) }
        .overlay(alignment: .topTrailing) {
            DeckitIconButton(symbol: "xmark", title: isRow ? "Remove" : "Close", size: .small, muted: true) {
                onRemove()
            }
            .padding(NotificationsModel.closeInset)
        }
    }
}
