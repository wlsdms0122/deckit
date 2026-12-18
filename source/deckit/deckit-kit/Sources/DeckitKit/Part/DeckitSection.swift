//
//  DeckitSection.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A section, as `ui.section` draws one: its title over a well, a rounded card holding `content`. It is read as a
// `group` named by `title`, the title read as text.
public struct DeckitSection<Content: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    private let title: String
    private let content: Content

    public var body: some View {
        let token = look.token
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(title)
                .fontWeight(.semibold)
                .padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius * 2).fill(token.hover.color))
        }
        .read(role: "group", name: title)
    }

    // MARK: - Initializer
    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
}
