//
//  Site.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// What a web page is asked to load, and what becomes of it (deckit-shell/web/engine/model/site.js).
enum Site {
    // MARK: - Public
    // The site of a web address, as a permission is held for it: its origin, or "" for an address of no web site.
    static func origin(of address: String) -> String {
        guard let parts = URLComponents(string: address), let scheme = parts.scheme?.lowercased(),
            scheme == "http" || scheme == "https", let host = parts.host?.lowercased(), !host.isEmpty
        else {
            return ""
        }
        let fallback = scheme == "http" ? 80 : 443
        let port = parts.port.flatMap { port in port == fallback ? nil : ":\(port)" } ?? ""
        return "\(scheme)://\(host)\(port)"
    }

    static func isWeb(_ address: String) -> Bool {
        let scheme = address.prefix { character in character != ":" }.lowercased()
        return (scheme == "http" || scheme == "https") && address.dropFirst(scheme.count).hasPrefix("://")
    }

    // Whether `address` names a blank page: no address, or `about:blank`.
    static func isBlank(_ address: String) -> Bool {
        address.isEmpty || address.range(of: "^about:blank(?:[?#]|$)", options: [.regularExpression, .caseInsensitive])
            != nil
    }

    static func isFile(_ address: String) -> Bool {
        address.lowercased().hasPrefix("file:")
    }

    // What becomes of a web page asked to load `to` from `from`: a file document never becomes a web one in its page,
    // so the web it asks for leaves it; a link the page follows goes where the web takes it; anything else loads only
    // where it may show, the web anywhere and a file only in the mod's own page for a mod that may read `files`.
    static func verdict(to: String, from: String, inPage: Bool, followed: Bool, files: Bool) -> LoadVerdict {
        if isFile(from) && isWeb(to) { return .leave }
        if followed || isWeb(to) { return .load }
        return inPage && isFile(to) && files ? .load : .refuse
    }
}

enum LoadVerdict {
    case load
    case refuse
    case leave
}
