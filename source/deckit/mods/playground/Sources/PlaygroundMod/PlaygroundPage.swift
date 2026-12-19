//
//  PlaygroundPage.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/19/26.
//

import Foundation
import Observation
import DeckitKit

// The web page the web view lays: the Playground's own page, a file in its folder, loaded with no network as its
// `system.files` grant lets it. Opened once, as it is first shown, and kept while the window is.
@MainActor
@Observable
final class PlaygroundPage {
    // MARK: - Property
    private static let session = "playground"
    // The page's file: the executable is at native/Mod in the mod's folder, its page at page/index.html.
    static var address: String {
        guard let executable = Bundle.main.executableURL else { return "" }

        return executable
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "page/index.html")
            .absoluteString
    }

    private(set) var page: WebPage?
    private(set) var state = WebPageState.blankPage
    private(set) var failure = ""
    @ObservationIgnored private let pages: ShellWeb
    @ObservationIgnored private let web: WebHandle

    // MARK: - Initializer
    init(pages: ShellWeb, web: WebHandle) {
        self.pages = pages
        self.web = web
    }

    // MARK: - Public
    // Opens the page, where none is open yet; what stops it is said in `failure`.
    func open() async {
        guard page == nil else { return }
        do {
            let session = try web.session(Self.session)
            let page = try await pages.view(session: session, url: Self.address)
            page.onChange = { [weak self] state in self?.state = state }
            page.onClose = { [weak self] in
                self?.page = nil
                self?.state = .blankPage
            }
            self.page = page
            failure = ""
        } catch {
            failure = "\(error)"
        }
    }

    // Loads the page's file again, as it was first loaded.
    func reload() {
        try? page?.load(Self.address)
    }
}
