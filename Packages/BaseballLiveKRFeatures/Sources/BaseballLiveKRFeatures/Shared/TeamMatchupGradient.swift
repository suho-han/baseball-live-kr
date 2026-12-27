import SwiftUI
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

enum TeamMatchupGradient {
    static func background(awayTeamID: String, homeTeamID: String) -> LinearGradient {
        LinearGradient(
            colors: colors(awayTeamID: awayTeamID, homeTeamID: homeTeamID),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Even layer that keeps white text readable without turning the team colors gray.
    static let readabilityScrim = Color.black.opacity(0.28)

    static func pageTint(awayTeamID: String, homeTeamID: String) -> LinearGradient {
        let awayColor = TeamColorResolver.color(forTeamID: awayTeamID)
        let homeColor = TeamColorResolver.color(forTeamID: homeTeamID)

        return LinearGradient(
            colors: [
                awayColor.opacity(0.18),
                awayColor.opacity(0.07),
                Color.clear,
                homeColor.opacity(0.07),
                homeColor.opacity(0.18)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private static func colors(awayTeamID: String, homeTeamID: String) -> [Color] {
        let awayColor = TeamColorResolver.color(forTeamID: awayTeamID)
        let homeColor = TeamColorResolver.color(forTeamID: homeTeamID)

        return [
            awayColor.opacity(0.52),
            awayColor.opacity(0.20),
            homeColor.opacity(0.20),
            homeColor.opacity(0.52)
        ]
    }
}
