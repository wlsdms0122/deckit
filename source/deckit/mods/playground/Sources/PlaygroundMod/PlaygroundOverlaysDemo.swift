//
//  PlaygroundOverlaysDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The overlay parts live: the quick pick, the modal and toasts.
struct PlaygroundOverlaysDemo: View {
    // MARK: - Property
    let id: String
    @State private var query = ""
    @State private var active: String? = "apple"
    @State private var told = ""
    @State private var shownToasts: Set<String> = ["done", "failure", "action"]
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "quick-pick": quickPick
            case "modal": modal
            case "toast": toast
            default: EmptyView()
            }
            if !told.isEmpty {
                Text(told)
                    .foregroundStyle(look.token.muted.color)
            }
        }
    }

    // MARK: - Private
    private var fruits: [PlaygroundFruit] {
        let words = query.lowercased()
        return PlaygroundFruit.all.filter { $0.kind == .heading || words.isEmpty || $0.id.contains(words) }
    }

    private var quickPick: some View {
        PlaygroundBox("A heading, options and a disabled option, in a scope") {
            DeckitQuickPick(
                fruits,
                key: \.id,
                text: $query,
                active: $active,
                placeholder: "Find a fruit",
                kind: \.kind,
                label: \.name,
                pick: { told = "Picked \($0.name)" },
                tallest: 260,
                scope: QuickPickScope("Fruits", icon: "star", isAppIcon: false)
            ) { fruit, picked in
                DeckitRow(fruit.name, size: .small, active: picked)
            }
            .frame(height: 300)
        }
    }

    private var modal: some View {
        PlaygroundBox("A card on glass filling its window, here a frame") {
            DeckitModal(name: "Confirm") {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Delete the file?")
                        .font(.system(size: 15, weight: .semibold))
                    Text("It goes to the trash.")
                        .foregroundStyle(look.token.muted.color)
                    HStack {
                        Spacer()
                        DeckitButton("Cancel") { told = "Cancelled" }
                        DeckitButton("Delete", variant: .primary) { told = "Deleted" }
                    }
                }
                .padding(20)
            }
            .frame(height: 240)
        }
    }

    @ViewBuilder
    private var toast: some View {
        PlaygroundBox("Done") {
            if shownToasts.contains("done") {
                DeckitToast("Saved.") { shownToasts.remove("done") }
            }
        }
        PlaygroundBox("Failure") {
            if shownToasts.contains("failure") {
                DeckitToast("Could not save.", kind: .failure) { shownToasts.remove("failure") }
            }
        }
        PlaygroundBox("With an action") {
            if shownToasts.contains("action") {
                DeckitToast("Moved to the trash.", action: PartAction("Undo") { told = "Undone" }) {
                    shownToasts.remove("action")
                }
            }
        }
        DeckitButton("Show Them Again", size: .small) { shownToasts = ["done", "failure", "action"] }
    }
}
