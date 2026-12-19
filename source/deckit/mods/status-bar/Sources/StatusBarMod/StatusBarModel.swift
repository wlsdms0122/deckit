//
//  StatusBarModel.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics
import Foundation
import DeckitKit

// The status bar as plain data, as the web mod's model: the items mods give it, the order they came in, which of them
// are fixed and how the person fixes one, and where each is laid in the capsule's two regions.
enum StatusBarModel {
    static let interface = "status-bar/items"
    static let commands = "deckit/commands"
    // The capsule: its height, the inset around its regions, and the room between items and between the regions.
    static let height: CGFloat = 28
    static let inset: CGFloat = 2
    static let gap: CGFloat = 4
    // An item: its height, the glyph, the padding at each side and the room between its parts, the most characters
    // of a label and a character's width until a text is measured.
    static let itemHeight: CGFloat = 24
    static let glyph: CGFloat = 16
    static let padding: CGFloat = 8
    static let letters = 24
    static let letter: CGFloat = 7
    static let mostCount = 99
    // The items that are fixed until the person names others: the ids of their mods, the first rightmost.
    static let fixedAtFirst = ["clock", "notifications", "spaces", "switcher"]
    static let keep = "Keep in Bar"
    static let keepNoMore = "Don't Keep in Bar"
    private static let named = 64
    private static let declaredKeys: Set<String> = ["name", "icon", "command"]
    private static let setKeys: Set<String> = ["label", "count", "tone"]

    // The item a mod declares, or nil for an entry of another shape.
    static func declared(_ entry: Value) -> StatusBarDeclared? {
        guard case let .object(members) = entry, Set(members.keys).isSubset(of: declaredKeys) else { return nil }
        guard let name = members["name"]?.string, isName(name) else { return nil }
        guard let icon = word(members["icon"]), let command = word(members["command"]) else { return nil }
        return StatusBarDeclared(name: name, icon: icon.string, command: command.string)
    }

    // The item of a mod after `set(given)`, or nil for another shape: with `declared` `given` holds the label, the
    // count and the tone alone, without it the name, the glyph and the command too.
    static func held(_ given: Value, declared: StatusBarDeclared? = nil) -> StatusBarHeld? {
        guard case let .object(members) = given else { return nil }
        let taken = declared == nil ? declaredKeys.union(setKeys) : setKeys
        guard Set(members.keys).isSubset(of: taken) else { return nil }
        let from = declared ?? self.declared(.object(members.filter { declaredKeys.contains($0.key) }))
        guard let from else { return nil }
        let label: String
        switch members["label"] {
        case nil:
            label = ""
        case let .string(given)? where given.utf16.count <= letters:
            label = given
        default:
            return nil
        }
        let count: Int?
        switch members["count"] {
        case nil, .null?:
            count = nil
        case let .number(number)? where number >= 0 && number.rounded() == number && number <= Double(Int.max):
            count = Int(number)
        default:
            return nil
        }
        let tone: StatusBarTone
        switch members["tone"] {
        case nil:
            tone = .plain
        case let .string(given)?:
            guard let named = StatusBarTone(rawValue: given) else { return nil }
            tone = named
        default:
            return nil
        }
        return StatusBarHeld(declared: from, label: label, count: count, tone: tone)
    }

    // A declared item before its mod sets anything, and once it took back what it set.
    static func rest(of declared: StatusBarDeclared) -> StatusBarHeld {
        StatusBarHeld(declared: declared, label: "", count: nil, tone: .plain)
    }

    // The order kept once the items of `ids` stand: `order` whole, then those new to it.
    static func order(_ order: [String], with ids: [String]) -> [String] {
        var next = order
        for id in ids where !next.contains(id) {
            next.append(id)
        }
        return next
    }

    // What a count writes: the number, or the most with a plus beyond it.
    static func countText(_ count: Int) -> String {
        count > mostCount ? "\(mostCount)+" : String(count)
    }

    // How wide an item is laid: a glyph alone is 32; a label adds its width and a count the width of its text.
    static func width(of item: StatusBarItem, widths: [String: CGFloat] = [:]) -> CGFloat {
        let drawn = { (text: String) in (widths[text] ?? CGFloat(text.count) * letter).rounded(.up) }
        var parts: [CGFloat] = []
        if item.icon != nil { parts.append(glyph) }
        if !item.label.isEmpty { parts.append(drawn(item.label)) }
        if let count = item.count { parts.append(drawn(countText(count))) }
        return 2 * padding + parts.reduce(0, +) + CGFloat(parts.count - 1) * gap
    }

    // The capsule laid of `items` in the order they came: those in `fixed` stand at its right end in that list's
    // order, the first rightmost, the others left of it in a strip that scrolls, `scroll` held from 0 to the most.
    // The capsule is as wide as its items and no wider than `room`; with no item laid it is 0 wide.
    static func bar(
        _ items: [StatusBarItem],
        widths: [String: CGFloat] = [:],
        fixed: [String] = [],
        room: CGFloat? = nil,
        scroll: CGFloat = 0
    ) -> StatusBarLayout {
        let standing = items.filter(\.shows)
        let held = fixed.flatMap { id in standing.filter { $0.id == id } }
        let loose = standing.filter { !fixed.contains($0.id) }
        let across = span(held, widths: widths)
        let extent = span(loose, widths: widths)
        let between = !held.isEmpty && !loose.isEmpty ? gap : 0
        let least = 2 * inset + across
        let whole = least + between + extent
        let width = standing.isEmpty ? 0 : max(least, min(whole, room ?? .infinity))
        let view = max(0, width - least - between)
        let most = max(0, extent - view)
        let at = min(max(0, scroll), most)
        let fixedRect = held.isEmpty
            ? nil
            : CGRect(x: width - inset - across, y: inset, width: across, height: itemHeight)
        let scrolledRect = loose.isEmpty || view == 0
            ? nil
            : CGRect(x: inset, y: inset, width: view, height: itemHeight)
        let fixedItems = row(held, region: .fixed, widths: widths, across: across).map { item in
            StatusBarLaidItem(
                id: item.id,
                region: .fixed,
                at: item.at,
                rect: item.at.offsetBy(dx: fixedRect?.minX ?? 0, dy: inset)
            )
        }
        let scrolledItems = row(loose, region: .scrolled, widths: widths, across: extent).map { item in
            let left = max(0, item.at.minX - at)
            let shown = min(view, item.at.maxX - at) - left
            let rect = shown > 0 ? CGRect(x: inset + left, y: inset, width: shown, height: itemHeight) : nil
            return StatusBarLaidItem(id: item.id, region: .scrolled, at: item.at, rect: rect)
        }
        return StatusBarLayout(
            width: width,
            height: height,
            scroll: at,
            most: most,
            fixed: fixedRect,
            scrolled: scrolledRect,
            extent: extent,
            items: fixedItems + scrolledItems
        )
    }

    // How far the bar is scrolled once the item `id` is in view whole: as it is where it is already, else the least
    // from there. An item wider than the scrolled region shows from its left end.
    static func scroll(_ bar: StatusBarLayout, to id: String) -> CGFloat {
        guard let item = bar.items.first(where: { $0.id == id && $0.region == .scrolled }),
              let scrolled = bar.scrolled
        else { return bar.scroll }
        return min(item.at.minX, max(bar.scroll, item.at.maxX - scrolled.width))
    }

    // How far a turn of the wheel scrolls the bar: by its sideways part, or by the vertical one where that is larger.
    static func turn(dx: CGFloat, dy: CGFloat) -> CGFloat {
        abs(dx) >= abs(dy) ? dx : dy
    }

    // The fixed ids once the item `id` is fixed, `on`, or not: one fixed comes last, one fixed no more leaves.
    static func fixed(_ list: [String], id: String, on: Bool) -> [String] {
        if on { return list.contains(id) ? list : list + [id] }
        return list.filter { $0 != id }
    }

    // The menu a context press at `point` in the capsule opens, or nil where no item is in view there.
    static func menu(_ bar: StatusBarLayout, fixed list: [String], at point: CGPoint) -> StatusBarMenu? {
        guard let item = bar.items.first(where: { $0.rect?.contains(point) ?? false }), let rect = item.rect else {
            return nil
        }
        let isOn = !list.contains(item.id)
        return StatusBarMenu(
            id: item.id,
            label: isOn ? keep : keepNoMore,
            isOn: isOn,
            point: CGPoint(x: rect.minX, y: bar.height + gap)
        )
    }

    private static func isName(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value.utf16.count <= named
    }

    // A glyph's or a command's word, `.null` for one left out, or nil for another shape.
    private static func word(_ value: Value?) -> Value? {
        switch value {
        case nil, .null?:
            return .null
        case let .string(word)? where isWord(word):
            return .string(word)
        default:
            return nil
        }
    }

    private static func isWord(_ value: String) -> Bool {
        (1...64).contains(value.utf8.count)
            && value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }

    private static func span(_ row: [StatusBarItem], widths: [String: CGFloat]) -> CGFloat {
        row.map { width(of: $0, widths: widths) }.reduce(0, +) + CGFloat(max(0, row.count - 1)) * gap
    }

    // Where each item of a row `across` wide is drawn in it, from the right, the first rightmost, not yet in view.
    private static func row(
        _ row: [StatusBarItem],
        region: StatusBarRegion,
        widths: [String: CGFloat],
        across: CGFloat
    ) -> [StatusBarLaidItem] {
        var right = across
        return row.map { item in
            let width = width(of: item, widths: widths)
            let place = CGRect(x: right - width, y: 0, width: width, height: itemHeight)
            right = place.minX - gap
            return StatusBarLaidItem(id: item.id, region: region, at: place, rect: nil)
        }
    }
}
