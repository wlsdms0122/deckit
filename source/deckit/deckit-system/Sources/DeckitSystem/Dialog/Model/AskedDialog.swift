//
//  AskedDialog.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A dialog up, numbered `ask`, as what shows the dialogs is told it: `from` is who asks as a person reads it, the
// site's origin of a web page and the mod's name of any other.
public struct AskedDialog {
    // MARK: - Property
    public let ask: Int
    public let page: any Page
    public let kind: String
    public let message: String
    public let value: String
    public let from: String
}
