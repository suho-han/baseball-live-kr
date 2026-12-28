import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// The scoreboard under the live ballpark picture, laid out like the one at the park being played in.
///
/// Narrow windows drop the side columns. A column without its data gives way to one that has it, or
/// is left out, so an older server still gets a complete board.
struct ParkScoreboard: View {
    let game: Game

    static let wideWidth: CGFloat = 680

    var body: some View {
        let board = ParkScoreboardContent(game: game, style: .style(for: game))
        ViewThatFits(in: .horizontal) {
            board.wide
                .frame(minWidth: Self.wideWidth, idealWidth: Self.wideWidth, maxWidth: .infinity)
            board.compact
                .frame(maxWidth: .infinity)
        }
    }
}

/// Which data fills a side column.
enum ParkScoreboardColumn: Equatable {
    case lineup(Team, TeamLineup)
    case field(Team, [FieldPosition: String])

    static func resolve(_ side: ParkScoreboardStyle.Side, in game: Game) -> ParkScoreboardColumn? {
        func lineup(_ team: Team?) -> ParkScoreboardColumn? {
            guard let team else { return nil }
            return (team.id == game.awayTeam.id ? game.lineups?.away : game.lineups?.home).map { .lineup(team, $0) }
        }
        func field() -> ParkScoreboardColumn? {
            let names = LiveSituation.fielderNames(in: game)
            guard let team = LiveSituation.fieldingTeam(in: game), names.isEmpty == false else { return nil }
            return .field(team, names)
        }
        func battingOrField(_ team: Team) -> ParkScoreboardColumn? {
            LiveSituation.fieldingTeam(in: game)?.id == team.id ? field() ?? lineup(team) : lineup(team)
        }

        switch side {
        case .awayLineup: return lineup(game.awayTeam)
        case .homeLineup: return lineup(game.homeTeam)
        case .awayBattingOrField: return battingOrField(game.awayTeam)
        case .homeBattingOrField: return battingOrField(game.homeTeam)
        case .battingLineup: return lineup(LiveSituation.battingTeam(in: game))
        case .field: return field() ?? lineup(LiveSituation.fieldingTeam(in: game))
        }
    }

    /// Both columns. With no lineups at all, the fielders alone fill the right one.
    static func pair(for style: ParkScoreboardStyle, in game: Game) -> (left: ParkScoreboardColumn?, right: ParkScoreboardColumn?) {
        let left = resolve(style.left, in: game)
        let right = resolve(style.right, in: game)
        return left == nil && right == nil ? (nil, resolve(.field, in: game)) : (left, right)
    }
}

@MainActor
private struct ParkScoreboardContent {
    let game: Game
    let style: ParkScoreboardStyle

    private var palette: KboScoreboardPalette { style.palette }

    // MARK: Layouts

    var wide: some View {
        let columns = ParkScoreboardColumn.pair(for: style, in: game)
        return HStack(spacing: 0) {
            edge(palette.leadingEdge)
            if style.hasRecordPanel, columns.left != nil, columns.right != nil {
                VStack(spacing: 0) {
                    ParkLinescore(game: game, style: style)
                    rule(horizontal: true)
                    HStack(alignment: .top, spacing: 0) {
                        side(columns.left, isTrailing: false, width: nil)
                        countStrip
                        side(columns.right, isTrailing: true, width: nil)
                    }
                }
                rule(horizontal: false)
                recordPanel
                    .frame(width: 210)
            } else {
                VStack(spacing: 0) {
                    if style.linescore == .top {
                        linescoreRow
                        rule(horizontal: true)
                    }
                    HStack(alignment: .top, spacing: 0) {
                        side(columns.left, isTrailing: false, width: 190)
                        if style.countPlace == .strip {
                            countStrip
                        }
                        center(showsCount: style.countPlace == .center)
                        side(columns.right, isTrailing: true, width: 190)
                    }
                    if style.linescore == .bottom {
                        rule(horizontal: true)
                        linescoreRow
                    }
                }
            }
            edge(palette.trailingEdge)
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(palette.board)
    }

    var compact: some View {
        VStack(spacing: 0) {
            if style.linescore == .top {
                ParkLinescore(game: game, style: style)
                rule(horizontal: true)
            }
            center(showsCount: true)
            if style.linescore == .bottom {
                rule(horizontal: true)
                ParkLinescore(game: game, style: style)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(palette.board)
    }

    @ViewBuilder
    private func edge(_ color: Color?) -> some View {
        if let color {
            color.frame(width: 8)
        }
    }

    private func rule(horizontal: Bool) -> some View {
        palette.rule
            .frame(width: horizontal ? nil : 1, height: horizontal ? 1 : nil)
    }

    private var linescoreRow: some View {
        HStack(spacing: 0) {
            ParkLinescore(game: game, style: style)
            if style.countPlace == .linescore, let count = game.count {
                rule(horizontal: false)
                countView(count)
                    .padding(.horizontal, 16)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Side columns

    @ViewBuilder
    private func side(_ column: ParkScoreboardColumn?, isTrailing: Bool, width: CGFloat?) -> some View {
        if let column {
            Group {
                switch column {
                case let .lineup(team, lineup):
                    lineupColumn(team, lineup, isTrailing: isTrailing)
                case let .field(team, names):
                    fieldColumn(team, names, isTrailing: isTrailing)
                }
            }
            .frame(width: width)
            .frame(maxWidth: width == nil ? .infinity : nil, maxHeight: .infinity, alignment: .top)
            .background(palette.column)
        }
    }

    private func columnHeader(_ title: String, note: String, isTrailing: Bool) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
            Spacer(minLength: 0)
            Text(note)
                .font(.system(size: 9, weight: .semibold))
                .opacity(0.8)
        }
        .foregroundStyle(palette.headerText)
        .padding(.horizontal, 8)
        .frame(height: 22)
        .background(isTrailing ? palette.trailingHeader : palette.header)
    }

    private func lineupColumn(_ team: Team, _ lineup: TeamLineup, isTrailing: Bool) -> some View {
        let isBatting = LiveSituation.battingTeam(in: game)?.id == team.id
        return VStack(spacing: 0) {
            columnHeader(team.name, note: "타수-안타", isTrailing: isTrailing)
            ForEach(lineup.batters, id: \.battingOrder) { batter in
                let isUp = isBatting && batter.name == game.current?.batter
                HStack(spacing: 0) {
                    Text("\(batter.battingOrder)")
                        .font(style.font(13, .bold))
                        .foregroundStyle(isUp ? palette.text : palette.number)
                        .frame(width: 17, height: 16)
                        .background(palette.numberBox ?? .clear)
                        .padding(.leading, 6)
                    Text(batter.positionLabel)
                        .font(style.font(11, .semibold))
                        .foregroundStyle(isUp ? palette.text.opacity(0.85) : palette.position)
                        .frame(width: 28)
                    Text(batter.name)
                        .font(.system(size: 13, weight: isUp ? .heavy : .semibold))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    if let atBats = batter.atBats, let hits = batter.hits {
                        Text("\(atBats)-\(hits)")
                            .font(style.font(13, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(isUp ? palette.text : palette.today)
                            .padding(.trailing, 8)
                    }
                }
                // Rows share out the height when the middle is the taller part.
                .frame(minHeight: 20, maxHeight: .infinity)
                .background(isUp ? palette.batter : .clear)
            }
            if let pitcher = lineup.pitcher {
                rule(horizontal: true)
                HStack(spacing: 0) {
                    Text("P")
                        .font(style.font(12, .bold))
                        .foregroundStyle(palette.accent)
                        .frame(width: 17)
                        .padding(.leading, 6)
                    Text(pitcher.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.leading, 6)
                    Spacer(minLength: 4)
                    if let pitches = pitcher.pitches {
                        Text("\(pitches)구")
                            .font(style.font(12, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(palette.today)
                            .padding(.trailing, 8)
                    }
                }
                .frame(minHeight: 21, maxHeight: .infinity)
            }
        }
    }

    private func fieldColumn(_ team: Team, _ names: [FieldPosition: String], isTrailing: Bool) -> some View {
        VStack(spacing: 0) {
            columnHeader(team.name, note: "수비", isTrailing: isTrailing)
            ParkFieldDiagram(
                names: names,
                pitcher: game.current?.pitcher,
                bases: game.bases,
                style: style
            )
            // The foul lines pass through first and third only at this shape.
            .aspectRatio(ParkFieldDiagram.baseSize, contentMode: .fit)
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: Middle

    private var battingTeam: Team? { LiveSituation.battingTeam(in: game) }

    private var batterSlot: LineupBatter? {
        let lineup = battingTeam?.id == game.awayTeam.id ? game.lineups?.away : game.lineups?.home
        return lineup?.batters.first { $0.name == game.current?.batter }
    }

    private var pitcherToday: LineupPitcher? {
        let lineup = battingTeam?.id == game.awayTeam.id ? game.lineups?.home : game.lineups?.away
        return lineup?.pitcher.flatMap { $0.name == game.current?.pitcher ? $0 : nil }
    }

    private var batterStats: [(String, String)] {
        let season = game.current?.batterSeason
        return [
            season?.avg.map { ("타율", GameProjectionFormatter.rate($0)) },
            season?.homeRuns.map { ("홈런", "\($0)") },
            season?.rbi.map { ("타점", "\($0)") },
            season?.ops.map { ("OPS", GameProjectionFormatter.rate($0)) }
        ].compactMap { $0 }
    }

    private var pitcherStats: [(String, String)] {
        let season = game.current?.pitcherSeason
        return [
            pitcherToday?.pitches.map { ("투구수", "\($0)") },
            pitcherToday?.strikeouts.map { ("탈삼진", "\($0)") },
            season?.era.map { ("ERA", String(format: "%.2f", $0)) },
            season?.whip.map { ("WHIP", String(format: "%.2f", $0)) }
        ].compactMap { $0 }
    }

    private var batterNote: String? {
        guard let slot = batterSlot else { return nil }
        let today = slot.atBats.flatMap { atBats in slot.hits.map { "오늘 \(atBats)타수 \($0)안타" } }
        return ["\(slot.battingOrder)번 \(slot.positionLabel)", today].compactMap { $0 }.joined(separator: " · ")
    }

    private func center(showsCount: Bool) -> some View {
        VStack(spacing: 0) {
            switch style.center {
            case .batterOverPitcher:
                batterBlock(isLarge: true)
                rule(horizontal: true)
                pitcherBlock(isLarge: false)
            case .pitcherOverBatter:
                pitcherBlock(isLarge: false)
                rule(horizontal: true)
                batterBlock(isLarge: true)
            case .sideBySide:
                HStack(spacing: 0) {
                    batterBlock(isLarge: false)
                    rule(horizontal: false)
                    pitcherBlock(isLarge: false)
                }
            case .statTable:
                HStack(spacing: 0) {
                    statTable
                    rule(horizontal: false)
                    pitcherBlock(isLarge: false)
                }
            }
            if showsCount, let count = game.count {
                rule(horizontal: true)
                countView(count, isInline: true)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func batterBlock(isLarge: Bool) -> some View {
        playerBlock(role: "타자", name: game.current?.batter, note: batterNote, stats: batterStats, isLarge: isLarge)
            .background(palette.batterPanel ?? .clear)
    }

    private func pitcherBlock(isLarge: Bool) -> some View {
        // The label color is picked for the board, not for a panel in another color.
        playerBlock(role: "투수", roleColor: palette.pitcherPanel == nil ? palette.accent : palette.text, name: game.current?.pitcher, note: nil, stats: pitcherStats, isLarge: isLarge)
            .background(palette.pitcherPanel ?? .clear)
    }

    private func playerBlock(role: String, roleColor: Color? = nil, name: String?, note: String?, stats: [(String, String)], isLarge: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(role)
                    .foregroundStyle(roleColor ?? palette.accent)
                if let note {
                    Text(note)
                        .foregroundStyle(palette.text.opacity(0.78))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .font(.system(size: 11, weight: .semibold))

            Text(name ?? "-")
                .font(.system(size: isLarge ? 30 : 22, weight: .heavy))
                .foregroundStyle(palette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            // The season comes from player records, which a new player may not have.
            if stats.isEmpty == false {
                statCells(stats)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func statCells(_ stats: [(String, String)]) -> some View {
        let isNarrow = style.center == .sideBySide || style.center == .statTable
        let rows = isNarrow ? stride(from: 0, to: stats.count, by: 2).map { Array(stats[$0..<min($0 + 2, stats.count)]) } : [stats]
        Grid(alignment: .leading, horizontalSpacing: isNarrow ? 14 : 22, verticalSpacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(row, id: \.0) { label, value in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(label)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(palette.text.opacity(0.66))
                            Text(value)
                                .font(style.font(18, .bold))
                                .monospacedDigit()
                                .foregroundStyle(palette.text)
                        }
                        .fixedSize()
                    }
                }
            }
        }
    }

    /// The batter's season as rows, as on the 광주 and 포항 boards.
    private var statTable: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(game.current?.batter ?? "-")
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(palette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let batterNote {
                Text(batterNote)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            VStack(spacing: 0) {
                ForEach(batterStats, id: \.0) { label, value in
                    HStack {
                        Text(label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.text.opacity(0.78))
                        Spacer(minLength: 8)
                        Text(value)
                            .font(style.font(16, .bold))
                            .monospacedDigit()
                            .foregroundStyle(palette.text)
                    }
                    .frame(height: 24)
                    .overlay(alignment: .top) { rule(horizontal: true) }
                }
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(palette.batterPanel ?? .clear)
    }

    private var recordPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("타자 기록")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(palette.headerText)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                .background(palette.header)
            statTable
            rule(horizontal: true)
            pitcherBlock(isLarge: false)
        }
    }

    // MARK: Count

    @ViewBuilder
    private var countStrip: some View {
        if let count = game.count {
            VStack(spacing: 18) {
                lampColumn("B", lit: count.balls, total: 3, color: KboColorToken.broadcastBall)
                lampColumn("S", lit: count.strikes, total: 2, color: KboColorToken.broadcastStrike)
                lampColumn("O", lit: count.outs, total: 2, color: KboColorToken.broadcastOut)
            }
            .frame(width: 34)
            .frame(maxHeight: .infinity)
            .overlay(alignment: .leading) { rule(horizontal: false) }
            .overlay(alignment: .trailing) { rule(horizontal: false) }
        }
    }

    private func lampColumn(_ label: String, lit: Int, total: Int, color: Color) -> some View {
        VStack(spacing: 5) {
            countLabel(label)
            lamps(lit: lit, total: total, color: color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(lit)")
    }

    private func countLabel(_ label: String) -> some View {
        Text(label)
            .font(style.font(14, .heavy))
            .foregroundStyle(palette.text)
    }

    private func lamps(lit: Int, total: Int, color: Color) -> some View {
        ForEach(0..<total, id: \.self) { index in
            Circle()
                .fill(index < lit ? color : palette.text.opacity(0.16))
                .frame(width: 11, height: 11)
        }
    }

    @ViewBuilder
    private func countView(_ count: CountState, isInline: Bool = false) -> some View {
        let items: [(label: String, value: Int, total: Int, color: Color)] = [
            ("B", count.balls, 3, KboColorToken.broadcastBall),
            ("S", count.strikes, 2, KboColorToken.broadcastStrike),
            ("O", count.outs, 2, KboColorToken.broadcastOut)
        ]
        let layout = style.count == .lamps && isInline == false
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: style.count == .lamps ? 22 : 14))
        layout {
            ForEach(items, id: \.label) { item in
                HStack(spacing: 6) {
                    countLabel(item.label)
                        .frame(width: 11)
                    switch style.count {
                    case .lamps:
                        lamps(lit: item.value, total: item.total, color: item.color)
                    case .digits:
                        Text("\(item.value)")
                            .font(style.font(36, .heavy))
                            .monospacedDigit()
                            .foregroundStyle(item.color)
                    case .tiles:
                        countTile(item.value, fill: item.color, text: item.label == "O" ? .white : .black)
                    case .whiteTiles:
                        countTile(item.value, fill: .white, text: .black)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.label) \(item.value)")
            }
        }
        .fixedSize()
    }

    private func countTile(_ value: Int, fill: Color, text: Color) -> some View {
        Text("\(value)")
            .font(style.font(24, .heavy))
            .monospacedDigit()
            .foregroundStyle(text)
            .frame(width: 28, height: 32)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.tagRadius))
    }
}

// MARK: - Field diagram

/// The fielders on a small field, as several boards show for the team that is not batting.
struct ParkFieldDiagram: View {
    /// The size its labels are drawn for.
    static let baseSize = CGSize(width: 190, height: 202)

    let names: [FieldPosition: String]
    let pitcher: String?
    let bases: BasesState?
    let style: ParkScoreboardStyle

    private static func spot(_ position: FieldPosition) -> UnitPoint {
        switch position {
        case .leftField: UnitPoint(x: 0.19, y: 0.24)
        case .centerField: UnitPoint(x: 0.5, y: 0.11)
        case .rightField: UnitPoint(x: 0.81, y: 0.24)
        case .shortstop: UnitPoint(x: 0.31, y: 0.42)
        case .secondBase: UnitPoint(x: 0.69, y: 0.42)
        case .thirdBase: UnitPoint(x: 0.17, y: 0.60)
        case .firstBase: UnitPoint(x: 0.83, y: 0.60)
        case .catcher: UnitPoint(x: 0.5, y: 0.93)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let home = CGPoint(x: size.width * 0.5, y: size.height * 0.83)
            let step = size.width * 0.155
            let first = CGPoint(x: home.x + step, y: home.y - step)
            let second = CGPoint(x: home.x, y: home.y - step * 2)
            let third = CGPoint(x: home.x - step, y: home.y - step)

            ZStack {
                Path { path in
                    path.move(to: home)
                    path.addLine(to: CGPoint(x: size.width * 0.03, y: size.height * 0.36))
                    path.addQuadCurve(
                        to: CGPoint(x: size.width * 0.97, y: size.height * 0.36),
                        control: CGPoint(x: size.width * 0.5, y: -size.height * 0.28)
                    )
                    path.closeSubpath()
                }
                .fill(KboColorToken.broadcastTurf)

                Path { path in
                    path.addLines([home, first, second, third])
                    path.closeSubpath()
                }
                .stroke(Color.white.opacity(0.7), lineWidth: 1)

                base(at: first, isOccupied: bases?.first == true)
                base(at: second, isOccupied: bases?.second == true)
                base(at: third, isOccupied: bases?.third == true)

                if let pitcher {
                    label(pitcher, color: style.palette.accent)
                        .position(x: home.x, y: home.y - step)
                }
                ForEach(FieldPosition.allCases, id: \.self) { position in
                    if let name = names[position] {
                        let spot = Self.spot(position)
                        label(name, color: .white)
                            .position(x: spot.x * size.width, y: spot.y * size.height)
                    }
                }
            }
        }
    }

    private func label(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(color)
            .fixedSize()
    }

    private func base(at point: CGPoint, isOccupied: Bool) -> some View {
        Rectangle()
            .fill(isOccupied ? LiveBallparkStyle.runner : Color.white.opacity(0.7))
            .frame(width: isOccupied ? 9 : 6, height: isOccupied ? 9 : 6)
            .rotationEffect(.degrees(45))
            .position(point)
    }
}

// MARK: - Linescore

/// Runs by inning with R, H, E and B, in the park's colors.
struct ParkLinescore: View {
    let game: Game
    let style: ParkScoreboardStyle

    init(game: Game, style: ParkScoreboardStyle? = nil) {
        self.game = game
        self.style = style ?? .style(for: game)
    }

    private var palette: KboScoreboardPalette { style.palette }

    private var innings: [Int] {
        let last = max(9, game.boxScore?.linescore.map(\.inning).max() ?? 0, game.inning?.number ?? 0)
        return Array(1...last)
    }

    var body: some View {
        VStack(spacing: 0) {
            row(label: nil, team: nil, cells: innings.map { "\($0)" }, totals: ["R", "H", "E", "B"], half: nil)
            palette.lineRule
                .frame(height: 1)
            row(
                label: game.awayTeam.name,
                team: game.awayTeam,
                cells: innings.map { text(for: $0, keyPath: \.away) },
                totals: totals(game.boxScore?.away, runs: game.score.away),
                half: .top
            )
            row(
                label: game.homeTeam.name,
                team: game.homeTeam,
                cells: innings.map { text(for: $0, keyPath: \.home) },
                totals: totals(game.boxScore?.home, runs: game.score.home),
                half: .bottom
            )
        }
        .padding(.vertical, 6)
        .background(palette.line)
    }

    private func row(label: String?, team: Team?, cells: [String], totals: [String], half: InningHalf?) -> some View {
        let isHeader = half == nil
        let paint = paint(for: team)
        return HStack(spacing: 0) {
            Text(label ?? "")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(paint?.text ?? palette.lineText)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(width: 64, height: isHeader ? 20 : 22, alignment: .leading)
                .background(paint?.fill ?? Color.clear)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(paint?.accent ?? Color.clear)
                        .frame(width: 4)
                }
                .overlay {
                    // Keeps navy and black team colors from sinking into a dark board.
                    Rectangle()
                        .strokeBorder(paint == nil ? Color.clear : Color.white.opacity(0.3), lineWidth: 1)
                }
                .padding(.leading, 12)
                .padding(.trailing, 8)

            ForEach(Array(cells.enumerated()), id: \.offset) { index, value in
                let isCurrentInning = game.status == .live && innings[index] == game.inning?.number
                // The half-inning being played is a lit cell, as on the real boards.
                let isAtBat = isCurrentInning && half != nil && half == game.inning?.half
                Text(isAtBat && value.isEmpty ? "·" : value)
                    .font(style.font(isHeader ? 12 : 16, isHeader ? .semibold : .bold))
                    .monospacedDigit()
                    .foregroundStyle(isAtBat ? TeamPaint(fill: palette.accent).text : (isHeader ? palette.inning : palette.lineText))
                    .frame(maxWidth: .infinity)
                    .frame(height: isHeader ? 20 : 26)
                    .background(isAtBat ? palette.accent : palette.lineText.opacity(isCurrentInning ? 0.09 : 0))
            }

            palette.lineRule
                .frame(width: 1, height: isHeader ? 20 : 26)

            ForEach(Array(totals.enumerated()), id: \.offset) { index, value in
                Text(value)
                    .font(style.font(isHeader ? 12 : 16, isHeader ? .semibold : (index == 0 ? .heavy : .medium)))
                    .monospacedDigit()
                    .foregroundStyle(index == 0 ? palette.runs : (isHeader ? palette.inning : palette.lineText.opacity(0.85)))
                    .frame(width: 27)
            }
        }
        .padding(.trailing, 8)
    }

    private func paint(for team: Team?) -> TeamPaint? {
        guard let team else { return nil }
        let paints = TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
        return team.id == game.awayTeam.id ? paints.away : paints.home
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
