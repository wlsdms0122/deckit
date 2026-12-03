//
//  ActivationTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Testing
@testable import DeckitShell

// Which mods may activate for a seat, from cli/test/desktop.js: each test plays one of its scenarios, each `#expect`
// one of its checks on the same inputs, named as it.
@Suite("Activation")
struct ActivationTests {
    @Test("which mods may activate for a seat, and which ask for its attention")
    func activation() {
        // Given
        var activation = Activation<String, String>()
        activation.addSeat("me")
        activation.addSeat("you")

        // When, then
        #expect(
            !activation.mayActivate("me", "a") && !activation.mayActivate("me", nil),
            "a seat with no key window and no input hands activation to no mod"
        )
        activation.input("me", "a")
        activation.request(from: "a", to: "b")
        activation.request(from: "b", to: "c")
        activation.request(from: "x", to: "y")
        #expect(
            ["a", "b", "c"].allSatisfy { activation.mayActivate("me", $0) } && !activation.mayActivate("me", "y")
                && !activation.mayActivate("you", "b"),
            "the mod a seat's input reaches may activate for it, and each mod one that may asks, along the chain"
        )
        activation.setActive("me", "c")
        activation.input("me", "d")
        #expect(
            activation.mayActivate("me", "d") && activation.mayActivate("me", "c") && !activation.mayActivate("me", "a")
                && !activation.mayActivate("me", "b"),
            "the seat's next input ends what it handed: the mod it reaches and its active mod may activate"
        )
        activation.setActive("me", "d")
        activation.setActive("me", nil)
        activation.setActive("me", "c")
        #expect(
            activation.frontsOf("me") == ["c", "d"] && activation.frontsOf("you").isEmpty,
            Comment(
                rawValue: "the mods that were a seat's active mod are answered each once, the latest first, and none "
                    + "of another seat's"
            )
        )
        activation.requestAttention("me", "e")
        activation.requestAttention("me", "f")
        activation.requestAttention("you", "e")
        activation.setActive("me", "f")
        #expect(
            activation.attentionOf("me") == ["e"] && activation.attentionOf("you") == ["e"],
            "a mod asks for attention until it is the active mod"
        )
        activation.cancelAttention("e")
        #expect(
            activation.attentionOf("me").isEmpty && activation.attentionOf("you").isEmpty,
            "a mod with no window open asks no seat for attention"
        )
    }

    @Test("the one seat a mod acts for as it activates")
    func causes() {
        // Given
        var causes = Activation<String, String>()
        for seat in ["me", "you"] { causes.addSeat(seat) }

        // When, then
        let unasked = causes.causeOf("view")
        causes.input("me", "band")
        causes.input("you", "band")
        causes.request(from: "band", to: "view")
        let last = causes.causeOf("view")
        causes.input("me", "band")
        causes.request(from: "band", to: "registry")
        causes.request(from: "registry", to: "view")
        let handedOn = (causes.causeOf("view"), causes.mayActivate("you", "view"))
        #expect(
            unasked == nil && last == "you" && handedOn == ("me", true),
            Comment(
                rawValue: "a mod acts for one seat of those it may activate for, the one whose input reached it last, "
                    + "itself or handed on, and for none where it may activate for none"
            )
        )
        causes.setActive("you", "view")
        causes.input("you", nil)
        let active = (causes.causeOf("view"), causes.mayActivate("you", "band"))
        causes.input("me", "other")
        let left = causes.causeOf("view")
        causes.setActive("you", nil)
        #expect(
            active == ("me", false) && left == "you" && causes.causeOf("view") == nil,
            Comment(
                rawValue: "the seat a mod acts for is the later of one whose input was handed on to it and one it is "
                    + "the active mod of, and a seat's input elsewhere ends what it handed"
            )
        )
    }
}
