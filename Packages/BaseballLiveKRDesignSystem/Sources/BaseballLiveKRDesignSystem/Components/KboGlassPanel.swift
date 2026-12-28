import SwiftUI

public enum KboGlassPanelStyle: Sendable {
    case card
    case elevated
    case control
    case navigation
}

public struct KboGlassPanel<Content: View>: View {
    private let style: KboGlassPanelStyle
    private let cornerRadius: CGFloat
    private let content: Content

    public init(
        style: KboGlassPanelStyle = .card,
        cornerRadius: CGFloat = KboRadiusToken.large,
        @ViewBuilder content: () -> Content
    ) {
        self.style = style
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    public var body: some View {
        content
            .background(panelBackground)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(borderColor, lineWidth: 1)
            }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    @ViewBuilder
    private var panelBackground: some View {
        shape.fill(backgroundColor)
    }

    private var backgroundColor: Color {
        KboGlassToken.opaqueSurface(for: style)
    }

    private var borderColor: Color {
        switch style {
        case .card:
            return KboSurfaceToken.cardBorder
        case .elevated:
            return KboSurfaceToken.glassBorder.opacity(0.78)
        case .control:
            return KboSurfaceToken.glassBorder.opacity(0.62)
        case .navigation:
            return KboSurfaceToken.glassBorder.opacity(0.70)
        }
    }
}
