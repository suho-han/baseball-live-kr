import SwiftUI
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// A light in the team color that fades out from one corner.
struct TeamGlow: View {
    let teamID: String
    let corner: UnitPoint
    let strength: Double
    /// Reach of the light, as a share of the longer side.
    var reach: CGFloat = 0.8

    /// Eased falloff. Two or three stops would leave a visible ring where the slope changes.
    private static let falloff: [(location: CGFloat, share: Double)] = [
        (0, 1), (0.15, 0.86), (0.3, 0.66), (0.45, 0.45), (0.6, 0.26), (0.75, 0.12), (0.9, 0.03), (1, 0)
    ]

    var body: some View {
        let color = TeamColorResolver.glowColor(forTeamID: teamID)

        GeometryReader { proxy in
            RadialGradient(
                stops: Self.falloff.map { stop in
                    Gradient.Stop(color: color.opacity(strength * stop.share), location: stop.location)
                },
                center: corner,
                startRadius: 0,
                endRadius: max(proxy.size.width, proxy.size.height) * reach
            )
        }
    }
}

/// Featured game background: both team colors light a dark card from opposite corners.
struct TeamMatchupBackground: View {
    let awayTeamID: String
    let homeTeamID: String

    var body: some View {
        ZStack {
            KboColorToken.featuredGameBase

            TeamGlow(teamID: homeTeamID, corner: .bottomTrailing, strength: 0.85)
            TeamGlow(teamID: awayTeamID, corner: .topLeading, strength: 0.85)

            // Lit from above: a faint highlight on top, deeper toward the bottom.
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.07), location: 0),
                    .init(color: .white.opacity(0), location: 0.35)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0), location: 0.45),
                    .init(color: .black.opacity(0.30), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

/// Game detail page tint, faint enough for body text to sit on it.
struct TeamMatchupPageTint: View {
    let awayTeamID: String
    let homeTeamID: String

    var body: some View {
        ZStack {
            TeamGlow(teamID: homeTeamID, corner: .bottomTrailing, strength: 0.26)
            TeamGlow(teamID: awayTeamID, corner: .topLeading, strength: 0.26)
        }
    }
}
