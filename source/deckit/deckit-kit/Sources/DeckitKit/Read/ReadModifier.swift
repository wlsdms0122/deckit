//
//  ReadModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// A view marked as a part a seat reads, with its role, name and state words: its number is kept as long as the view
// is, its frame is measured in the surface's coordinate space, and the parts its content marks are held in it. A
// `text` part, read with no ref, takes a number below zero, so the parts with refs keep theirs in a row.
struct ReadModifier: ViewModifier {
    // MARK: - Property
    private static var last = 0
    private static var lastText = 0

    let role: String
    let name: String
    let states: [String]
    @State private var number: Int
    @Environment(\.readParent) private var parent
    @Environment(\.readFocused) private var focused

    // MARK: - Initializer
    init(role: String, name: String, states: [String]) {
        self.role = role
        self.name = name
        self.states = states
        _number = State(initialValue: Self.next(role))
    }

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .environment(\.readParent, number)
            .environment(\.readFocused, false)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: ReadParts.self,
                        value: [
                            ReadPart(
                                number: number,
                                role: role,
                                name: name,
                                states: states,
                                frame: proxy.frame(in: .named(SurfaceReading.space)),
                                parent: parent,
                                focused: focused
                            )
                        ]
                    )
                }
            )
    }

    // MARK: - Private
    private static func next(_ role: String) -> Int {
        guard role != SurfaceReading.text else {
            lastText -= 1
            return lastText
        }
        last += 1
        return last
    }
}
