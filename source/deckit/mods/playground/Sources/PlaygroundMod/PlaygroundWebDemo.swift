//
//  PlaygroundWebDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The web parts at work: a page laid in the view by `DeckitWebView`, with its title, address and loading.
struct PlaygroundWebDemo: View {
    // MARK: - Property
    let id: String
    let page: PlaygroundPage?
    @Environment(\.shellLook) private var look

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
