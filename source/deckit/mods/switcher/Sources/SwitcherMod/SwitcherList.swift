//
//  SwitcherList.swift
//  SwitcherMod
//
//  Created by JSilver on 12/18/26.
//

import DeckitKit

// The Switcher's list for a query. With none: the Now actions, then the listed actions used most (`used`, by
// `SwitcherUses.key`), then the apps, those last in front first, then each
// mod's actions under its name, grouped. With one: the actions mods answered for it (`searched`), then the apps and
// actions it matches, best first, then the answered fallbacks, with no headings. Inside a list an action opened, only
// what its mod answered there.
enum SwitcherList {
    // The most rows a query lists.
    static let searchLimit = 60
    // The most rows a number picks.
    static let numberedLimit = 9
    // The most rows the Recent block lists.
    static let recentLimit = 8

    static func items(
        apps: [ShellApp],
        recent: [String],
        actions: [SwitcherAction],
        searched: [SwitcherAction] = [],
        now: [SwitcherAction] = [],
        used: [String: Double] = [:],
        inside: SwitcherAction? = nil,
        query: String
    ) -> [SwitcherItem] {
        guard inside == nil else {
            return searched.enumerated().map { SwitcherItem.action($1, at: $0, place: .inside) }
        }
        let ordered = order(apps, by: recent)
        let actionItems = actions.enumerated().map { SwitcherItem.action($1, at: $0) }
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard trimmed.isEmpty else {
            let answered = searched.enumerated().map { SwitcherItem.action($1, at: actions.count + $0) }
            let above = answered.filter { $0.action?.isFallback == false }
            let below = answered.filter { $0.action?.isFallback == true }
            return above + search(ordered.map(SwitcherItem.app) + actionItems, trimmed) + below
        }
        var listed = now.isEmpty ? [] : [SwitcherItem.heading("Now")]
        listed += now.enumerated().map { SwitcherItem.action($1, at: $0, place: .now) }
        let usedMost = actions.enumerated()
            .filter { (used[SwitcherUses.key(of: $0.element)] ?? 0) > 0 }
            .sorted { used[SwitcherUses.key(of: $0.element)] ?? 0 > used[SwitcherUses.key(of: $1.element)] ?? 0 }
            .prefix(recentLimit)
        listed += usedMost.isEmpty ? [] : [SwitcherItem.heading("Recent")]
        listed += usedMost.map { SwitcherItem.action($0.element, at: $0.offset, place: .recent) }
        listed += ordered.isEmpty ? [] : [SwitcherItem.heading("Apps")] + ordered.map(SwitcherItem.app)
        var sections: [String] = []
        for item in actionItems where !sections.contains(item.action?.mod ?? "") {
            sections.append(item.action?.mod ?? "")
        }
        for mod in sections {
            let name = apps.first { $0.id == mod }?.name ?? mod
            listed.append(.heading(name))
            listed += grouped(actionItems.filter { $0.action?.mod == mod }, of: mod)
        }
        return listed
    }

    // The ids of the rows ⌘1 to ⌘9 pick: the first nine whose pick does something.
    static func numbered(_ items: [SwitcherItem]) -> [String] {
        items.filter(\.isActionable).prefix(numberedLimit).map(\.id)
    }

    // Whether picking `item` does something now: it is actionable and not an action whose run is under way.
    static func pickable(_ item: SwitcherItem, running: [SwitcherAction]) -> Bool {
        item.isActionable && !running.contains { $0 == item.action }
    }

    // The row picked in `items` as listed for `query`: with one typed, the first app it matches, or the first row
    // where it matches none; with none, the first row. Only a row whose pick does something.
    static func picked(_ items: [SwitcherItem], query: String) -> String? {
        let rows = items.filter(\.isActionable)
        let typed = !query.trimmingCharacters(in: .whitespaces).isEmpty
        return (typed ? rows.first { $0.app != nil } : nil)?.id ?? rows.first?.id
    }

    private static func order(_ apps: [ShellApp], by recent: [String]) -> [ShellApp] {
        let ranked = Dictionary(recent.enumerated().map { ($1, $0) }) { first, _ in first }
        return apps.enumerated()
            .sorted { left, right in
                let leftRank = ranked[left.element.id] ?? recent.count + left.offset
                let rightRank = ranked[right.element.id] ?? recent.count + right.offset
                return leftRank < rightRank
            }
            .map(\.element)
    }

    // A mod's actions: those with no group first, then each group under its heading, in the order each first comes.
    private static func grouped(_ items: [SwitcherItem], of mod: String) -> [SwitcherItem] {
        var groups: [String] = []
        for item in items where !groups.contains(item.action?.group ?? "") {
            groups.append(item.action?.group ?? "")
        }
        var listed = items.filter { $0.action?.group.isEmpty != false }
        for group in groups where !group.isEmpty {
            listed.append(.heading(group, id: "\(mod):\(group)"))
            listed += items.filter { $0.action?.group == group }
        }
        return listed
    }

    private static func search(_ items: [SwitcherItem], _ query: String) -> [SwitcherItem] {
        let found = items.compactMap { item -> SwitcherFound? in
            // Its keywords never beat a match found in its name.
            let keywords = MatchField(keywords(of: item).joined(separator: " "), weight: 0.8, cap: .inside)
            let fields = [MatchField(item.label, isName: true), keywords]
            return Match.find(in: fields, query).map { SwitcherFound(item: item, match: $0) }
        }
        let sorted = found.enumerated().sorted { left, right in
            if left.element.match.beats(right.element.match) { return true }
            if right.element.match.beats(left.element.match) { return false }
            return left.offset < right.offset
        }
        return sorted.prefix(searchLimit).map(\.element.item)
    }

    private static func keywords(of item: SwitcherItem) -> [String] {
        item.app?.keywords ?? item.action?.keywords ?? []
    }
}
