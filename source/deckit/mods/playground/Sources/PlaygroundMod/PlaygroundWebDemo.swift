//
//  PlaygroundWebDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The web parts at work: a page laid in the view by `DeckitWebView`, with its title, address and loading, and a
// popover over the page that a press on the page puts away.
struct PlaygroundWebDemo: View {
    // MARK: - Property
    let id: String
    let page: PlaygroundPage?
    @Environment(\.shellLook) private var look
    @State private var isAboutOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "web-view": webView
            default: EmptyView()
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private var webView: some View {
        if let page {
            HStack(spacing: 8) {
                DeckitButton("Reload", size: .small) { page.reload() }
                DeckitButton("About the page", size: .small) { isAboutOpen.toggle() }
                    .deckitPopover(isPresented: $isAboutOpen, name: "About the page") {
                        VStack(alignment: .leading, spacing: 6) {
                            DeckitText(page.state.title.isEmpty ? "No title" : page.state.title)
                            Text("A press on the page puts this away")
                                .foregroundStyle(look.token.muted.color)
                        }
                        .frame(width: 240, alignment: .leading)
                    }
                Text(page.state.isLoading ? "Loading" : page.state.title)
                    .foregroundStyle(look.token.muted.color)
            }
            PlaygroundBox("The Playground's page") {
                if let shown = page.page {
                    DeckitWebView(shown)
                        .frame(height: 220)
                } else {
                    Text(page.failure.isEmpty ? "Opening the page" : page.failure)
                        .foregroundStyle(look.token.muted.color)
                }
            }
            .task { await page.open() }
        } else {
            Text("A page is laid only where the shell and its web engine are there.")
                .foregroundStyle(look.token.muted.color)
        }
    }
}
