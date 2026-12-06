//
//  Fonts.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Deck
import DeckitWire
import DeckitSystem

// The person's fonts, kept in the shell's state, which a mod with deckit.fonts sets whole (`set`): `text`, the name of
// a face, and `size`, a whole size in px, each left out for the default. Fonts that are not ones are refused at call,
// INVALID_ARGUMENT, and a change is worn only once kept.
@MainActor
final class Fonts {
    // MARK: - Property
    static let kept = "fonts"
    static let sizes = 11.0...22.0

    // `onChange()` hears each change of the fonts.
    var onChange: () -> Void = {}
    // The fonts now: those kept, read once the shell's state is read.
    var now: JSONValue {
        if fonts == nil, state.isRead { fonts = Self.keptOf(state.read(Self.kept) ?? .object([:])) }
        return fonts ?? .object([:])
    }

    private let state: KeptState
    private var fonts: JSONValue?
    private var keeping: Task<Void, Never>? // the change being kept, which the next one waits for

    // MARK: - Initializer
    init(state: KeptState) {
        self.state = state
    }

    // MARK: - Public
    func bind(_ channels: LayerChannels) throws {
        try channels.answer(Channels.ShellFonts.installed) { _, _ in
            let manager = NSFontManager.shared
            let fixed = Set(
                (manager.availableFontNames(with: .fixedPitchFontMask) ?? []).compactMap { name in
                    NSFont(name: name, size: 0)?.familyName
                }
            )
            let families = manager.availableFontFamilies

            return .object([
                "families": .array(families.map(JSONValue.string)),
                "monospaced": .array(families.filter(fixed.contains).map(JSONValue.string))
            ])
        }
        try channels.answer(Channels.ShellFonts.set) { [weak self] payload, _ in
            guard let self else { throw CallError("the shell has ended") }
            let next = Self.fontsOf(payload)
            if let problem = Self.problemOf(next) {
                throw CallError("fonts.set: \(problem)", kind: "INVALID_ARGUMENT", stage: "call")
            }
            let before = keeping
            let kept = Task { [weak self] in
                await before?.value
                return try await self?.keep(next) ?? .object(next)
            }
            keeping = Task { _ = try? await kept.value }
            return try await kept.value
        }
    }

    // Why `fonts` are not fonts, or nil.
    static func problemOf(_ fonts: [JSONName: JSONValue]) -> String? {
        if let text = fonts["text"] {
            guard let text = text.string, (1...256).contains(text.unicodeScalars.count),
                !text.unicodeScalars.contains(where: { scalar in scalar.properties.generalCategory == .control })
            else { return "takes the name of a face for text" }
        }
        if let size = fonts["size"] {
            guard let size = size.finite, size.rounded() == size, sizes.contains(size) else {
                return "takes a whole size from 11 to 22"
            }
        }
        return nil
    }

    // The fonts as they were kept: a member that is not one is left out, the default.
    static func keptOf(_ value: JSONValue) -> JSONValue {
        guard case let .object(kept) = value else { return .object([:]) }
        return .object(fontsOf(kept).filter { key, value in problemOf([key: value]) == nil })
    }

    // MARK: - Private
    // The fonts of what is given: its text and its size, any other key left unread.
    private static func fontsOf(_ given: [JSONName: JSONValue]) -> [JSONName: JSONValue] {
        given.filter { key, _ in key == "text" || key == "size" }
    }

    private func keep(_ next: [JSONName: JSONValue]) async throws -> JSONValue {
        let value = JSONValue.object(next)
        guard value != now else { return value }
        try await state.write(Self.kept, value)
        fonts = value
        onChange()
        return value
    }
}
