//
//  Anchored.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A view under an anchor is a panel window that stands under a rect another window's mod named in its content
// (Window/Model/Anchor); a view at a place is one that stands at a place of the stage named here. Every rect is
// given, none is measured here. Windows are named by the ids the caller keeps.
public enum Anchored {
    // How far a view stays inside the stage and the desktop and under its anchor, the widths it is held between, the
    // least it is high, and its corners.
    public enum View {
        public static let margin: Double = 8
        public static let narrowest: Double = 240
        public static let widest: Double = 480
        public static let lowest: Double = 80
        public static let radius: Double = 12
    }

    // The places of the stage a view stands at by name, under the host's bar.
    public enum Place: String, CaseIterable, Sendable {
        case topRight = "top-right"
        case topLeft = "top-left"

        // The side of the stage it keeps to.
        var keepsLeft: Bool { self == .topLeft }
    }

    // The stage, and the desktop on it under the host's bar.
    public struct Bounds: Sendable {
        public var stage: Size
        public var desktop: Rect

        public init(stage: Size, desktop: Rect) {
            self.stage = stage
            self.desktop = desktop
        }
    }

    // An anchor a window tells: `owner` the mod that told it, `rect` in its window's content or on the stage as said
    // where it is given, and `mod` the one mod that may bind to it.
    public struct Told<Window: Hashable>: Hashable {
        public var window: Window
        public var owner: String
        public var id: String
        public var rect: Rect
        public var mod: String
    }

    // A window as what stands by anchors and at places sees it: `anchors` what its mod told; `content` where the
    // content of a window that stands by itself is on the stage, or nil while it is not there; `anchor` the name a view
    // binds by and `place` the place a view stands at, both nil for a window that stands by itself; `size` what a view
    // asks.
    public struct Window<ID: Hashable> {
        public var id: ID
        public var mod: String
        public var anchors: [Anchor]
        public var content: Rect?
        public var anchor: Anchor.Name?
        public var place: Place?
        public var size: Size

        public init(
            id: ID,
            mod: String,
            anchors: [Anchor] = [],
            content: Rect? = nil,
            anchor: Anchor.Name? = nil,
            place: Place? = nil,
            size: Size = Size(width: 0, height: 0)
        ) {
            self.id = id
            self.mod = mod
            self.anchors = anchors
            self.content = content
            self.anchor = anchor
            self.place = place
            self.size = size
        }
    }

    // MARK: - Public
    // Every anchor `windows` tell, in the order they opened. Where a mod names one id in two windows, the one of the
    // window opened first stands.
    public static func toldBy<ID>(_ windows: [Window<ID>]) -> [Told<ID>] {
        var told: [Told<ID>] = []
        for window in windows {
            for anchor in window.anchors where find(told, Anchor.Name(mod: window.mod, id: anchor.id)) == nil {
                told.append(
                    Told(window: window.id, owner: window.mod, id: anchor.id, rect: anchor.rect, mod: anchor.mod)
                )
            }
        }
        return told
    }

    // Whether a view of the mod `asker` is refused the anchor `name`: the one told by that name is given to another
    // mod. A name no window tells is refused nobody.
    public static func isForeign<ID>(_ told: [Told<ID>], _ name: Anchor.Name, asker: String) -> Bool {
        find(told, name).map { $0.mod != asker } ?? false
    }

    // Whether `name` is a place a view stands at.
    public static func isPlace(_ name: String?) -> Bool {
        name.flatMap(Place.init(rawValue:)) != nil
    }

    // Whether a panel window is a view: one that stands under an anchor or at a place, and at no edge.
    public static func isView(anchor: Anchor.Name?, place: Place?) -> Bool {
        anchor != nil || place != nil
    }

    // How big a view asked `size` big is: as wide as asked between View.narrowest and View.widest, as high as asked
    // from View.lowest up, and never past View.margin from the stage's sides and the desktop's top and bottom.
    public static func sizeOf(_ bounds: Bounds, _ size: Size) -> Size {
        let wide = max(0, bounds.stage.width - 2 * View.margin)
        let high = max(0, bounds.desktop.height - 2 * View.margin)
        return Size(
            width: min(max(size.width.halfUp, View.narrowest), View.widest, wide),
            height: min(max(size.height.halfUp, View.lowest), high)
        )
    }

    // Where a view asked `size` big stands under `anchor`, a rect on the stage: its right edge in line with the
    // anchor's, View.margin under it and no higher than View.margin under the desktop's top, then moved as far as keeps
    // it View.margin inside the stage's sides and above the desktop's bottom.
    public static func placeOf(_ bounds: Bounds, _ anchor: Rect, _ size: Size) -> Rect {
        let margin = View.margin
        let size = sizeOf(bounds, size)
        let right = (anchor.x + anchor.width).halfUp
        let under = (anchor.y + anchor.height).halfUp + margin
        let lowest = bounds.desktop.y + bounds.desktop.height - margin - size.height
        return Rect(
            x: max(margin, min(right - size.width, bounds.stage.width - margin - size.width)),
            y: max(bounds.desktop.y + margin, min(under, lowest)),
            size: size
        )
    }

    // Where a view asked `size` big stands at `place`: View.margin under the desktop's top and View.margin inside the
    // stage's side the place keeps to, as big as sizeOf has it.
    public static func placedAt(_ bounds: Bounds, _ place: Place, _ size: Size) -> Rect {
        let margin = View.margin
        let size = sizeOf(bounds, size)
        let x = place.keepsLeft ? margin : max(margin, bounds.stage.width - margin - size.width)
        return Rect(x: x, y: bounds.desktop.y + margin, size: size)
    }

    // What stands by anchors and at places: `anchors` every anchor that stands, its rect on the stage, one of a window
    // whose content is there; `frames` each view that stands and its frame: one at a place (placedAt), and one whose
    // anchor stands and is given to its mod (placeOf). A view left out stands nowhere, its anchor gone or another
    // mod's; its own anchors stand once it does.
    public static func standingOf<ID>(
        _ bounds: Bounds,
        _ windows: [Window<ID>]
    ) -> (anchors: [Told<ID>], frames: [ID: Rect]) {
        let told = toldBy(windows)
        var contents: [ID: Rect] = [:]
        for window in windows where !isView(anchor: window.anchor, place: window.place) {
            contents[window.id] = window.content
        }
        var frames: [ID: Rect] = [:]
        for window in windows {
            guard let place = window.place else { continue }
            frames[window.id] = placedAt(bounds, place, window.size)
            contents[window.id] = frames[window.id]
        }
        let onStage = { (contents: [ID: Rect], anchor: Told<ID>) -> Told<ID>? in
            guard let content = contents[anchor.window] else { return nil }
            var anchor = anchor
            anchor.rect = Rect(x: content.x + anchor.rect.x, y: content.y + anchor.rect.y, size: anchor.rect.size)
            return anchor
        }
        var waiting = windows.filter { $0.anchor != nil && $0.place == nil }
        while true {
            let still = waiting.filter { window in
                guard let name = window.anchor, let anchor = find(told, name), anchor.mod == window.mod,
                    let standing = onStage(contents, anchor)
                else { return true }
                frames[window.id] = placeOf(bounds, standing.rect, window.size)
                contents[window.id] = frames[window.id]
                return false
            }
            if still.count == waiting.count { break }
            waiting = still
        }
        return (told.compactMap { onStage(contents, $0) }, frames)
    }

    // MARK: - Private
    private static func find<ID>(_ told: [Told<ID>], _ name: Anchor.Name) -> Told<ID>? {
        told.first { $0.owner == name.mod && $0.id == name.id }
    }
}
