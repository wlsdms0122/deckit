//
//  RegionTable.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The places mods' pages give in their windows, each for one interface its mod provides and showing at most one
// child's view, `Key` naming the page. A mod whose view names an interface it uses as its parent is a child, whether it
// runs or not, of the owner of that interface, and is shown in a region that mod gives for it. A child is in one region
// at a time; as another owns its interface, or its view names another, it leaves the region it was in.
struct RegionTable<Key: Hashable> {
    // MARK: - Property
    // A place in one of the page's windows, by the window's id, `rect` in it; nil, a window not given yet.
    struct Place: Equatable {
        let key: Key
        let number: Int
        let parent: String
        let interface: String
        var window: Int?
        var rect: Rect
        var child: String?
    }

    // A mod as the regions read it: the interfaces it provides, the interface its view names as its parent, and the
    // owner of that interface that it reaches, or nil.
    struct Kin: Equatable {
        let id: String
        let name: String
        let provides: Set<String>
        let interface: String?
        let parent: String?
    }

    // Why a place is refused.
    struct Refusal: Error, Equatable {
        let message: String
    }

    // The mods in their order.
    var kin: [Kin] = [] {
        didSet { settle() }
    }

    private(set) var places: [Place] = []

    // MARK: - Public
    // The interface the mod's view names as its parent, or nil.
    func interfaceOf(_ id: String) -> String? {
        kin.first { one in one.id == id }?.interface
    }

    // The mod whose regions the mod's view is shown in, or nil.
    func parentOf(_ id: String) -> String? {
        kin.first { one in one.id == id }?.parent
    }

    func providesOf(_ id: String?) -> Set<String> {
        kin.first { one in one.id == id }?.provides ?? []
    }

    // Interface -> its children, running or not, in the mods' order, for each interface `parent` provides.
    func childrenOf(_ parent: String?) -> [String: [Kin]] {
        guard let parent else { return [:] }
        var children: [String: [Kin]] = [:]
        for named in providesOf(parent) {
            children[named] = kin.filter { one in one.interface == named && one.parent == parent }
        }
        return children
    }

    // The region `number` of page `key`, made for `interface` as first given; its window and rect as given where it is
    // for that interface. Answers whether it changed.
    @discardableResult
    mutating func setRect(_ key: Key, _ number: Int, parent: String, interface: String, window: Int?, rect: Rect)
        -> Bool {
        guard let at = index(key, number) else {
            places.append(Place(key: key, number: number, parent: parent, interface: interface, window: window,
                                rect: rect, child: nil))
            return true
        }
        guard places[at].interface == interface, places[at].window != window || places[at].rect != rect else {
            return false
        }
        places[at].window = window
        places[at].rect = rect
        return true
    }

    // The child `id` shown in region `number` of page `key`, or none for nil: it leaves any other region it was in.
    // Refused where `parent` does not provide `interface`, `id` is no child of it here, or the region is for another.
    mutating func place(_ key: Key, _ number: Int, parent: String, interface: String, child id: String?)
        throws(Refusal) {
        guard providesOf(parent).contains(interface) else {
            throw Refusal(message: "\(parent) does not provide \(interface)")
        }
        if let id, interfaceOf(id) != interface || parentOf(id) != parent {
            throw Refusal(message: "\(id) is not a child of \(interface) here")
        }
        if index(key, number) == nil {
            let none = Rect(x: 0, y: 0, width: 0, height: 0)
            setRect(key, number, parent: parent, interface: interface, window: nil, rect: none)
        }
        let at = index(key, number) ?? places.count - 1
        guard places[at].interface == interface else {
            throw Refusal(message: "the region is for \(places[at].interface), not \(interface)")
        }
        if let id {
            for one in places.indices where places[one].child == id {
                places[one].child = nil
            }
        }
        places[at].child = id
    }

    // Answers whether a region ended.
    @discardableResult
    mutating func end(_ key: Key, _ number: Int) -> Bool {
        guard let at = index(key, number) else { return false }
        places.remove(at: at)
        return true
    }

    // Every region of page `key` ends; answers whether one did.
    @discardableResult
    mutating func endAll(_ key: Key) -> Bool {
        let before = places.count
        places.removeAll { place in place.key == key }
        return places.count != before
    }

    // child id -> its window and rect there, in the regions' order: the children `parent`'s regions show, of those
    // `shows(id)` lets on screen, each in a window given and of some size.
    func laidOut(_ parent: String, shows: (String) -> Bool) -> [(child: String, window: Int, rect: Rect)] {
        places.compactMap { place in
            guard place.parent == parent, let child = place.child, holds(place, child), shows(child),
                let window = place.window, place.rect.width > 0, place.rect.height > 0
            else { return nil }
            return (child, window, place.rect)
        }
    }

    // MARK: - Private
    private func index(_ key: Key, _ number: Int) -> Int? {
        places.firstIndex { place in place.key == key && place.number == number }
    }

    // Whether the region may show the child now: its parent is the owner of the region's interface.
    private func holds(_ place: Place, _ child: String) -> Bool {
        interfaceOf(child) == place.interface && parentOf(child) == place.parent
    }

    // A child the region no longer holds leaves it.
    private mutating func settle() {
        for at in places.indices {
            if let child = places[at].child, !holds(places[at], child) { places[at].child = nil }
        }
    }
}
