import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// Live game panel: a rendered ballpark with the game state drawn onto it,
/// the inning-by-inning board attached underneath, and the matchup below.
struct LiveBallparkView: View {
    let game: Game
    var extras: LiveBallparkExtras = .none

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            BallparkBlock(game: game, extras: extras) {
                LiveLinescoreBoard(game: game)
            }

            HStack(alignment: .top, spacing: 24) {
                LiveMatchupSection(game: game, extras: extras)
                    .frame(maxWidth: .infinity, alignment: .leading)
                LivePlaySection(game: game)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// The ballpark picture joined to a board, with the source credits right below. Every screen that shows
/// the picture uses this, so the credits cannot be left out.
struct BallparkBlock<Board: View>: View {
    let game: Game
    var extras: LiveBallparkExtras = .none
    @ViewBuilder let board: Board

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                LiveBallparkHero(game: game, extras: extras)
                board
            }
            .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.blockRadius, style: .continuous))

            BallparkCreditsLine(game: game)
        }
    }
}

/// Credits the licences require next to the artwork: the weather source when weather is shown, and
/// OpenStreetMap for parks whose surroundings were laid out from its data.
struct BallparkCreditsLine: View {
    let game: Game

    static let openStreetMapURL = URL(string: "https://www.openstreetmap.org/copyright")!

    /// Plain lead-in followed by the credit as an underlined link.
    private func link(_ lead: String, _ title: String, _ url: URL) -> AttributedString {
        var credit = AttributedString(title)
        credit.link = url
        credit.underlineStyle = .single
        return AttributedString(lead) + credit
    }

    var body: some View {
        let usesMapData = LiveBallparkArt.park(forVenue: game.venue, date: game.date)?.usesOpenStreetMap == true
        if game.weather != nil || usesMapData {
            HStack(spacing: 6) {
                if let weather = game.weather {
                    Text(link("날씨 ", weather.attribution.text, weather.attribution.url))
                }
                if game.weather != nil, usesMapData {
                    Text("·")
                }
                if usesMapData {
                    Text(link("구장 주변 지형 ", "© OpenStreetMap contributors", Self.openStreetMapURL))
                }
                Spacer(minLength: 0)
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(KboTheme.secondaryText)
            .tint(KboTheme.secondaryText)
        }
    }
}

// MARK: - Style

enum LiveBallparkStyle {
    static let blockRadius: CGFloat = KboRadiusToken.large
    static let tagRadius: CGFloat = 2
    /// Opaque board color shared by the score bug, the field tags, and the linescore.
    static let board = KboColorToken.broadcastBoard
    static let boardText = Color.white
    static let boardSecondaryText = Color.white.opacity(0.62)
    static let boardRule = Color.white.opacity(0.14)
    static let runner = KboColorToken.broadcastRunner

    static func condensed(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        .system(size: size, weight: weight).width(.condensed)
    }

    static func label(_ size: CGFloat = 10) -> Font {
        .system(size: size, weight: .semibold)
    }

    /// Team color for marks on the dark board. Near-black team colors would disappear there,
    /// so they fall back to an off-white mark.
    static func boardAccent(for team: Team?) -> Color {
        guard let team else { return boardSecondaryText }
        let color = TeamColorResolver.color(forTeamID: team.id)
        return relativeLuminance(of: color) < 0.03 ? Color.white.opacity(0.88) : color
    }

    /// Team color for marks on the adaptive page surface, where near-black needs the text color instead.
    static func pageAccent(for team: Team) -> Color {
        let color = TeamColorResolver.color(forTeamID: team.id)
        return relativeLuminance(of: color) < 0.03 ? KboTheme.primaryText : color
    }

    private static func relativeLuminance(of color: Color) -> Double {
        #if canImport(AppKit)
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return 1 }
        let components = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
        #elseif canImport(UIKit)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return 1 }
        let components = [red, green, blue]
        #else
        let components: [CGFloat] = [1, 1, 1]
        #endif
        let linear = components.map { value -> Double in
            let channel = Double(value)
            return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}

// MARK: - Situation text

enum LiveSituation {
    /// "1사 1,3루", "무사 만루", "2사 주자 없음".
    static func text(for game: Game) -> String? {
        guard game.status == .live else { return nil }
        let outs = game.count.map { outsText($0.outs) }
        let runners = game.bases.map(runnersText)
        let parts = [outs, runners].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    static func outsText(_ outs: Int) -> String {
        outs <= 0 ? "무사" : "\(outs)사"
    }

    static func runnersText(_ bases: BasesState) -> String {
        let occupied = [bases.first ? "1" : nil, bases.second ? "2" : nil, bases.third ? "3" : nil].compactMap { $0 }
        switch occupied.count {
        case 0:
            return "주자 없음"
        case 3:
            return "만루"
        default:
            return occupied.joined(separator: ",") + "루"
        }
    }

    /// The ball put in play by the most recent batter of the half-inning being played, if the
    /// play-by-play says where it went. Earlier half-innings are not replayed on the field.
    static func lastBattedBall(in game: Game) -> BattedBall? {
        guard
            let play = game.playLog?.plays.first(where: { $0.kind == .atBat }),
            play.inning == game.inning,
            play.contact == .batted,
            let ball = play.battedBall,
            ball.zone != nil, ball.kind != nil
        else { return nil }
        return ball
    }

    /// Fielder names that are safe to draw in the fielding team's color.
    ///
    /// The defense list is used only when it says which team it is and that team is the one in the
    /// field this half-inning. As a second check its pitcher must be the pitcher on the mound, and
    /// nobody in it may be the batter or a runner.
    static func fielderNames(in game: Game, overrides: [FieldPosition: String] = [:]) -> [FieldPosition: String] {
        func clean(_ value: String?) -> String? {
            guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), value.isEmpty == false else { return nil }
            return value
        }
        // Unknown team, or the team at bat: show no names rather than names in the wrong color.
        guard let teamId = game.defense?.teamId, teamId == fieldingTeam(in: game)?.id else {
            return overrides.compactMapValues(clean)
        }
        if let listed = clean(game.defense?.pitcher), let onMound = clean(game.current?.pitcher), listed != onMound {
            return overrides.compactMapValues(clean)
        }
        let offense = Set([
            clean(game.current?.batter), clean(game.runners?.first?.name),
            clean(game.runners?.second?.name), clean(game.runners?.third?.name)
        ].compactMap { $0 })
        var names: [FieldPosition: String] = [:]
        for position in FieldPosition.allCases {
            if let name = clean(overrides[position] ?? position.name(in: game.defense)), offense.contains(name) == false {
                names[position] = name
            }
        }
        return names
    }

    static func battingTeam(in game: Game) -> Team? {
        guard let inning = game.inning else { return nil }
        return inning.half == .top ? game.awayTeam : game.homeTeam
    }

    static func fieldingTeam(in game: Game) -> Team? {
        guard let inning = game.inning else { return nil }
        return inning.half == .top ? game.homeTeam : game.awayTeam
    }
}

// MARK: - Hero

struct LiveBallparkHero: View {
    let game: Game
    var extras: LiveBallparkExtras = .none

    var body: some View {
        Color.clear
            .aspectRatio(LiveBallparkAnchors.aspect, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let size = proxy.size
                    let scale = min(max(size.width / 760, 0.62), 1.15)

                    ZStack(alignment: .topLeading) {
                        BallparkArtwork(game: game, weather: extras.weather)
                            .frame(width: size.width, height: size.height)
                            .clipped()
                            // Weather often arrives a refresh after the game does; fade rather than jump.
                            .animation(.easeInOut(duration: 0.8), value: game.weather)
                            .animation(.easeInOut(duration: 0.8), value: extras.weather)

                        // Keeps the bug and tags legible over the brightest part of the turf.
                        LinearGradient(
                            colors: [Color.black.opacity(0.42), Color.black.opacity(0)],
                            startPoint: .top,
                            endPoint: .center
                        )

                        runnerRings(in: size)
                        if game.status == .live, let ball = LiveSituation.lastBattedBall(in: game) {
                            BattedBallOverlay(
                                ball: ball,
                                fence: LiveBallparkArt.park(forVenue: game.venue, date: game.date)?.fence,
                                scale: scale
                            )
                        }
                        fielderTags(in: size, scale: scale)
                        fieldTags(in: size, scale: scale)

                        LiveScoreBug(game: game)
                            .scaleEffect(scale, anchor: .topLeading)
                            .padding(12 * scale)

                        venueTag
                            .scaleEffect(scale, anchor: .topTrailing)
                            .padding(12 * scale)
                            .frame(maxWidth: .infinity, alignment: .topTrailing)
                    }
                }
            }
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilitySummary)
    }

    private var paints: (away: TeamPaint, home: TeamPaint) {
        TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
    }

    private var battingPaint: TeamPaint? {
        guard let inning = game.inning else { return nil }
        return inning.half == .top ? paints.away : paints.home
    }

    private var fieldingPaint: TeamPaint? {
        guard let inning = game.inning else { return nil }
        return inning.half == .top ? paints.home : paints.away
    }

    /// Fielders whose names are known, drawn small so the pitcher, batter, and runners stay on top.
    @ViewBuilder
    private func fielderTags(in size: CGSize, scale: CGFloat) -> some View {
        if game.status == .live, let paint = fieldingPaint {
            let names = LiveSituation.fielderNames(in: game, overrides: extras.fielders)
            ForEach(FieldPosition.allCases, id: \.self) { position in
                // A position the feed is not sure about has no name and is left off the field.
                if let name = names[position] {
                    let spot = position.spot
                    FieldTag(role: nil, name: name, paint: paint, scale: scale * 0.82, isCompact: true)
                        .position(LiveBallparkProjection.point(x: spot.x, y: spot.y, z: 2.4, in: size))
                }
            }
        }
    }

    @ViewBuilder
    private func runnerRings(in size: CGSize) -> some View {
        let bases = game.bases
        ForEach(LiveBallparkAnchors.Base.allCases, id: \.self) { base in
            if base.isOccupied(in: bases) {
                let ring = LiveBallparkAnchors.ring(for: base)
                let width = ring.size.width * size.width * 1.25
                let height = ring.size.height * size.height * 1.25

                ZStack {
                    Ellipse()
                        .fill(LiveBallparkStyle.runner.opacity(0.30))
                    Ellipse()
                        .strokeBorder(LiveBallparkStyle.runner, lineWidth: max(1.5, width * 0.07))
                }
                .frame(width: width, height: height)
                .shadow(color: LiveBallparkStyle.runner.opacity(0.9), radius: width * 0.28)
                .position(x: ring.center.x * size.width, y: ring.center.y * size.height)
            }
        }
    }

    @ViewBuilder
    private func fieldTags(in size: CGSize, scale: CGFloat) -> some View {
        let bases = game.bases
        ForEach(LiveBallparkAnchors.Base.allCases, id: \.self) { base in
            if base.isOccupied(in: bases) {
                let ring = LiveBallparkAnchors.ring(for: base)
                // The base label always shows; the runner's name joins it when the feed has one.
                FieldTag(
                    role: base.label,
                    name: trimmed(base.runner(in: game.runners)?.name),
                    paint: battingPaint ?? TeamPaint(fill: LiveBallparkStyle.board),
                    scale: scale,
                    marker: LiveBallparkStyle.runner
                )
                .position(
                    x: ring.center.x * size.width,
                    y: (ring.center.y - ring.size.height * 0.5) * size.height - 16 * scale
                )
            }
        }

        if game.status == .scheduled, let starter = trimmed(game.probablePitchers.home.name) {
            // The home starter takes the mound first.
            FieldTag(role: "선발", name: starter, paint: paints.home, scale: scale)
                .position(
                    x: LiveBallparkAnchors.pitcherHead.x * size.width,
                    y: LiveBallparkAnchors.pitcherHead.y * size.height - 18 * scale
                )
        }

        if game.status == .live, let pitcher = trimmed(game.current?.pitcher), let paint = fieldingPaint {
            FieldTag(role: "투수", name: pitcher, paint: paint, scale: scale)
                .position(
                    x: LiveBallparkAnchors.pitcherHead.x * size.width,
                    y: LiveBallparkAnchors.pitcherHead.y * size.height - 18 * scale
                )
        }

        if game.status == .live, let batter = trimmed(game.current?.batter), let paint = battingPaint {
            FieldTag(role: "타자", name: batter, paint: paint, scale: scale)
                .position(
                    x: LiveBallparkAnchors.home.x * size.width,
                    y: LiveBallparkAnchors.home.y * size.height + 26 * scale
                )
        }
    }

    private var venueTag: some View {
        HStack(spacing: 6) {
            Rectangle()
                .fill(statusMarkColor)
                .frame(width: 6, height: 6)
            Text(statusMarkText)
                .font(LiveBallparkStyle.label(10))
                .tracking(0.8)
            if let venue = game.venue {
                Text(venue)
                    .font(LiveBallparkStyle.label(10))
                    .foregroundStyle(LiveBallparkStyle.boardSecondaryText)
            }
        }
        .foregroundStyle(LiveBallparkStyle.boardText)
        .padding(.horizontal, 8)
        .frame(height: 22)
        .background(LiveBallparkStyle.board)
        .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.tagRadius))
    }

    private var statusMarkText: String {
        switch game.status {
        case .live: "LIVE"
        case .final: "FINAL"
        case .scheduled: "예정"
        case .delayed: "지연"
        case .cancelled: "취소"
        case .unknown: "확인중"
        }
    }

    private var statusMarkColor: Color {
        switch game.status {
        case .live: KboColorToken.broadcastLive
        case .delayed: KboColorToken.broadcastStrike
        case .scheduled: KboColorToken.broadcastBall
        case .final, .cancelled, .unknown: LiveBallparkStyle.boardSecondaryText
        }
    }

    private var accessibilitySummary: String {
        [
            GameProjectionFormatter.scoreLine(for: game),
            GameProjectionFormatter.inningText(for: game),
            LiveSituation.text(for: game)
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }

    private func trimmed(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), value.isEmpty == false else {
            return nil
        }
        return value
    }
}

/// A name on the field, filled with the player's team color.
private struct FieldTag: View {
    let role: String?
    let name: String?
    let paint: TeamPaint
    let scale: CGFloat
    /// Leading color bar, used to mark runners.
    var marker: Color?
    var isCompact = false

    var body: some View {
        HStack(spacing: 0) {
            if let marker {
                Rectangle()
                    .fill(marker)
                    .frame(width: 3)
            }

            HStack(spacing: 5) {
                if let role {
                    Text(role)
                        .font(.system(size: 10, weight: name == nil ? .bold : .medium))
                        .foregroundStyle(paint.text.opacity(name == nil ? 1 : 0.74))
                }
                if let name {
                    Text(name)
                        .font(.system(size: isCompact ? 11 : 12, weight: .bold))
                        .foregroundStyle(paint.text)
                }
            }
            .padding(.horizontal, isCompact ? 5 : 7)
        }
        .frame(height: isCompact ? 18 : 22)
        .background(paint.fill)
        .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.tagRadius))
        .overlay {
            // A hairline keeps dark team colors from sinking into the turf and stands. When the two
            // clubs' colors are close, the visitors' tags carry a border in their second color.
            RoundedRectangle(cornerRadius: LiveBallparkStyle.tagRadius)
                .strokeBorder(paint.accent ?? Color.white.opacity(0.55), lineWidth: paint.accent == nil ? 0.75 : 2)
        }
        .fixedSize()
        .scaleEffect(scale)
    }
}

// MARK: - Score bug

struct LiveScoreBug: View {
    let game: Game

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                teamCell(game.awayTeam, paint: paints.away, score: awayScore, isMarked: isMarked(.top), isDimmed: isDimmed(.top))
                rule
                teamCell(game.homeTeam, paint: paints.home, score: homeScore, isMarked: isMarked(.bottom), isDimmed: isDimmed(.bottom))
                rule
                inningCell
                if game.status == .live {
                    rule
                    countCell
                }
            }
            .frame(height: 46)
            .fixedSize()

            if let situation = secondLine {
                Rectangle()
                    .fill(LiveBallparkStyle.boardRule)
                    .frame(height: 1)
                Text(situation)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LiveBallparkStyle.boardText)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .frame(height: 24)
            }
        }
        .background(LiveBallparkStyle.board)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .fixedSize()
    }

    private var rule: some View {
        Rectangle()
            .fill(LiveBallparkStyle.boardRule)
            .frame(width: 1)
    }

    private var showsScore: Bool {
        game.status == .live || game.status == .final
    }

    private var awayScore: Int? { showsScore ? game.score.away : nil }
    private var homeScore: Int? { showsScore ? game.score.home : nil }

    /// Live: the side at bat. Final: the winner.
    private func isMarked(_ side: InningHalf) -> Bool {
        switch game.status {
        case .live:
            return game.inning?.half == side
        case .final:
            return side == .top ? game.score.away > game.score.home : game.score.home > game.score.away
        default:
            return false
        }
    }

    private func isDimmed(_ side: InningHalf) -> Bool {
        guard game.status == .final, game.score.away != game.score.home else { return false }
        return isMarked(side) == false
    }

    private var secondLine: String? {
        switch game.status {
        case .live:
            return LiveSituation.text(for: game)
        case .final:
            guard let decisions = game.pitcherDecisions else { return nil }
            let parts = [
                decisions.win.map { "승 \($0)" },
                decisions.loss.map { "패 \($0)" },
                decisions.save.map { "세 \($0)" }
            ].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: "  ")
        case .scheduled:
            guard let away = game.probablePitchers.away.name, let home = game.probablePitchers.home.name else { return nil }
            return "선발 \(away) vs \(home)"
        case .delayed, .cancelled, .unknown:
            return nil
        }
    }

    private var paints: (away: TeamPaint, home: TeamPaint) {
        TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
    }

    private func teamCell(_ team: Team, paint: TeamPaint, score: Int?, isMarked: Bool, isDimmed: Bool) -> some View {
        HStack(spacing: 0) {
            Text(team.name)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(paint.text)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
                .background(paint.fill)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(paint.accent ?? Color.clear)
                        .frame(width: 4)
                }

            if let score {
                Text("\(score)")
                    .font(LiveBallparkStyle.condensed(30, .heavy))
                    .monospacedDigit()
                    .foregroundStyle(isDimmed ? LiveBallparkStyle.boardSecondaryText : LiveBallparkStyle.boardText)
                    .fixedSize()
                    .frame(minWidth: 26, alignment: .trailing)
                    .padding(.leading, 12)
                    .padding(.trailing, 11)
            } else {
                Color.clear.frame(width: 11)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(isMarked ? LiveBallparkStyle.runner : Color.clear)
                .frame(height: 3)
        }
    }

    private var inningCell: some View {
        HStack(spacing: 4) {
            if game.status == .live, let inning = game.inning {
                Image(systemName: inning.half == .top ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(LiveBallparkStyle.runner)
                Text("\(inning.number)")
                    .font(LiveBallparkStyle.condensed(22, .bold))
                    .monospacedDigit()
                    .fixedSize()
                Text("회")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(LiveBallparkStyle.boardSecondaryText)
            } else {
                Text(GameProjectionFormatter.inningText(for: game) ?? "확인중")
                    .font(.system(size: 13, weight: .bold))
                    .fixedSize()
            }
        }
        .foregroundStyle(LiveBallparkStyle.boardText)
        .padding(.horizontal, 11)
    }

    private var countCell: some View {
        HStack(spacing: 10) {
            ZStack {
                miniBase(occupied: game.bases?.second == true).offset(y: -7)
                miniBase(occupied: game.bases?.third == true).offset(x: -9, y: 2)
                miniBase(occupied: game.bases?.first == true).offset(x: 9, y: 2)
            }
            .frame(width: 32, height: 28)
            .accessibilityHidden(true)

            if let count = game.count {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(count.balls)-\(count.strikes)")
                        .font(LiveBallparkStyle.condensed(17, .bold))
                        .monospacedDigit()
                        .foregroundStyle(LiveBallparkStyle.boardText)
                        .fixedSize()
                    HStack(spacing: 3) {
                        ForEach(0..<2, id: \.self) { index in
                            Circle()
                                .fill(index < count.outs ? KboColorToken.broadcastOut : LiveBallparkStyle.boardRule)
                                .frame(width: 6, height: 6)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 11)
    }

    private func miniBase(occupied: Bool) -> some View {
        Rectangle()
            .fill(occupied ? LiveBallparkStyle.runner : Color.white.opacity(0.18))
            .frame(width: 9, height: 9)
            .rotationEffect(.degrees(45))
    }
}

// MARK: - Linescore board

struct LiveLinescoreBoard: View {
    let game: Game

    private var innings: [Int] {
        let last = max(9, game.boxScore?.linescore.map(\.inning).max() ?? 0, game.inning?.number ?? 0)
        return Array(1...last)
    }

    var body: some View {
        VStack(spacing: 0) {
            row(
                label: nil,
                team: nil,
                cells: innings.map { "\($0)" },
                totals: ["R", "H", "E", "B"],
                isHeader: true,
                half: nil
            )
            Rectangle()
                .fill(LiveBallparkStyle.boardRule)
                .frame(height: 1)
            row(
                label: game.awayTeam.name,
                team: game.awayTeam,
                cells: innings.map { text(for: $0, keyPath: \.away) },
                totals: totals(game.boxScore?.away, runs: game.score.away),
                isHeader: false,
                half: .top
            )
            row(
                label: game.homeTeam.name,
                team: game.homeTeam,
                cells: innings.map { text(for: $0, keyPath: \.home) },
                totals: totals(game.boxScore?.home, runs: game.score.home),
                isHeader: false,
                half: .bottom
            )
        }
        .padding(.vertical, 6)
        .background(LiveBallparkStyle.board)
    }

    private func row(
        label: String?,
        team: Team?,
        cells: [String],
        totals: [String],
        isHeader: Bool,
        half: InningHalf?
    ) -> some View {
        HStack(spacing: 0) {
            Text(label ?? "")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(paint(for: team)?.text ?? LiveBallparkStyle.boardText)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(width: 64, height: isHeader ? 20 : 22, alignment: .leading)
                .background(paint(for: team)?.fill ?? Color.clear)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(paint(for: team)?.accent ?? Color.clear)
                        .frame(width: 4)
                }
                .padding(.leading, 12)
                .padding(.trailing, 12)

            ForEach(Array(cells.enumerated()), id: \.offset) { index, value in
                let inningNumber = innings[index]
                let isCurrentInning = game.status == .live && inningNumber == game.inning?.number
                let isAtBat = isCurrentInning && half != nil && half == game.inning?.half

                Text(isAtBat && value.isEmpty ? "·" : value)
                    .font(isHeader ? LiveBallparkStyle.label(10) : LiveBallparkStyle.condensed(15, .medium))
                    .monospacedDigit()
                    .foregroundStyle(cellColor(isHeader: isHeader, isCurrentInning: isCurrentInning, isAtBat: isAtBat))
                    .frame(maxWidth: .infinity)
                    .frame(height: isHeader ? 20 : 26)
                    .background(isCurrentInning ? Color.white.opacity(0.07) : Color.clear)
            }

            Rectangle()
                .fill(LiveBallparkStyle.boardRule)
                .frame(width: 1, height: isHeader ? 20 : 26)

            ForEach(Array(totals.enumerated()), id: \.offset) { index, value in
                Text(value)
                    .font(isHeader ? LiveBallparkStyle.label(10) : LiveBallparkStyle.condensed(15, index == 0 ? .heavy : .medium))
                    .monospacedDigit()
                    .foregroundStyle(
                        isHeader || index > 0 ? LiveBallparkStyle.boardSecondaryText : LiveBallparkStyle.boardText
                    )
                    .frame(width: 30)
            }
            .padding(.trailing, 0)
        }
        .padding(.trailing, 8)
    }

    private func paint(for team: Team?) -> TeamPaint? {
        guard let team else { return nil }
        let paints = TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
        return team.id == game.awayTeam.id ? paints.away : paints.home
    }

    private func cellColor(isHeader: Bool, isCurrentInning: Bool, isAtBat: Bool) -> Color {
        if isAtBat || (isHeader && isCurrentInning) {
            return LiveBallparkStyle.runner
        }
        return isHeader ? LiveBallparkStyle.boardSecondaryText : LiveBallparkStyle.boardText
    }

    private func text(for inning: Int, keyPath: KeyPath<InningScore, Int?>) -> String {
        guard let score = game.boxScore?.linescore.first(where: { $0.inning == inning }) else { return "" }
        return score[keyPath: keyPath].map(String.init) ?? ""
    }

    private func totals(_ box: TeamBoxScore?, runs: Int) -> [String] {
        [
            "\(runs)",
            box?.hits.map(String.init) ?? "-",
            box?.errors.map(String.init) ?? "-",
            box?.walks.map(String.init) ?? "-"
        ]
    }
}

// MARK: - Sections below the board

struct RuledHairline: View {
    var body: some View {
        Rectangle()
            .fill(KboColorToken.borderEmphasized.opacity(0.7))
            .frame(height: 1)
    }
}

struct RuledSectionHeader: View {
    let title: String
    /// Small trailing remark, such as where the text below comes from.
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle()
                .fill(KboTheme.primaryText)
                .frame(height: 2)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(KboTheme.primaryText)
                Spacer(minLength: 0)
                if let note {
                    Text(note)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(KboTheme.secondaryText)
                        .lineLimit(1)
                }
            }
        }
    }
}

enum AnalysisOriginNote {
    /// Label for text the backend generated from records. `nil` for text with no stated origin.
    static func text(for analysis: TeamAnalysis?) -> String? {
        guard let analysis, analysis.origin == .rule else { return nil }
        return analysis.basis.contains(.previousSeason) ? "기록 기반 자동 문구 · 지난해 기록 포함" : "기록 기반 자동 문구"
    }
}

private struct LiveMatchupSection: View {
    let game: Game
    var extras: LiveBallparkExtras = .none

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RuledSectionHeader(title: "현재 승부")

            playerRow(
                role: "투수",
                name: game.current?.pitcher,
                team: LiveSituation.fieldingTeam(in: game),
                lines: statLines(
                    GameProjectionFormatter.seasonLine(for: game.current?.pitcherSeason),
                    GameProjectionFormatter.rateLine(for: game.current?.pitcherSeason),
                    asOf: game.current?.pitcherSeason?.asOf
                ),
                note: nil
            )
            hairline
            playerRow(
                role: "타자",
                name: game.current?.batter,
                team: LiveSituation.battingTeam(in: game),
                lines: statLines(
                    GameProjectionFormatter.seasonLine(for: game.current?.batterSeason),
                    asOf: game.current?.batterSeason?.asOf
                ),
                note: game.current?.scoringPosition
            )
            hairline

            if let matchupLine = extras.matchupLine ?? GameProjectionFormatter.matchupLine(for: game.current?.matchup) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("상대")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(KboTheme.secondaryText)
                        .frame(width: 30, alignment: .leading)
                    Text(matchupLine)
                        .font(.system(size: 13, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(KboTheme.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 9)
                hairline
            }

            if let count = game.count {
                HStack(alignment: .center, spacing: 20) {
                    VStack(alignment: .leading, spacing: 7) {
                        lampRow("B", lit: count.balls, total: 3, color: KboColorToken.broadcastBall)
                        lampRow("S", lit: count.strikes, total: 2, color: KboColorToken.broadcastStrike)
                        lampRow("O", lit: count.outs, total: 2, color: KboColorToken.broadcastOut)
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(count.balls) - \(count.strikes)")
                            .font(LiveBallparkStyle.condensed(40, .heavy))
                            .monospacedDigit()
                            .foregroundStyle(KboTheme.primaryText)
                        Text("볼 - 스트라이크")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(KboTheme.secondaryText)
                    }
                }
                .padding(.vertical, 12)
            } else {
                Text("카운트 정보 없음")
                    .font(KboTypographyToken.body)
                    .foregroundStyle(KboTheme.secondaryText)
                    .padding(.vertical, 12)
            }
        }
    }

    private var hairline: some View {
        RuledHairline()
    }

    /// The season line, with the day it was collected appended when that is before the game.
    private func statLines(_ lines: String?..., asOf: String?) -> [String] {
        var shown = lines.compactMap { $0 }
        guard shown.isEmpty == false else { return [] }
        if let note = GameProjectionFormatter.staleStatNote(asOf: asOf, gameDate: game.date) {
            shown[shown.count - 1] += " · \(note)"
        }
        return shown
    }

    private func playerRow(role: String, name: String?, team: Team?, lines: [String], note: ScoringPositionNote?) -> some View {
        let paints = TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
        let paint = team.map { $0.id == game.awayTeam.id ? paints.away : paints.home }

        return HStack(alignment: .top, spacing: 10) {
            Text(role)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(KboTheme.secondaryText)
                .frame(width: 30, alignment: .leading)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 3) {
                Text(name ?? "-")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(KboTheme.primaryText)
                    .lineLimit(1)

                // Season line and recent form, when the feed provides them.
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(KboTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // With a runner in scoring position: the batter's average there, stressed only when
                // the backend says it differs enough from the season average.
                if let note, let text = GameProjectionFormatter.scoringPositionLine(for: note) {
                    HStack(spacing: 5) {
                        if let comparison = note.comparedToSeason {
                            Image(systemName: comparison == .higher ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                                .font(.system(size: 7, weight: .bold))
                        }
                        Text(text)
                            .font(.system(size: 12, weight: note.comparedToSeason == nil ? .medium : .bold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(
                        note.comparedToSeason == .higher ? KboColorToken.success
                            : (note.comparedToSeason == .lower ? KboColorToken.statusLive : KboTheme.secondaryText)
                    )
                }
            }

            Spacer(minLength: 0)

            if let team, let paint {
                Text(team.name)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(paint.text)
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .background(paint.fill)
                    .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.tagRadius))
                    .overlay {
                        RoundedRectangle(cornerRadius: LiveBallparkStyle.tagRadius)
                            .strokeBorder(paint.accent ?? KboColorToken.borderEmphasized.opacity(0.6), lineWidth: paint.accent == nil ? 0.75 : 2)
                    }
            }
        }
        .padding(.vertical, 10)
    }

    private func lampRow(_ label: String, lit: Int, total: Int, color: Color) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(LiveBallparkStyle.condensed(14, .heavy))
                .foregroundStyle(KboTheme.primaryText)
                .frame(width: 12, alignment: .leading)

            HStack(spacing: 5) {
                ForEach(0..<total, id: \.self) { index in
                    Circle()
                        .fill(index < lit ? color : KboColorToken.countLampOff)
                        .frame(width: 13, height: 13)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(lit)")
    }
}

private struct LivePlaySection: View {
    let game: Game

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let playLog = game.playLog, playLog.plays.isEmpty == false {
                PlayLogSection(game: game, playLog: playLog)
            } else {
                // No play-by-play from the backend: fall back to the single recent play line.
                RuledTextSection(
                    title: "최근 플레이",
                    text: GameProjectionFormatter.shortRecentPlay(game.recentPlay, limit: 220) ?? "아직 기록된 플레이가 없습니다."
                )
            }

            let points = game.analysis?.keyPoints ?? []
            if points.isEmpty == false {
                RuledListSection(
                    title: "체크 포인트",
                    items: points,
                    startsAtOne: true,
                    note: AnalysisOriginNote.text(for: game.analysis)
                )
            }
        }
    }
}

// MARK: - Artwork

/// Picks the rendered ballpark for a game's venue.
///
/// `ballparks.json` (written by `design/ballpark/render_parks.py`) lists which venue strings use
/// which image, so a new park needs only its config file and a render, not a code change.
@MainActor
enum LiveBallparkArt {
    static let genericKey = "generic"

    struct Manifest: Decodable {
        struct Park: Decodable {
            let key: String
            let venues: [String]
            /// Inclusive `yyyyMMdd` bounds, for a venue name that moves to a different park.
            var validFrom: String?
            var validUntil: String?
            /// "first" or "third": the side the home crowd sits on.
            var homeSide: String?
            /// Home side by home team id, for a park two clubs share.
            var homeSideByTeam: [String: String]?
            var hasDay: Bool?
            var hasLayers: Bool?
            var dome: Bool?
            /// True when the park's surroundings were laid out from OpenStreetMap data (credit required).
            var usesOpenStreetMap: Bool?
            /// `[angle, distance, wallHeight]` rows from the left pole to the right pole.
            var fence: [[Double]]?

            func covers(_ date: String?) -> Bool {
                guard let date else { return validFrom == nil && validUntil == nil }
                if let validFrom, date < validFrom { return false }
                if let validUntil, date > validUntil { return false }
                return true
            }
        }

        let parks: [Park]
    }

    private static let bundle: Bundle = {
        #if SWIFT_PACKAGE
        return Bundle.module
        #else
        return Bundle.main
        #endif
    }()

    static let manifest: Manifest = {
        guard
            let url = bundle.url(forResource: "ballparks", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let manifest = try? JSONDecoder().decode(Manifest.self, from: data)
        else {
            return Manifest(parks: [])
        }
        return manifest
    }()

    private static var cache: [String: Image] = [:]

    /// The park key for a venue string, or the generic park when the venue has no park of its own.
    static func parkKey(forVenue venue: String?, date: String? = nil, in manifest: Manifest = manifest) -> String {
        guard let venue = venue?.trimmingCharacters(in: .whitespacesAndNewlines), venue.isEmpty == false else {
            return genericKey
        }
        let parks = manifest.parks.filter { $0.covers(date) }
        let match = parks.first { $0.venues.contains(venue) }
            ?? parks.first { park in park.venues.contains { venue.contains($0) } }
        return match?.key ?? genericKey
    }

    static func park(forVenue venue: String?, date: String? = nil) -> Manifest.Park? {
        let key = parkKey(forVenue: venue, date: date)
        return manifest.parks.first { $0.key == key }
    }

    static func image(forVenue venue: String?, date: String? = nil) -> Image? {
        layer(parkKey(forVenue: venue, date: date), "") ?? layer(genericKey, "")
    }

    /// One image of a park: `""` for the night render, or a suffix such as `"-day"`, `"-ground"`,
    /// `"-seats-first"`. `nil` when that file was not rendered for the park.
    static func layer(_ key: String, _ suffix: String) -> Image? {
        let name = "ballpark-\(key)\(suffix)"
        if let cached = cache[name] {
            return cached
        }
        guard missing.contains(name) == false else { return nil }
        guard let url = bundle.url(forResource: name, withExtension: "heic") else {
            missing.insert(name)
            return nil
        }
        #if canImport(AppKit)
        let image = NSImage(contentsOf: url).map { Image(nsImage: $0) }
        #elseif canImport(UIKit)
        let image = UIImage(contentsOfFile: url.path).map { Image(uiImage: $0) }
        #else
        let image: Image? = nil
        #endif
        cache[name] = image
        return image
    }

    private static var missing: Set<String> = []
}
