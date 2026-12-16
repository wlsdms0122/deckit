//
//  WebLabel.swift
//  DeckitWeb
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// What a window showing a web page is titled (deckit-electron/web/model/label.js): the page's title, with the site it
// is on when the address is a web site's and the title is not the site itself, or the site alone while the page has
// no title.
enum WebLabel {
    static func of(title: String, url: String) -> String {
        let site = site(of: url)
        guard !site.isEmpty, title != site else { return title }

        return title.isEmpty ? site : "\(title) (\(site))"
    }

    // The host of a web address, with its port where that is not the scheme's own, or "" for an address of no web
    // site.
    private static func site(of url: String) -> String {
        guard let parts = URLComponents(string: url), let scheme = parts.scheme?.lowercased(),
            scheme == "http" || scheme == "https", let host = parts.host?.lowercased(), !host.isEmpty
        else {
            return ""
        }
        let fallback = scheme == "http" ? 80 : 443
        let port = parts.port.flatMap { port in port == fallback ? nil : ":\(port)" } ?? ""

        return "\(host)\(port)"
    }
}
