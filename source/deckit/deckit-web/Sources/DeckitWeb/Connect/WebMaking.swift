//
//  WebMaking.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deckit
import DeckitSystem

// Makes each mod's page with `maker`, a mod's page showing its web pages through `web`.
@MainActor
final class WebMaking: PageMaker {
    // MARK: - Property
    private let maker: any PageMaker
    private let web: WebPages

    // MARK: - Initializer
    init(maker: any PageMaker, web: WebPages) {
        self.maker = maker
        self.web = web
    }

    // MARK: - Public
    func page(for mod: Mod) -> any Page {
        let page = maker.page(for: mod)
        if let page = page as? ModPage { web.embed(page) }

        return page
    }
}
