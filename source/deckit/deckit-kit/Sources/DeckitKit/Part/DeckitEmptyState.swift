//
//  DeckitEmptyState.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// What a place shows with nothing in it, as `ui.emptyState` draws it: `icon`, `title`, `hint` and `actions`, what to
// do about it. Its words are read as text, as the page's are.
public struct DeckitEmptyState<Icon: View, Actions: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    private let title: String
    private let hint: String
    private let icon: Icon
    private let actions: Actions

    public var body: some View {
        let token = look.token
        VStack(spacing: 6) {
            icon.foregroundStyle(token.muted.color)
            DeckitText(title)
                .font(.system(size: DeckitToken.body.size, weight: .semibold))
                .foregroundStyle(token.text.color)
            DeckitText(hint)
                .font(DeckitToken.body.font)
                .foregroundStyle(token.muted.color)
            HStack(spacing: 8) { actions }
                .padding(.top, 6)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Initializer
    public init(
        title: String,
        hint: String = "",
        @ViewBuilder icon: () -> Icon,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.hint = hint
        self.icon = icon()
        self.actions = actions()
    }
}
