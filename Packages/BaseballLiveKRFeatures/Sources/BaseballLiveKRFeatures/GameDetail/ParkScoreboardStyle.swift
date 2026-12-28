import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// How one ballpark's scoreboard is laid out and colored, following photos of the real board.
struct ParkScoreboardStyle: Equatable {
    /// What a side column holds.
    enum Side: Equatable {
        case awayLineup
        case homeLineup
        /// The team's batting order while it bats, its fielders while it is in the field.
        case awayBattingOrField
        case homeBattingOrField
        case field
    }

    enum LinescorePlace: Equatable {
        case top
        case bottom
    }

    /// Ball, strike and out display.
    enum CountDisplay: Equatable {
        case lamps
        /// Large colored digits.
        case digits
        /// Digits on solid tiles in the count colors.
        case tiles
        /// Black digits on white tiles.
        case whiteTiles
    }

    enum CountPlace: Equatable {
        /// Beside the linescore.
        case linescore
        case center
        /// A narrow strip between the left column and the middle.
        case strip
    }

    enum Center: Equatable {
        case batterOverPitcher
        case pitcherOverBatter
        case sideBySide
        /// The batter's season as a table, next to the pitcher.
        case statTable
    }

    /// How the board standing in the ballpark picture is composed.
    enum Screen: Equatable {
        /// A portrait with the record beside it, over a line for the other player.
        case standard
        /// 잠실: the visitors' player in a small panel, the home player large beside it.
        case versus
        /// 청주: a portrait next to the record and the field.
        case fieldBeside
        /// 대전: a large portrait, the next batters, the field, and at-bat diamonds.
        case poster
        /// 문학: one very wide record panel with a portrait at its end.
        case widePanel
        /// 광주: the batter's record as a grid, no portrait.
        case recordGrid
    }

    let palette: KboScoreboardPalette
    var linescore: LinescorePlace = .bottom
    var left: Side = .awayLineup
    var right: Side = .homeLineup
    var count: CountDisplay = .lamps
    var countPlace: CountPlace = .center
    var center: Center = .batterOverPitcher
    /// Both lineups sit under a short linescore and the batter's record fills the right third.
    var hasRecordPanel = false
    var screen: Screen = .standard
    /// The screen shows the home club's batter or pitcher large. Otherwise it is always the batter.
    var featuresHomePlayer = true

    @MainActor
    static func style(for game: Game) -> ParkScoreboardStyle {
        style(parkKey: LiveBallparkArt.parkKey(forVenue: game.venue, date: game.date), homeTeamID: game.homeTeam.id)
    }

    static func style(parkKey: String, homeTeamID: String) -> ParkScoreboardStyle {
        switch parkKey {
        case "jamsil", "jamsilmain":
            // The two clubs that share 잠실 run the board in their own colors and layouts.
            return homeTeamID == "LG"
                ? ParkScoreboardStyle(palette: .jamsilLG, linescore: .top, count: .lamps, countPlace: .linescore, screen: .versus)
                : ParkScoreboardStyle(palette: .jamsilOB, count: .digits, countPlace: .linescore, center: .sideBySide, screen: .versus)
        case "gocheok":
            return ParkScoreboardStyle(palette: .gocheok, left: .awayBattingOrField, right: .homeBattingOrField, count: .tiles)
        case "incheon":
            return ParkScoreboardStyle(
                palette: .incheon, left: .awayBattingOrField, right: .homeBattingOrField, count: .digits, countPlace: .linescore,
                screen: .widePanel
            )
        case "suwon":
            return ParkScoreboardStyle(
                palette: .suwon, left: .awayBattingOrField, right: .homeBattingOrField, count: .whiteTiles, countPlace: .linescore
            )
        case "daejeon":
            return ParkScoreboardStyle(
                palette: .daejeon, left: .awayBattingOrField, right: .homeBattingOrField, count: .digits, countPlace: .linescore, center: .pitcherOverBatter,
                screen: .poster
            )
        case "daegu":
            return ParkScoreboardStyle(
                palette: .daegu, linescore: .top, left: .homeLineup, right: .awayLineup, count: .lamps, countPlace: .linescore, center: .pitcherOverBatter
            )
        case "gwangju":
            return ParkScoreboardStyle(
                palette: .gwangju, linescore: .top, left: .homeLineup, right: .awayLineup, count: .lamps, countPlace: .strip, center: .statTable,
                screen: .recordGrid
            )
        case "changwon":
            return ParkScoreboardStyle(
                palette: .changwon, left: .awayBattingOrField, right: .homeBattingOrField, count: .digits, countPlace: .linescore
            )
        case "sajik":
            return ParkScoreboardStyle(palette: .sajik, count: .lamps, center: .sideBySide, featuresHomePlayer: false)
        case "pohang":
            return ParkScoreboardStyle(palette: .pohang, linescore: .top, count: .lamps, countPlace: .strip, center: .statTable, hasRecordPanel: true)
        case "ulsan":
            return ParkScoreboardStyle(palette: .ulsan, count: .lamps, countPlace: .linescore, center: .batterOverPitcher, featuresHomePlayer: false)
        case "cheongju":
            return ParkScoreboardStyle(palette: .cheongju, count: .digits, countPlace: .linescore, screen: .fieldBeside)
        default:
            return ParkScoreboardStyle(palette: .neutral)
        }
    }

    func font(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        LiveBallparkStyle.condensed(size, weight)
    }
}
