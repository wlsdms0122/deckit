//
//  Read+Picture.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem

extension Read {
    // MARK: - Property
    // How many pixels a point a picture is made at, at most.
    private static let scaleMost = 4.0

    // MARK: - Public
    // A picture for `seat`: of the desktop in its order, of the window `window` alone, of what `ref` names in its
    // window, or of `rect` of the desktop, `scale` pixels a point. Answers `{ png, width, height, at }`: the PNG in
    // base64, its size in pixels and the desktop's point its top left is at. More than one thing named and a scale
    // past `scaleMost` are refused INVALID_ARGUMENT.
    func picture(_ seat: String, _ query: [JSONName: JSONValue]) async throws -> JSONValue {
        let window = Self.given(query["window"])
        let ref = Self.given(query["ref"])
        let rect = Self.given(query["rect"])
        let scale = Self.given(query["scale"]).map { $0.finite ?? 0 } ?? 1
        guard [window, ref, rect].compactMap({ $0 }).count <= 1, scale > 0, scale <= Self.scaleMost else {
            throw Self.refusal("INVALID_ARGUMENT", "a picture is of one thing, at up to \(Int(Self.scaleMost)) "
                + "pixels a point")
        }
        var layers = desktop.layers(of: seat)
        var of = Rect(x: 0, y: 0, size: desktop.sizeRead)
        if let window {
            let id = try Self.idOf(window)
            let fact = desktop.windowRead(id, for: seat) ?? desktop.panelsRead(seat).first { $0.id == id }
            guard let fact else { throw Self.refusal("NOT_FOUND", "no window \(id) is open") }
            (of, layers) = (fact.frame, desktop.layers(ofWindow: id))
        } else if let ref {
            let place = try await placeOf(seat, ref.string ?? "", scrolls: false)
            of = place.rect
            if let id = place.window { layers = desktop.layers(ofWindow: id) }
        } else if let rect {
            let sides = [rect["x"], rect["y"], rect["width"], rect["height"]].map { $0?.finite }
            guard let given = Self.rectOf(rect), !sides.contains(nil), given.width > 0, given.height > 0 else {
                throw Self.refusal("INVALID_ARGUMENT", "a rect is x, y, width and height, with room in it")
            }
            of = given
        }
        let png = try await desktop.stage.capture(layers, rect: of, scale: scale)
        return .object([
            "png": .string(png.base64EncodedString()),
            "width": .number(Double(Self.side(png, at: 16))),
            "height": .number(Double(Self.side(png, at: 20))),
            "at": .object(["x": .number(of.x), "y": .number(of.y)])
        ])
    }

    // MARK: - Private
    // The big-endian count at `at` of a PNG's header: its width at 16, its height at 20.
    private static func side(_ png: Data, at: Int) -> UInt32 {
        guard png.count >= at + 4 else { return 0 }
        return png.dropFirst(at).prefix(4).reduce(0) { side, byte in side << 8 | UInt32(byte) }
    }
}
