//
//  WebLabelTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/14/26.
//

import Testing
@testable import DeckitWeb

// What a window showing a web page is titled, as deckit-electron/web/model/label.js titles it.
struct WebLabelTests {
    // MARK: - Test
    @Test("a web page's window says its title and its site, or the site alone, or the title alone off the web")
    func labels() {
        #expect(WebLabel.of(title: "Example Domain", url: "https://example.com/") == "Example Domain (example.com)")
        #expect(WebLabel.of(title: "", url: "http://example.com:8080/a") == "example.com:8080")
        #expect(WebLabel.of(title: "example.com", url: "https://example.com:443/") == "example.com")
        #expect(WebLabel.of(title: "Notes", url: "deckit://notes.mod/") == "Notes")
    }
}
