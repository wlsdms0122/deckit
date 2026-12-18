//
//  DeckitTree.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// The kit's tree, as `ui.tree` makes one: a row of `row` for each item shown, a group's items under it while its key
// is in `expanded`, each step in. A press on a row picks it, takes the focus and chooses it; a press on a group's
// arrow folds or unfolds it. While it holds the focus, up and down step the pick among the rows shown, Home and End
// take the first and last, right unfolds a group or steps into it, left folds a group or steps out to the one it is
// in, and Return chooses the one picked. It reads as a `tree` named `name`, each row a `treeitem` named by its label,
// `selected` while it is picked and a group `expanded` or `not expanded`, as the page's tree reads.
public struct DeckitTree<Row: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var selection: String?
    @Binding private var expanded: Set<String>
    @FocusState private var isFocused: Bool
    private let nodes: [TreeNode]
    private let name: String
    private let choose: (TreeNode) -> Void
    private let row: (TreeNode, Bool) -> Row

    public var body: some View {
        let lines = Self.lines(nodes, expanded: expanded)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines, id: \.node.id) { line in
                laid(line)
            }
        }
        .read(role: "tree", name: name)
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow, .home, .end, .return]) { press in
            handle(press.key, lines: lines)
        }
    }

    // MARK: - Initializer
    public init(
        _ nodes: [TreeNode],
        selection: Binding<String?>,
        expanded: Binding<Set<String>>,
        name: String = "",
        choose: @escaping (TreeNode) -> Void = { _ in },
        @ViewBuilder row: @escaping (TreeNode, Bool) -> Row
    ) {
        self.nodes = nodes
        _selection = selection
        _expanded = expanded
        self.name = name
        self.choose = choose
        self.row = row
    }

    // MARK: - Public
    // The rows `nodes` show while the groups of `expanded` are unfolded, in order.
    static func lines(_ nodes: [TreeNode], expanded: Set<String>, depth: Int = 0, parent: String? = nil) -> [TreeLine] {
        nodes.flatMap { node in
            let line = TreeLine(node: node, depth: depth, parent: parent)
            guard let children = node.children, expanded.contains(node.id) else { return [line] }
            return [line] + lines(children, expanded: expanded, depth: depth + 1, parent: node.id)
        }
    }

    // Where `key` leaves the pick `lead` among `lines` with the groups of `expanded` unfolded.
    static func step(_ key: KeyEquivalent, lead: String?, lines: [TreeLine], expanded: Set<String>) -> TreeStep {
        let index = lines.firstIndex { $0.node.id == lead }
        let stay = TreeStep(selection: lead, expanded: expanded)
        guard let index else {
            return TreeStep(selection: lines.first?.node.id, expanded: expanded)
        }
        let line = lines[index]
        switch key {
        case .upArrow:
            return TreeStep(selection: lines[max(index - 1, 0)].node.id, expanded: expanded)
        case .downArrow:
            return TreeStep(selection: lines[min(index + 1, lines.count - 1)].node.id, expanded: expanded)
        case .home:
            return TreeStep(selection: lines.first?.node.id, expanded: expanded)
        case .end:
            return TreeStep(selection: lines.last?.node.id, expanded: expanded)
        case .rightArrow:
            guard let children = line.node.children else { return stay }
            if !expanded.contains(line.node.id) {
                return TreeStep(selection: lead, expanded: expanded.union([line.node.id]))
            }
            return TreeStep(selection: children.first?.id ?? lead, expanded: expanded)
        case .leftArrow:
            if line.node.children != nil, expanded.contains(line.node.id) {
                return TreeStep(selection: lead, expanded: expanded.subtracting([line.node.id]))
            }
            return TreeStep(selection: line.parent ?? lead, expanded: expanded)
        default:
            return stay
        }
    }

    // MARK: - Private
    private func laid(_ line: TreeLine) -> some View {
        let node = line.node
        let picked = node.id == selection
        let isOpen = expanded.contains(node.id)
        return HStack(spacing: 2) {
            if node.children != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .foregroundStyle(look.token.muted.color)
                    .frame(width: 14, height: 14)
                    .contentShape(Rectangle())
                    .onTapGesture { fold(node) }
            } else {
                Color.clear.frame(width: 14, height: 14)
            }
            row(node, picked)
        }
        .padding(.leading, Double(line.depth) * 14)
        .contentShape(Rectangle())
        .onTapGesture {
            selection = node.id
            isFocused = true
            choose(node)
        }
        .read(role: "treeitem", name: node.label, states: states(node, picked: picked, isOpen: isOpen))
    }

    private func states(_ node: TreeNode, picked: Bool, isOpen: Bool) -> [String] {
        let open = node.children == nil ? [] : [isOpen ? "expanded" : "not expanded"]
        return (picked ? ["selected"] : []) + open
    }

    private func fold(_ node: TreeNode) {
        if expanded.contains(node.id) {
            expanded.remove(node.id)
            if Self.lines([node], expanded: expanded.union([node.id])).contains(where: { $0.node.id == selection }) {
                selection = node.id
            }
        } else {
            expanded.insert(node.id)
        }
    }

    private func handle(_ key: KeyEquivalent, lines: [TreeLine]) -> KeyPress.Result {
        guard !lines.isEmpty else { return .ignored }
        if key == .return {
            guard let node = lines.first(where: { $0.node.id == selection })?.node else { return .ignored }
            choose(node)
            return .handled
        }
        let step = Self.step(key, lead: selection, lines: lines, expanded: expanded)
        selection = step.selection
        expanded = step.expanded
        return .handled
    }
}
