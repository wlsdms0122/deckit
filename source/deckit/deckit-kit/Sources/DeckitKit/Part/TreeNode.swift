//
//  TreeNode.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

// An item of a tree, as `ui.tree` lists one: its key `id`, `label` it reads and shows by, the kit icon `symbol` drawn
// before it, and the items under it where it is a group, nil where it is a leaf.
public struct TreeNode: Identifiable, Hashable, Sendable {
    // MARK: - Property
    public let id: String
    public let label: String
    public let symbol: String
    public let children: [TreeNode]?

    // MARK: - Initializer
    public init(_ id: String, label: String, symbol: String = "", children: [TreeNode]? = nil) {
        self.id = id
        self.label = label
        self.symbol = symbol
        self.children = children
    }
}
