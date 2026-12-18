//
//  TreeLine.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

// A row a tree shows: its `node`, how deep it lies, 0 at the top, and the key of the group it is in.
struct TreeLine: Hashable {
    // MARK: - Property
    let node: TreeNode
    let depth: Int
    let parent: String?
}
