//
//  WKWebView+Background.swift
//  DeckitWeb
//
//  Created by JSilver on 12/15/26.
//

import WebKit

extension WKWebView {
    // MARK: - Public
    // Clear where the document draws nothing, on the screen and in its snapshot, where WebKit lets a page be.
    func drawNoBackground() {
        guard responds(to: NSSelectorFromString("_setDrawsBackground:")) else { return }
        setValue(false, forKey: "drawsBackground")
    }
}
