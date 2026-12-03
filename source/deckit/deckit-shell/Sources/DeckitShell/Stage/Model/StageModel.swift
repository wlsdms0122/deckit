//
//  StageModel.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What a stage lays, in what order, where and cut to what, and the page a press on it reaches, read from a list of
// layers and from no view, so for an order that is not the one shown too. Rects are on the stage, a page's input
// rects from the page's top left.
public enum StageModel {
    // A rect on the stage a page is cut to, its corners rounded by `cornerRadius`.
    public struct Clip: Hashable, Sendable {
        // MARK: - Property
        public var rect: Rect
        public var cornerRadius: Double

        // MARK: - Initializer
        public init(rect: Rect, cornerRadius: Double = 0) {
            self.rect = rect
            self.cornerRadius = cornerRadius
        }

        // MARK: - Public
        // Inside the rect and, past a corner's square, inside the circle that rounds it.
        public func contains(_ point: Point) -> Bool {
            guard rect.contains(point) else { return false }
            let radius = min(cornerRadius, rect.width / 2, rect.height / 2)
            guard radius > 0 else { return true }
            let cx = max(rect.x + radius, min(point.x, rect.x + rect.width - radius))
            let cy = max(rect.y + radius, min(point.y, rect.y + rect.height - radius))

            return (point.x - cx) * (point.x - cx) + (point.y - cy) * (point.y - cy) <= radius * radius
        }
    }

    // How a page is drawn scaled: what is at a point p on the stage drawn at p * by + (x, y).
    public struct Scale: Hashable, Sendable {
        // MARK: - Property
        public var by: Double
        public var x: Double
        public var y: Double

        // MARK: - Initializer
        public init(by: Double, x: Double, y: Double) {
            self.by = by
            self.x = x
            self.y = y
        }
    }

    // The glass a material shows, by the name a window's material has.
    public enum Material: String, CaseIterable, Sendable {
        case hud
        case window
        case sidebar
        case menu
        case popover
    }

    // A layer as it is asked to be laid, bottom to top: a page at its rect, drawn only inside its clip where it has
    // one, taking the pointer only inside its input rects where it has them, drawn at its opacity and scaled as its
    // scale has it; a page hidden, kept out of the window; or a material at a rect, its corners rounded, drawn at its
    // opacity, showing what the window shows under it, the layers before it included, and taking no press.
    public enum Layer<Page> {
        case page(Page, rect: Rect, clip: Clip? = nil, input: [Rect]? = nil, opacity: Double = 1, scale: Scale? = nil)
        case hidden(Page)
        case material(Material, rect: Rect, cornerRadius: Double = 0, opacity: Double = 1)
    }

    // A layer as it is laid: a page at its frame, cut to each of its clips, outermost first; a page hidden; or a
    // material. An opacity is between 0 and 1, and a scale is one that draws a page other than as laid.
    public enum Laid<Page> {
        case page(Page, frame: Rect, clips: [Clip], input: [Rect]?, opacity: Double, scale: Scale?)
        case hidden(Page)
        case material(Material, frame: Rect, cornerRadius: Double, opacity: Double)
    }

    // MARK: - Public
    // `layers` as they are laid, each page's web pages just over it (`webPagesIn(page)`, each frame in the page), cut
    // to the page's clip and its rect, taking no pointer where the page takes none and all of theirs where it takes
    // some. A page that `isClosed` is left out.
    public static func laid<Page>(
        _ layers: [Layer<Page>],
        webPagesIn: (Page) -> [(page: Page, frame: Rect)],
        isClosed: (Page) -> Bool
    ) -> [Laid<Page>] {
        layers.flatMap { layer -> [Laid<Page>] in
            switch layer {
            case let .material(material, rect, cornerRadius, opacity):
                return [.material(material, frame: rect, cornerRadius: cornerRadius, opacity: drawn(opacity))]

            case let .hidden(page):
                return isClosed(page) ? [] : [.hidden(page)]

            case let .page(page, rect, clip, input, opacity, scale):
                guard !isClosed(page) else { return [] }
                let clips = clip.map { [$0] } ?? []
                let opacity = drawn(opacity)
                let scale = scale.flatMap(drawn)
                let over = webPagesIn(page).map { web in
                    Laid.page(
                        web.page,
                        frame: Rect(x: rect.x + web.frame.x, y: rect.y + web.frame.y, size: web.frame.size),
                        clips: clips + [Clip(rect: rect)],
                        input: input?.isEmpty == true ? [] : nil,
                        opacity: opacity,
                        scale: scale
                    )
                }

                return [.page(page, frame: rect, clips: clips, input: input, opacity: opacity, scale: scale)] + over
            }
        }
    }

    // The page a press at `point` reaches, were `laid` what is laid: the topmost page with the point inside its
    // frame, inside every clip it is cut to and inside one of its input rects where it has them, and the point from
    // that page's top left; a material and a hidden page take none.
    public static func hit<Page>(_ laid: [Laid<Page>], at point: Point) -> (page: Page, at: Point)? {
        for layer in laid.reversed() {
            guard case let .page(page, frame, clips, input, _, _) = layer, frame.contains(point),
                clips.allSatisfy({ $0.contains(point) })
            else { continue }
            let at = Point(x: point.x - frame.x, y: point.y - frame.y)
            if let input, !input.contains(where: { $0.contains(at) }) { continue }

            return (page, at)
        }

        return nil
    }

    // MARK: - Private
    private static func drawn(_ opacity: Double) -> Double {
        min(1, max(0, opacity))
    }

    // None where it draws a page as laid or is no scale.
    private static func drawn(_ scale: Scale) -> Scale? {
        guard [scale.by, scale.x, scale.y].allSatisfy(\.isFinite), scale.by > 0 else { return nil }

        return scale == Scale(by: 1, x: 0, y: 0) ? nil : scale
    }
}

// Pages are the same where they are the same object.
extension StageModel.Laid: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case let (
            .page(a, aFrame, aClips, aInput, aOpacity, aScale),
            .page(b, bFrame, bClips, bInput, bOpacity, bScale)
        ) where a as AnyObject === b as AnyObject:
            return aFrame == bFrame && aClips == bClips && aInput == bInput && aOpacity == bOpacity && aScale == bScale

        case let (.hidden(a), .hidden(b)):
            return a as AnyObject === b as AnyObject

        case let (.material(a, aFrame, aRadius, aOpacity), .material(b, bFrame, bRadius, bOpacity)):
            return a == b && aFrame == bFrame && aRadius == bRadius && aOpacity == bOpacity

        default:
            return false
        }
    }
}
