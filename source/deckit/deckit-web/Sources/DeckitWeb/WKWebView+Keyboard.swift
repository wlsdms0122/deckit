//
//  WKWebView+Keyboard.swift
//  DeckitWeb
//
//  Created by JSilver on 12/14/26.
//

import WebKit

extension WKWebView {
    // MARK: - Public
    // The keyboard handed to the page, in its window, as a press or a key handed to it gives it.
    public func takeKeyboard() {
        switch self {
        case let page as WebPageView:
            page.take()

        case let tab as TabView:
            tab.take()

        default:
            window?.makeFirstResponder(self)
        }
    }
}
