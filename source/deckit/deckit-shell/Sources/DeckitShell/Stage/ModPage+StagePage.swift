//
//  ModPage+StagePage.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import DeckitWeb

// A mod's page is closed once it is gone.
extension ModPage: StagePage {
    public var isClosed: Bool { isGone }
}
