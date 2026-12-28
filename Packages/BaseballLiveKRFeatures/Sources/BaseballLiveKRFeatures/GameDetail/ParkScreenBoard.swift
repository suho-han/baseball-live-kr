import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

/// A live game on a scoreboard screen inside the ballpark picture, composed like the real board:
/// lineups, the player's portrait and record, and the linescore.
///
/// The board is laid out on a canvas `canvasHeight` tall and scaled down to the screen, so each park
/// keeps its proportions at any window size. A drawn player stands where the real boards show a photo.
struct ParkScreenBoard: View {
    let game: Game
    let style: ParkScoreboardStyle
    let size: CGSize

    static let canvasHeight: CGFloat = 300

    enum Layout: Equatable {
        /// Only the linescore, for a screen with little more than its top edge in view.
        case linescore
        /// The player alone, for a small side screen.
        case portrait
        /// The player and the linescore, for a screen too far off for lineups.
        case brief
        case full
    }

    static func layout(for size: CGSize, hasLineups: Bool) -> Layout {
        if size.width > size.height * 4.5 { return .linescore }
        if size.width < size.height * 1.6 { return .portrait }
        return size.height >= 24 && hasLineups ? .full : .brief
    }

    var body: some View {
        let scale = size.height / Self.canvasHeight
        let width = size.width / scale
        board(width: width)
            .frame(width: width, height: Self.canvasHeight)
            .background(palette.board)
            .clipped()
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var palette: KboScoreboardPalette { style.palette }
    private var height: CGFloat { Self.canvasHeight }

    @ViewBuilder
    private func board(width: CGFloat) -> some View {
        switch Self.layout(for: size, hasLineups: game.lineups?.away != nil && game.lineups?.home != nil) {
        case .linescore:
            linescore(width: width, height: height, totals: 1, hasHeader: false)
        case .portrait:
            VStack(spacing: 0) {
                portrait(of: batter, width: width, height: 214)
                label(batter.name, 58, .heavy, width: width - 20, alignment: .center)
                    .frame(width: width, height: 86)
                    .background(palette.batter)
            }
        case .brief:
            brief(width: width)
        case .full:
            switch style.screen {
            case .standard, .versus, .fieldBeside: standard(width: width)
            case .poster: poster(width: width)
            case .widePanel: widePanel(width: width)
            case .recordGrid: recordGrid(width: width)
            }
        }
    }

    // MARK: Data

    private struct Stat {
        let label: String
        let value: String

        /// Nil without a value, so a board leaves out what the feed doesn't have.
        init?(_ label: String, _ value: String?) {
            guard let value else { return nil }
            self.label = label
            self.value = value
        }
    }

    private struct Player {
        let role: String
        let name: String
        let team: Team
        let isBatter: Bool
        let stats: [Stat]
    }

    private var battingTeam: Team { LiveSituation.battingTeam(in: game) ?? game.homeTeam }
    private var fieldingTeam: Team { battingTeam.id == game.awayTeam.id ? game.homeTeam : game.awayTeam }

    private var isAwayBatting: Bool { battingTeam.id == game.awayTeam.id }

    private func lineup(of team: Team) -> TeamLineup? {
        team.id == game.awayTeam.id ? game.lineups?.away : game.lineups?.home
    }

    private func paint(of team: Team) -> TeamPaint {
        let paints = TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
        return team.id == game.awayTeam.id ? paints.away : paints.home
    }

    private var batterSlot: LineupBatter? {
        lineup(of: battingTeam)?.batters.first { $0.name == game.current?.batter }
    }

    private var todayText: String {
        if let results = todayResults, results.isEmpty == false {
            return results.joined(separator: " ")
        }
        guard let atBats = batterSlot?.atBats, let hits = batterSlot?.hits else { return "-" }
        return "\(atBats)타수 \(hits)안타"
    }

    private var batter: Player {
        let season = game.current?.batterSeason
        let stats: [Stat?] = [
            Stat("타율", season?.avg.map(GameProjectionFormatter.rate)),
            Stat("홈런", season?.homeRuns.map(String.init)),
            Stat("타점", season?.rbi.map(String.init)),
            Stat("OPS", season?.ops.map(GameProjectionFormatter.rate)),
            Stat("안타", season?.hits.map(String.init)),
            Stat("타수", season?.atBats.map(String.init)),
            Stat("출루율", season?.obp.map(GameProjectionFormatter.rate)),
            Stat("장타율", season?.slg.map(GameProjectionFormatter.rate)),
            Stat("경기", season?.games.map(String.init))
        ]
        return Player(
            role: batterSlot.map { "\($0.battingOrder)번 \($0.positionLabel)" } ?? "타자",
            name: game.current?.batter ?? battingTeam.name,
            team: battingTeam,
            isBatter: true,
            stats: stats.compactMap { $0 }
        )
    }

    private var pitcher: Player {
        let season = game.current?.pitcherSeason
        let listed = lineup(of: fieldingTeam)?.pitcher
        let today = listed?.name == game.current?.pitcher ? listed : nil
        let stats: [Stat?] = [
            Stat("투구수", today?.pitches.map(String.init)),
            Stat("탈삼진", today?.strikeouts.map(String.init)),
            Stat("ERA", season?.era.map { String(format: "%.2f", $0) }),
            Stat("WHIP", season?.whip.map { String(format: "%.2f", $0) })
        ]
        return Player(
            role: "투수",
            name: game.current?.pitcher ?? fieldingTeam.name,
            team: fieldingTeam,
            isBatter: false,
            stats: stats.compactMap { $0 }
        )
    }

    /// The player shown large, and the one facing them.
    private var featuredPlayers: (large: Player, other: Player) {
        let showsBatter = style.featuresHomePlayer == false || battingTeam.id == game.homeTeam.id
        return showsBatter ? (batter, pitcher) : (pitcher, batter)
    }

    /// The batter's results today, first plate appearance first. The play log can't tell: it keeps only the newest plays.
    private var todayResults: [String]? {
        batterSlot?.results?.map(Self.shortResult)
    }

    /// "유격수 땅볼 아웃" as the "땅볼" a scoreboard has room for.
    static func shortResult(_ text: String) -> String {
        let words = [
            ("홈런", "홈런"), ("3루타", "3루타"), ("2루타", "2루타"), ("1루타", "안타"), ("안타", "안타"), ("4구", "볼넷"),
            ("볼넷", "볼넷"), ("몸에 맞는", "사구"), ("삼진", "삼진"), ("희생", "희생"), ("병살", "병살"), ("실책", "실책"),
            ("번트", "번트"), ("땅볼", "땅볼"), ("플라이", "뜬공"), ("뜬공", "뜬공"), ("라인드라이브", "직선타"),
            ("직선타", "직선타"), ("야수선택", "야선")
        ]
        return words.first { text.contains($0.0) }?.1 ?? text.split(separator: " ").last.map(String.init) ?? text
    }

    // MARK: Boards

    private func brief(width: CGFloat) -> some View {
        let middle: CGFloat = 168
        let figureWidth = min(width * 0.27, 230)
        let textWidth = width - figureWidth - 40
        return VStack(spacing: 0) {
            if style.linescore == .top {
                linescore(width: width, height: height - middle, totals: 1, hasHeader: false)
            }
            HStack(spacing: 20) {
                portrait(of: batter, width: figureWidth, height: middle)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 14) {
                        label(batter.name, 60, .heavy, width: textWidth * 0.5)
                        if let average = batter.stats.first {
                            label("\(average.label) \(average.value)", 40, .bold, palette.today, width: textWidth * 0.5 - 14)
                        }
                    }
                    label("투수 \(pitcher.name)", 40, .bold, palette.accent, width: textWidth)
                    countLamps(size: 30)
                }
                .frame(width: textWidth, height: middle, alignment: .leading)
            }
            .frame(width: width, height: middle, alignment: .leading)
            if style.linescore == .bottom {
                linescore(width: width, height: height - middle, totals: 1, hasHeader: false)
            }
        }
    }

    /// The layout most parks share: a column on either side, the players in the middle.
    private func standard(width: CGFloat) -> some View {
        let columns = ParkScoreboardColumn.pair(for: style, in: game)
        // A far-off screen gives the runs more of its height.
        let lineHeight: CGFloat = size.height < 34 ? 116 : 92
        let middle = height - lineHeight
        let columnWidth = min(width * 0.22, 170)
        return VStack(spacing: 0) {
            if style.linescore == .top {
                linescoreRow(width: width, height: lineHeight)
            }
            HStack(spacing: 0) {
                side(columns.left, width: columnWidth, height: middle)
                center(width: width - columnWidth * 2, height: middle)
                side(columns.right, width: columnWidth, height: middle)
            }
            if style.linescore == .bottom {
                linescoreRow(width: width, height: lineHeight)
            }
        }
    }

    @ViewBuilder
    private func center(width: CGFloat, height: CGFloat) -> some View {
        let players = featuredPlayers
        switch style.screen {
        case .versus:
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    label(players.other.role, 20, .bold, palette.accent, width: width * 0.32)
                    label(players.other.name, 34, .heavy, width: width * 0.32)
                    statTable(Array(players.other.stats.prefix(4)), columns: 1, width: width * 0.32, height: height - 78)
                }
                .frame(width: width * 0.36, height: height)
                .background(palette.column)
                featured(players.large, width: width * 0.64, height: height)
            }
        case .fieldBeside:
            HStack(spacing: 0) {
                portrait(of: players.large, width: width * 0.48, height: height)
                VStack(spacing: 2) {
                    label(players.large.name, 32, .heavy, width: width * 0.48)
                    statTable(Array(players.large.stats.prefix(2)), columns: 2, width: width * 0.5, height: height * 0.18)
                    fieldDiagram(width: width * 0.52, height: height * 0.82 - 44)
                }
                .frame(width: width * 0.52, height: height)
            }
        default:
            let strip: CGFloat = 58
            VStack(spacing: 0) {
                featured(players.large, width: width, height: height - strip)
                playerLine(players.other, width: width, height: strip)
            }
        }
    }

    private func linescoreRow(width: CGFloat, height: CGFloat) -> some View {
        let countWidth = style.countPlace == .linescore ? height * 1.45 : 0
        return HStack(spacing: 0) {
            linescore(width: width - countWidth, height: height, totals: 4)
            if countWidth > 0 {
                if style.count == .lamps {
                    countRows(width: countWidth, height: height)
                } else {
                    countDigits(width: countWidth, height: height)
                }
            }
        }
    }

    /// 대전: a large portrait of the home player over the at-bat diamonds. The side at bat has its lineup
    /// there, the other side the next batters and the fielders.
    private func poster(width: CGFloat) -> some View {
        let lineHeight: CGFloat = 78
        let middle = height - lineHeight
        let lineupWidth = width * 0.27
        let fieldWidth = width * 0.25
        let center = width - lineupWidth - fieldWidth
        let players = featuredPlayers
        let batting = VStack(spacing: 0) {
            lineupColumn(battingTeam, width: lineupWidth, height: middle - 44)
            statStrip(players.other, width: lineupWidth, height: 44)
        }
        let fielding = VStack(spacing: 0) {
            nextBatters(width: fieldWidth, height: 78)
            teamBar(fieldingTeam, width: fieldWidth, height: 26)
            fieldDiagram(width: fieldWidth, height: middle - 104)
        }
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                if isAwayBatting { batting } else { fielding }
                VStack(spacing: 0) {
                    featured(players.large, width: center, height: middle - 52)
                    diamonds(width: center, height: 52)
                }
                if isAwayBatting { fielding } else { batting }
            }
            HStack(spacing: 0) {
                linescore(width: width - fieldWidth, height: lineHeight, totals: 4)
                countDigits(width: fieldWidth, height: lineHeight)
            }
        }
    }

    /// 문학: one very wide panel with the batter's record and portrait between the two sides.
    private func widePanel(width: CGFloat) -> some View {
        let lineHeight: CGFloat = 84
        let middle = height - lineHeight
        let sideWidth = width * 0.2
        let center = width - sideWidth * 2
        let batting = VStack(spacing: 0) {
            teamBar(battingTeam, width: sideWidth, height: 34)
            lineupColumn(battingTeam, width: sideWidth, height: middle - 34, hasHeader: false)
        }
        let fielding = VStack(spacing: 0) {
            teamBar(fieldingTeam, width: sideWidth, height: 34)
            HStack(spacing: 0) {
                fieldDiagram(width: sideWidth * 0.6, height: middle - 34)
                statColumn(pitcher, width: sideWidth * 0.4, height: middle - 34)
            }
        }
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                if isAwayBatting { batting } else { fielding }
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            label(batter.role, 24, .bold, palette.runs, width: 78)
                            label(batter.name, 50, .heavy, width: center * 0.62 - 120)
                        }
                        statTable(Array(batter.stats.prefix(8)), columns: 4, width: center * 0.62 - 30, height: middle - 92)
                    }
                    .frame(width: center * 0.62, height: middle)
                    portrait(of: batter, width: center * 0.38, height: middle)
                }
                .background(palette.batter)
                if isAwayBatting { fielding } else { batting }
            }
            HStack(spacing: 0) {
                linescore(width: width - sideWidth, height: lineHeight, totals: 4, nameWidth: sideWidth)
                countDigits(width: sideWidth, height: lineHeight)
            }
        }
    }

    /// 광주: the batter's record as a grid of blue cells over the pitcher in red, with no portrait.
    private func recordGrid(width: CGFloat) -> some View {
        let lineHeight: CGFloat = 80
        let sideWidth = width * 0.19
        let strip = width * 0.075
        let center = width - sideWidth * 2 - strip
        let middle = height - lineHeight
        return HStack(spacing: 0) {
            lineupColumn(game.homeTeam, width: sideWidth, height: height)
            VStack(spacing: 0) {
                linescore(width: center + strip, height: lineHeight, totals: 4)
                HStack(spacing: 0) {
                    countColumn(width: strip, height: middle)
                    VStack(spacing: 4) {
                        HStack(spacing: 8) {
                            VStack(spacing: 0) {
                                label(batter.role, 21, .bold, palette.runs, width: center * 0.32)
                                label(batter.name, 32, .heavy, width: center * 0.32)
                            }
                            .frame(width: center * 0.36, height: 66)
                            .background(palette.header)
                            HStack(spacing: 6) {
                                label("오늘", 20, .bold, palette.inning, width: 44)
                                label(todayText, 27, .bold, palette.inning, width: center * 0.56 - 56)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        statTable(batter.stats, columns: batter.stats.count > 4 ? 3 : 2, width: center - 12, height: middle - 144, cell: palette.header)
                        HStack(spacing: 4) {
                            label("투수 \(pitcher.name)", 27, .heavy, width: center * 0.38)
                            statTable(pitcher.stats, columns: 2, width: center * 0.58 - 12, height: 58)
                        }
                        .frame(width: center - 12, height: 62)
                        .background(palette.pitcherPanel ?? palette.batter)
                    }
                    .padding(4)
                    .frame(width: center, height: middle)
                    .overlay { Rectangle().strokeBorder(palette.accent, lineWidth: 3) }
                }
            }
            lineupColumn(game.awayTeam, width: sideWidth, height: height)
        }
    }

    // MARK: Portrait

    private func portrait(of player: Player, width: CGFloat, height: CGFloat) -> some View {
        let color = paint(of: player.team).fill
        return ZStack(alignment: .bottom) {
            color
            Color.black.opacity(0.3)
            ParkPlayerStripes()
                .fill(Color.black.opacity(0.35))
            ParkPlayerFigure(isBatter: player.isBatter, color: color)
                .frame(width: min(height * 0.94, width), height: min(height * 0.94, width))
        }
        .frame(width: width, height: height)
        .clipped()
    }

    /// Portrait with the player's name and record beside it.
    private func featured(_ player: Player, width: CGFloat, height: CGFloat) -> some View {
        let figure = min(height * 1.05, width * 0.5)
        let textWidth = width - figure - 20
        let statHeight = max(height - 88, 20)
        // A far-off board has room for one row of record that can still be read.
        let stats = Array(player.stats.prefix(statHeight < 60 ? 2 : 4))
        return HStack(spacing: 0) {
            portrait(of: player, width: figure, height: height)
            VStack(alignment: .leading, spacing: 4) {
                label(player.role, 20, .bold, palette.accent, width: textWidth)
                label(player.name, 42, .heavy, width: textWidth)
                statTable(stats, columns: 2, width: min(textWidth, statHeight * 9), height: statHeight)
            }
            .padding(.leading, 12)
            .frame(width: width - figure, height: height, alignment: .leading)
            .background(palette.batterPanel ?? palette.board)
        }
    }

    // MARK: Parts

    private func label(
        _ text: String, _ size: CGFloat, _ weight: Font.Weight, _ color: Color? = nil,
        width: CGFloat, alignment: Alignment = .leading
    ) -> some View {
        Text(text)
            .font(style.font(size, weight))
            .foregroundStyle(color ?? palette.text)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .frame(width: max(width, 1), alignment: alignment)
    }

    private func teamBar(_ team: Team, width: CGFloat, height: CGFloat) -> some View {
        let paint = paint(of: team)
        return label(team.name, height * 0.74, .heavy, paint.text, width: width - 12, alignment: .center)
            .frame(width: width, height: height)
            .background(paint.fill)
            .overlay { Rectangle().strokeBorder(Color.white.opacity(0.3), lineWidth: 1.5) }
    }

    @ViewBuilder
    private func side(_ column: ParkScoreboardColumn?, width: CGFloat, height: CGFloat) -> some View {
        switch column {
        case let .lineup(team, _):
            lineupColumn(team, width: width, height: height)
        case let .field(team, _):
            VStack(spacing: 0) {
                teamBar(team, width: width, height: height / 10)
                fieldDiagram(width: width, height: height * 0.9)
            }
        case nil:
            palette.column.frame(width: width, height: height)
        }
    }

    private func lineupColumn(_ team: Team, width: CGFloat, height: CGFloat, hasHeader: Bool = true) -> some View {
        let lineup = lineup(of: team)
        let batters = lineup?.batters ?? []
        let isBatting = team.id == battingTeam.id
        let row = height / CGFloat(batters.count + (hasHeader ? 1 : 0) + (lineup?.pitcher == nil ? 0 : 1))
        return VStack(spacing: 0) {
            if hasHeader {
                teamBar(team, width: width, height: row)
            }
            ForEach(batters, id: \.battingOrder) { batter in
                let isUp = isBatting && batter.name == game.current?.batter
                lineupRow(
                    mark: "\(batter.battingOrder)", name: batter.name, note: batter.positionLabel,
                    isLit: isUp, width: width, height: row
                )
            }
            if let pitcher = lineup?.pitcher {
                lineupRow(mark: "P", name: pitcher.name, note: pitcher.pitches.map(String.init) ?? "", isLit: false, width: width, height: row)
            }
        }
        .frame(width: width, height: height)
        .background(palette.column)
    }

    private func lineupRow(mark: String, name: String, note: String, isLit: Bool, width: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: width * 0.04) {
            label(mark, height * 0.82, .bold, isLit ? palette.text : palette.number, width: width * 0.14, alignment: .center)
                .frame(height: height * 0.92)
                .background(palette.numberBox ?? .clear)
            label(name, height * 0.86, .bold, width: width * 0.5)
            label(note, height * 0.74, .bold, isLit ? palette.text : palette.position, width: width * 0.2, alignment: .trailing)
        }
        .frame(width: width, height: height)
        .background(isLit ? palette.batter : .clear)
    }

    private func fieldDiagram(width: CGFloat, height: CGFloat) -> some View {
        let base = ParkFieldDiagram.baseSize
        let scale = min(width / base.width, height / base.height)
        return ParkFieldDiagram(names: LiveSituation.fielderNames(in: game), pitcher: game.current?.pitcher, bases: game.bases, style: style)
            .frame(width: base.width, height: base.height)
            .scaleEffect(scale)
            .frame(width: width, height: height)
            .background(palette.board)
    }

    private func statTable(
        _ stats: [Stat], columns: Int, width: CGFloat, height: CGFloat, cell: Color? = nil
    ) -> some View {
        let rows = max((stats.count + columns - 1) / columns, 1)
        let rowHeight = min(height / CGFloat(rows), 56)
        let cellWidth = width / CGFloat(columns)
        // One size for every cell, small enough for four digits.
        let valueSize = min(rowHeight * 0.74, cellWidth * 0.24)
        let labelSize = min(rowHeight * 0.5, cellWidth * 0.15)
        return VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(row * columns..<(row + 1) * columns, id: \.self) { index in
                        HStack(spacing: 4) {
                            if index < stats.count {
                                label(stats[index].label, labelSize, .semibold, palette.text.opacity(0.8), width: cellWidth * 0.36)
                                label(stats[index].value, valueSize, .bold, palette.today, width: cellWidth * 0.52, alignment: .trailing)
                            }
                        }
                        .frame(width: cellWidth, height: rowHeight)
                        .background {
                            if let cell {
                                cell.padding(1.5)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: width, height: height)
    }

    private func statColumn(_ player: Player, width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 0) {
            label(player.name, 26, .heavy, width: width - 10, alignment: .center)
                .frame(height: 38)
            statTable(player.stats, columns: 1, width: width, height: height - 38)
        }
        .frame(width: width, height: height)
        .background(palette.column)
    }

    private func statStrip(_ player: Player, width: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: 0) {
            label(player.name, height * 0.52, .heavy, width: width * 0.32, alignment: .center)
                .frame(height: height)
                .background(palette.batter)
            statTable(Array(player.stats.prefix(4)), columns: 2, width: width * 0.68, height: height)
        }
        .frame(width: width, height: height)
    }

    /// The player facing the featured one, with the count when it isn't beside the linescore.
    private func playerLine(_ player: Player, width: CGFloat, height: CGFloat) -> some View {
        let showsCount = style.countPlace != .linescore
        // The seven lamps and their gaps are nine lamps wide. They shrink on a narrow board so the names keep their room.
        let lamp = min(height * 0.32, width * 0.4 / 9)
        let countWidth = showsCount ? (style.count == .lamps ? lamp * 9 : height * 1.7) : 0
        let textWidth = width - 28 - countWidth
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                label("\(player.isBatter ? "타자" : "투수") \(player.name)", height * 0.44, .heavy, width: textWidth)
                label(
                    player.stats.prefix(2).map { "\($0.label) \($0.value)" }.joined(separator: "  "),
                    height * 0.36, .semibold, palette.today, width: textWidth
                )
            }
            if showsCount {
                if style.count == .lamps {
                    countLamps(size: lamp)
                } else {
                    countDigits(width: countWidth, height: height)
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(width: width, height: height)
        .background(palette.pitcherPanel ?? palette.column)
    }

    /// The batter's trips to the plate today, one diamond each, or the totals when the trips aren't known.
    @ViewBuilder
    private func diamonds(width: CGFloat, height: CGFloat) -> some View {
        if let results = todayResults {
            let count = max(results.count, 5)
            let cell = width / CGFloat(count)
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { index in
                    ZStack {
                        Rectangle()
                            .stroke(palette.text.opacity(0.7), lineWidth: 2)
                            .frame(width: height * 0.68, height: height * 0.68)
                            .rotationEffect(.degrees(45))
                        label(
                            index < results.count ? results[index] : "\(index + 1)", 17, .bold,
                            index < results.count ? nil : palette.position, width: cell - 4, alignment: .center
                        )
                    }
                    .frame(width: cell, height: height)
                }
            }
            .frame(width: width, height: height)
            .background(palette.board)
        } else {
            label("오늘 \(todayText)", 28, .bold, palette.today, width: width - 24, alignment: .center)
                .frame(width: width, height: height)
                .background(palette.board)
        }
    }

    private func nextBatters(width: CGFloat, height: CGFloat) -> some View {
        let batters = lineup(of: battingTeam)?.batters ?? []
        let current = batters.firstIndex { $0.name == game.current?.batter }
        let next = current.map { index in (1...3).map { batters[(index + $0) % batters.count] } } ?? []
        let row = height / 4
        return VStack(spacing: 0) {
            label("다음 타자", row * 0.8, .bold, width: width - 10, alignment: .center)
                .frame(width: width, height: row)
                .background(palette.batter)
            ForEach(next, id: \.battingOrder) { batter in
                lineupRow(mark: "\(batter.battingOrder)", name: batter.name, note: batter.positionLabel, isLit: false, width: width, height: row)
            }
        }
        .frame(width: width, height: height, alignment: .top)
    }

    // MARK: Count

    private var countItems: [(label: String, value: Int, total: Int, color: Color)] {
        guard let count = game.count else { return [] }
        return [
            ("B", count.balls, 3, KboColorToken.broadcastBall),
            ("S", count.strikes, 2, KboColorToken.broadcastStrike),
            ("O", count.outs, 2, KboColorToken.broadcastOut)
        ]
    }

    private func lamps(_ lit: Int, of total: Int, color: Color, size: CGFloat) -> some View {
        ForEach(0..<total, id: \.self) { index in
            Circle()
                .fill(index < lit ? color : palette.text.opacity(0.2))
                .frame(width: size, height: size)
        }
    }

    private func countLamps(size: CGFloat) -> some View {
        HStack(spacing: size * 0.6) {
            ForEach(countItems, id: \.label) { item in
                HStack(spacing: size * 0.2) {
                    lamps(item.value, of: item.total, color: item.color, size: size)
                }
            }
        }
        .fixedSize()
    }

    private func countColumn(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 16) {
            ForEach(countItems, id: \.label) { item in
                VStack(spacing: 4) {
                    label(item.label, 26, .heavy, width: width, alignment: .center)
                    HStack(spacing: 3) {
                        lamps(item.value, of: item.total, color: item.color, size: width * 0.24)
                    }
                }
            }
        }
        .frame(width: width, height: height)
        .background(palette.column)
    }

    /// Lamps in a row for each of B, S and O.
    private func countRows(width: CGFloat, height: CGFloat) -> some View {
        let row = height / 3
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(countItems, id: \.label) { item in
                HStack(spacing: row * 0.16) {
                    label(item.label, row * 0.8, .heavy, width: row * 0.8, alignment: .center)
                    lamps(item.value, of: item.total, color: item.color, size: row * 0.6)
                }
                .frame(height: row)
            }
        }
        .frame(width: width, height: height)
        .background(palette.board)
    }

    private func countDigits(width: CGFloat, height: CGFloat) -> some View {
        let digitHeight = height * 0.7
        let isOnWhite = style.count == .whiteTiles
        return HStack(spacing: 0) {
            ForEach(countItems, id: \.label) { item in
                VStack(spacing: 0) {
                    label(item.label, height * 0.28, .heavy, palette.text.opacity(0.85), width: width / 3, alignment: .center)
                        .frame(height: height * 0.3)
                    label("\(item.value)", digitHeight * 0.96, .heavy, isOnWhite ? .black : item.color, width: width / 3, alignment: .center)
                        .frame(height: digitHeight)
                        .background {
                            if isOnWhite {
                                Color.white.padding(2)
                            }
                        }
                }
            }
        }
        .frame(width: width, height: height)
        .background(palette.board)
    }

    // MARK: Linescore

    /// - Parameter totals: How many of R, H, E and B to show.
    private func linescore(width: CGFloat, height: CGFloat, totals: Int, hasHeader: Bool = true, nameWidth: CGFloat? = nil) -> some View {
        let scores = game.boxScore?.linescore ?? []
        let last = max(9, scores.map(\.inning).max() ?? 0, game.inning?.number ?? 0)
        let header = hasHeader ? height * 0.24 : 0
        let row = (height - header) / 2
        let nameWidth = nameWidth ?? min(width * 0.17, row * 2.6)
        let totalWidth = min(width * 0.075, row * 1.3)
        let cell = (width - nameWidth - totalWidth * CGFloat(totals)) / CGFloat(last)

        func value(_ inning: Int, _ half: InningHalf) -> String {
            guard let score = scores.first(where: { $0.inning == inning }) else { return "" }
            return (half == .top ? score.away : score.home).map(String.init) ?? ""
        }
        func line(_ team: Team, runs: Int, box: TeamBoxScore?, half: InningHalf) -> some View {
            let figures = ["\(runs)"] + [box?.hits, box?.errors, box?.walks].map { $0.map(String.init) ?? "-" }
            return HStack(spacing: 0) {
                teamBar(team, width: nameWidth, height: row)
                ForEach(1...last, id: \.self) { inning in
                    let isAtBat = inning == game.inning?.number && half == game.inning?.half
                    label(
                        value(inning, half), row * 0.86, .bold,
                        isAtBat ? TeamPaint(fill: palette.accent).text : palette.lineText, width: cell, alignment: .center
                    )
                    .frame(height: row)
                    .background(isAtBat ? palette.accent : .clear)
                }
                ForEach(0..<totals, id: \.self) { index in
                    label(figures[index], row * 0.94, index == 0 ? .heavy : .semibold, index == 0 ? palette.runs : palette.lineText, width: totalWidth, alignment: .center)
                        .frame(height: row)
                }
            }
            .frame(height: row)
        }
        return VStack(spacing: 0) {
            if hasHeader {
                HStack(spacing: 0) {
                    Color.clear.frame(width: nameWidth, height: header)
                    ForEach(1...last, id: \.self) { inning in
                        label("\(inning)", header * 0.86, .semibold, palette.inning, width: cell, alignment: .center)
                    }
                    ForEach(0..<totals, id: \.self) { index in
                        label(["R", "H", "E", "B"][index], header * 0.86, .semibold, palette.inning, width: totalWidth, alignment: .center)
                    }
                }
                .frame(height: header)
            }
            line(game.awayTeam, runs: game.score.away, box: game.boxScore?.away, half: .top)
            line(game.homeTeam, runs: game.score.home, box: game.boxScore?.home, half: .bottom)
        }
        .frame(width: width, height: height)
        .background(palette.line)
    }
}

// MARK: - Player drawing

/// Diagonal bands behind the player.
private struct ParkPlayerStripes: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = rect.height * 0.6
        var x = rect.minX - rect.height * 0.3
        while x < rect.maxX {
            path.addLines([
                CGPoint(x: x, y: rect.maxY), CGPoint(x: x + rect.height * 0.4, y: rect.minY),
                CGPoint(x: x + rect.height * 0.58, y: rect.minY), CGPoint(x: x + rect.height * 0.18, y: rect.maxY)
            ])
            path.closeSubpath()
            x += step
        }
        return path
    }
}

/// A made-up player without a face, in place of the photo on a real board: a helmet for a batter, a
/// cap for a pitcher, in the club's color. It never depicts an actual player.
private struct ParkPlayerFigure: View {
    let isBatter: Bool
    let color: Color

    var body: some View {
        Canvas { context, size in
            // Drawn on a 100-point square.
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

            context.fill(Path { path in
                path.move(to: p(4, 100))
                path.addCurve(to: p(38, 67), control1: p(5, 80), control2: p(14, 73))
                path.addLine(to: p(62, 67))
                path.addCurve(to: p(96, 100), control1: p(86, 73), control2: p(95, 80))
                path.closeSubpath()
            }, with: .color(KboScoreboardPalette.playerJersey))
            context.fill(Path { path in
                path.addLines([p(40, 50), p(60, 50), p(60, 67), p(50, 78), p(40, 67)])
                path.closeSubpath()
            }, with: .color(KboScoreboardPalette.playerShade))
            context.fill(Path { path in
                path.addLines([p(36, 66), p(41, 65), p(50, 79), p(59, 65), p(64, 66), p(51.5, 84), p(51.5, 100), p(48.5, 100), p(48.5, 84)])
                path.closeSubpath()
            }, with: .color(color))
            context.fill(
                Path(roundedRect: CGRect(x: 35, y: 24, width: 31, height: 39), cornerRadius: 15),
                with: .color(KboScoreboardPalette.playerSkin)
            )

            let hat = Path { path in
                if isBatter {
                    path.move(to: p(31, 37))
                    path.addCurve(to: p(51, 8), control1: p(29, 18), control2: p(38, 8))
                    path.addCurve(to: p(70, 32), control1: p(64, 8), control2: p(71, 18))
                    path.addLine(to: p(83, 36))
                    path.addQuadCurve(to: p(79, 40), control: p(84, 40))
                    path.addLine(to: p(42, 38))
                    path.addLine(to: p(42, 50))
                    path.addQuadCurve(to: p(33, 50), control: p(38, 56))
                } else {
                    path.move(to: p(34, 38))
                    path.addCurve(to: p(51, 10), control1: p(32, 18), control2: p(40, 10))
                    path.addCurve(to: p(68, 32), control1: p(62, 10), control2: p(69, 18))
                    path.addQuadCurve(to: p(78, 39), control: p(78, 34))
                    path.addCurve(to: p(34, 38), control1: p(70, 36), control2: p(46, 35))
                }
                path.closeSubpath()
            }
            context.fill(hat, with: .color(color))
            context.stroke(hat, with: .color(.white.opacity(0.6)), lineWidth: 1.4)
        }
    }
}
