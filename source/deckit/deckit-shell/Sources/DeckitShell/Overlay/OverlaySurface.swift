//
//  OverlaySurface.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A document a page opened beside itself, laid as any page is, closed with it.
@MainActor
public protocol OverlaySurface: StagePage {
    func close()
}
