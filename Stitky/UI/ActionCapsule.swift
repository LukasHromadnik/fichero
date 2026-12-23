import SwiftUI

/// Look of the main buttons at the top right of the Print and Queue tabs.
struct ActionCapsule<Content: View>: View {
    enum Style { case primary, secondary, success, disabled }

    let style: Style
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 7) { content }
            .font(.headline)
            .lineLimit(1)
            .padding(.leading, 14).padding(.trailing, 18)
            .frame(minHeight: 44)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
    }

    private var foreground: Color {
        switch style {
        case .primary, .success: .white
        case .secondary: .accentColor
        case .disabled: .secondary
        }
    }

    private var background: Color {
        switch style {
        case .primary: .accentColor
        case .secondary: .accentColor.opacity(0.14)
        case .success: .green
        case .disabled: Color(.systemGray4)
        }
    }
}
