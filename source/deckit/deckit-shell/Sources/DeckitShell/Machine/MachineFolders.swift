//
//  MachineFolders.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The machine's dialog that chooses folders, titled `title`, its button `button`, telling `message`: the paths
// chosen, one unless `multiple`, and none when it is put away.
@MainActor
public protocol MachineFolders: AnyObject {
    func chooseFolders(title: String, button: String, message: String, multiple: Bool) async -> [String]
}
