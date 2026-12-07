//
//  LookTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import Deck
import DeckitWire
@testable import DeckitShell

// What the desktop wears: the kit's token in the theme's look, the person's fonts over it, then the root custom
// properties of each style for every page, in the order they are worn, the desktop told each new one.
@Suite("Look")
@MainActor
struct LookTests {
    // MARK: - Property
    private let machine = RecordingMachine()
    private let attach: Attach

    // MARK: - Initializer
    init() {
        attach = Attach(
            folders: RecordingMachine(),
            reveal: RecordingMachine(),
            floating: machine,
            keys: RecordingMachine(),
            stage: Stage()
        )
    }

    // MARK: - Test
    @Test("the fonts are worn over the token, and each style over the fonts and the styles before it")
    func layered() {
        // When
        let worn = Look.layered(
            dark: true,
            fonts: .object(["text": .string("Me\"nlo"), "size": .number(16)]),
            styles: [":root { --case-a: a; --case-order: a; }", ":root { --case-order: b; --deckit-text: red; }"]
        )

        // Then
        let token = Token.of(dark: true)
        #expect(
            worn["--deckit-background"] == token["--deckit-background"]
                && worn["--deckit-text-size"] == "16px"
                && worn["--deckit-text-font"] == "\"Me\\\"nlo\", \(token["--deckit-font"] ?? "")"
                && worn["--case-a"] == "a"
                && worn["--case-order"] == "b"
                && worn["--deckit-text"] == "red",
            "the fonts are worn over the token, and each style over the fonts and the styles before it"
        )
    }

    @Test("a style sets the custom properties of its top-level root rules alone")
    func rootProperties() {
        // When
        let sut = RootProperties("""
            @import url(a.css);
            /* :root { --gone: 0; } */
            :root { --a: 1; color: red; --b:  two words ; }
            .x { --c: 3; }
            @media (min-width: 1px) { :root { --d: 4; } }
            html, :root { --a: 5; }
            """)

        // Then
        #expect(
            sut.values == ["--a": "5", "--b": "two words"],
            "a style sets the custom properties of its top-level root rules alone"
        )
    }

    @Test("the desktop wears the look of a new appearance")
    func appearance() async {
        // When
        machine.turn(dark: true)
        let worn = await attach.worn()

        // Then
        #expect(
            worn.dark && worn.properties == Token.of(dark: true) && attach.desktop.properties == Token.of(dark: true),
            "the desktop wears the look of a new appearance"
        )
    }
}
