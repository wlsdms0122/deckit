//
//  Drop.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitSystem
import DeckitWeb
import DeckitWire

// The files dropped on mods' pages (deckit-sdk/shell/drop): a mod's page is answered the paths dropped on it last, or
// on the surface it opened by the name it gives, and no other page's; a page whose windows show surfaces it draws, the
// paths `droppedOf` answers of it and that name.
@MainActor
final class Drop {
    // MARK: - Property
    var droppedOf: ((any Page, String?) -> [String]?)?

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        try channels.answer(Channels.ShellDrop.files) { [weak self] payload, page in
            guard let page = page as? ModPage else {
                let files = self?.droppedOf?(page, payload["surface"]?.string) ?? []
                return .array(files.map(JSONValue.string))
            }
            let files = payload["surface"]?.string.map { name in page.surface(name)?.droppedFiles ?? [] }
            return .array((files ?? page.droppedFiles).map(JSONValue.string))
        }
    }
}
