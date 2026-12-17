//
//  DeckitTitleBar.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The bar along the top of a view, as `ui.titleBar` draws one in a window whose title bar is `unified`: `leading`
// before the title, `trailing` at the far end, at least 48 points tall. It is read as a `toolbar` named by its title.
public struct DeckitTitleBar<Leading: View, Trailing: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    private let title: String
    private let leading: Leading
    private let trailing: Trailing

    public var body: some View {
        HStack(spacing: 8) {
            leading
            DeckitText(title)
                .font(.system(size: DeckitToken.body.size, weight: .semibold))
                .foregroundStyle(look.token.text.color)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 48)
        .read(role: "toolbar", name: title)
    }

    // MARK: - Initializer
    public init(_ title: String, @ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.leading = leading()
        self.trailing = trailing()
    }
}

extension DeckitTitleBar where Leading == EmptyView {
    // MARK: - Initializer
    // A bar with nothing before its title.
    public init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.init(title, leading: { EmptyView() }, trailing: trailing)
    }
}
