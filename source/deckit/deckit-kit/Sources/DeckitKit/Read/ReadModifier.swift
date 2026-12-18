//
//  ReadModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// A view marked as a part a seat reads, with its role, name and state words: its number is kept as long as the view
// is, its frame is measured in the surface's coordinate space, and the parts its content marks are held in it.
struct ReadModifier: ViewModifier {
    // MARK: - Property
    let role: String
    let name: String
    let states: [String]
    @StateObject private var number: ReadNumber
    @Environment(\.readParent) private var parent
    @Environment(\.readFocused) private var focused
    @Environment(\.readClip) private var clip

    // MARK: - Initializer
    init(role: String, name: String, states: [String]) {
        self.role = role
        self.name = name
        self.states = states
        _number = StateObject(wrappedValue: ReadNumber(role: role))
    }

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .environment(\.readParent, number.value)
            .environment(\.readFocused, false)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: ReadParts.self,
                        value: [
                            ReadPart(
                                number: number.value,
                                role: role,
                                name: name,
                                states: states,
                                frame: proxy.frame(in: .named(SurfaceReading.space)),
                                parent: parent,
                                focused: focused,
                                clip: clip
                            )
                        ]
                    )
                }
            )
    }
}
