import SwiftUI

public struct TeamBadgeView: View {
    public enum Emphasis: Sendable {
        case normal
        case highlighted
    }

    private let shortName: String
    private let teamID: String?
    private let accentColor: Color
    private let emphasis: Emphasis
    private let fixedWidth: CGFloat?
    private let logoSize: CGFloat
    private let nameWidth: CGFloat?
    private let foregroundColor: Color?
    @Environment(\.kboFontScale) private var fontScale

    public init(
        shortName: String,
        fullName: String? = nil,
        accentColor: Color,
        emphasis: Emphasis = .normal,
        fixedWidth: CGFloat? = nil,
        logoSize: CGFloat = 20,
        nameWidth: CGFloat? = nil,
        foregroundColor: Color? = nil
    ) {
        self.shortName = shortName
        self.teamID = fullName
        self.accentColor = accentColor
        self.emphasis = emphasis
        self.fixedWidth = fixedWidth
        self.logoSize = logoSize
        self.nameWidth = nameWidth
        self.foregroundColor = foregroundColor
    }

    public var body: some View {
        HStack(spacing: KboSpacingToken.small) {
            teamLogoView

            Text(shortName)
                .font(KboTypographyToken.headline(scaledBy: fontScale))
                .foregroundStyle(teamNameColor)
                .frame(width: nameWidth, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.horizontal, KboSpacingToken.small)
        .padding(.vertical, KboSpacingToken.xSmall + 2)
        .frame(width: fixedWidth, alignment: fixedWidth == nil ? .leading : .center)
        .background(badgeBackground)
        .clipShape(RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous)
                .stroke(borderColor, lineWidth: borderWidth)
            // A caller-set text color means the badge sits on dark artwork in both appearances.
            RoundedRectangle(cornerRadius: KboRadiusToken.medium, style: .continuous)
                .stroke(foregroundColor?.opacity(0.30) ?? KboColorToken.teamBorderLift, lineWidth: borderWidth)
        }
    }

    private var teamNameColor: Color {
        if let foregroundColor {
            return foregroundColor
        }

        guard let teamID, TeamColorResolver.usesLightForeground(forTeamID: teamID) else {
            // A bright team color is hard to read on its own tint, so pull it toward the text color.
            return accentColor.mix(with: KboColorToken.textPrimary, by: 0.45)
        }

        return KboColorToken.textPrimary
    }

    private var badgeBackground: Color {
        switch emphasis {
        case .normal:
            return accentColor.opacity(0.18)
        case .highlighted:
            return accentColor.opacity(0.30)
        }
    }

    private var borderWidth: CGFloat {
        emphasis == .highlighted ? 1.5 : 1
    }

    private var borderColor: Color {
        switch emphasis {
        case .normal:
            return accentColor.opacity(0.36)
        case .highlighted:
            return accentColor.opacity(0.58)
        }
    }

    @ViewBuilder
    private var teamLogoView: some View {
        TeamLogoTokenView(teamID: teamID, fallbackName: shortName)
        .frame(width: logoSize, height: logoSize)
    }
}

public struct TeamLogoTokenView: View {
    private let teamID: String?
    private let fallbackName: String
    private let cornerRadius: CGFloat?
    private let borderWidth: CGFloat
    @Environment(\.kboFontScale) private var fontScale

    public init(
        teamID: String?,
        fallbackName: String = "",
        cornerRadius: CGFloat? = nil,
        borderWidth: CGFloat = 1
    ) {
        self.teamID = teamID
        self.fallbackName = fallbackName
        self.cornerRadius = cornerRadius
        self.borderWidth = borderWidth
    }

    public var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            // Scales with the token like an app icon, so small tokens don't turn into circles.
            let tokenRadius = cornerRadius ?? side * 0.22
            let style = TeamColorResolver.logoTokenStyle(forTeamID: teamID, fallbackName: fallbackName)

            ZStack {
                RoundedRectangle(cornerRadius: tokenRadius, style: .continuous)
                    .fill(style.background)

                tokenGlyph(style: style, side: side)
                    .frame(width: side * 0.72, height: side * 0.72)
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
            .overlay {
                RoundedRectangle(cornerRadius: tokenRadius, style: .continuous)
                    .stroke(style.fill.opacity(0.72), lineWidth: borderWidth)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private func tokenGlyph(style: TeamColorResolver.LogoTokenStyle, side: CGFloat) -> some View {
        outlinedText(style: style, side: side)
    }

    private func outlinedText(style: TeamColorResolver.LogoTokenStyle, side: CGFloat) -> some View {
        Text(style.letter)
            .font(KboTypographyToken.system(size: max(11, side * 0.62), weight: .black, scaledBy: fontScale))
            .foregroundStyle(style.fill)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .shadow(color: style.background.opacity(0.95), radius: 0, x: 1, y: 0)
            .shadow(color: style.background.opacity(0.95), radius: 0, x: -1, y: 0)
            .shadow(color: style.background.opacity(0.95), radius: 0, x: 0, y: 1)
            .shadow(color: style.background.opacity(0.95), radius: 0, x: 0, y: -1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
