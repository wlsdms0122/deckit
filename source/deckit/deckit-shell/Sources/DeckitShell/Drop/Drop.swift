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
// on the surface it opened by the name it gives, and no other page's.
@MainActor
final class Drop {
    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        try channels.answer(Channels.ShellDrop.files) { payload, page in
            guard let page = page as? ModPage else { return .array([]) }
            let files = payload["surface"]?.string.map { name in page.surface(name)?.droppedFiles ?? [] }
            return .array((files ?? page.droppedFiles).map(JSONValue.string))
        }
    }
}
