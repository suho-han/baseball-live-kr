import SwiftUI
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif
#if canImport(BaseballLiveKRDesignSystem)
import BaseballLiveKRDesignSystem
#endif

extension LiveBallparkArt.Manifest {
    /// The visible part of a scoreboard screen standing in the park, in meters from home plate.
    struct Screen: Decodable, Equatable {
        /// Degrees from center field; right field is positive.
        let angle: Double
        let distance: Double
        let width: Double
        let bottom: Double
        let top: Double
    }
}

/// A park screen as it appears in the picture: its four corners, and the closest box the board's
/// text can be laid out in.
struct ParkScreenPlacement {
    /// Top left, top right, bottom right, bottom left.
    let corners: [CGPoint]
    let size: CGSize
    let transform: CGAffineTransform

    init(screen: LiveBallparkArt.Manifest.Screen, in picture: CGSize) {
        let angle = screen.angle * .pi / 180
        func corner(_ side: Double, _ height: Double) -> CGPoint {
            LiveBallparkProjection.point(
                x: screen.distance * sin(angle) + cos(angle) * side * screen.width / 2,
                y: screen.distance * cos(angle) - sin(angle) * side * screen.width / 2,
                z: height,
                in: picture
            )
        }
        let corners = [corner(-1, screen.top), corner(1, screen.top), corner(1, screen.bottom), corner(-1, screen.bottom)]
        // The camera turns the screen into a slightly uneven quadrilateral. The text uses the
        // parallelogram through the middles of its sides, which is under two points off.
        let across = CGVector(
            dx: (corners[1].x - corners[0].x + corners[2].x - corners[3].x) / 2,
            dy: (corners[1].y - corners[0].y + corners[2].y - corners[3].y) / 2
        )
        let down = CGVector(
            dx: (corners[3].x - corners[0].x + corners[2].x - corners[1].x) / 2,
            dy: (corners[3].y - corners[0].y + corners[2].y - corners[1].y) / 2
        )
        let middle = CGPoint(x: corners.map(\.x).reduce(0, +) / 4, y: corners.map(\.y).reduce(0, +) / 4)
        let width = max(hypot(across.dx, across.dy), 1)
        let height = max(hypot(down.dx, down.dy), 1)
        self.corners = corners
        size = CGSize(width: width, height: height)
        transform = CGAffineTransform(
            a: across.dx / width, b: across.dy / width, c: down.dx / height, d: down.dy / height,
            tx: middle.x - (across.dx + down.dx) / 2, ty: middle.y - (across.dy + down.dy) / 2
        )
    }
}

extension ParkScreenPlacement {
    /// The corners moved out a little, so no line of the rendered screen shows along the edges.
    func corners(grownBy margin: CGFloat) -> [CGPoint] {
        zip(corners, [(-1, -1), (1, -1), (1, 1), (-1, 1)]).map { corner, side in
            CGPoint(x: corner.x + margin * CGFloat(side.0), y: corner.y + margin * CGFloat(side.1))
        }
    }
}

/// The game on the scoreboard screens inside the ballpark picture.
struct ParkScreensOverlay: View {
    let game: Game
    let screens: [LiveBallparkArt.Manifest.Screen]

    var body: some View {
        let style = ParkScoreboardStyle.style(for: game)
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                ForEach(Array(screens.enumerated()), id: \.offset) { _, screen in
                    let placement = ParkScreenPlacement(screen: screen, in: proxy.size)
                    ZStack(alignment: .topLeading) {
                        style.palette.board
                        ParkScreenContent(game: game, style: style, size: placement.size)
                            .frame(width: placement.size.width, height: placement.size.height)
                            .transformEffect(placement.transform)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .clipShape(Quadrilateral(corners: placement.corners(grownBy: proxy.size.width / 1000)))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private struct Quadrilateral: Shape {
        let corners: [CGPoint]

        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.addLines(corners)
            path.closeSubpath()
            return path
        }
    }
}

/// A far-off version of `ParkScoreboard`: the score as large as the screen allows, with the batting
/// orders and innings around it only when their letters would be big enough to make out.
private struct ParkScreenContent: View {
    let game: Game
    let style: ParkScoreboardStyle
    let size: CGSize

    /// Smallest screen height with room for ten rows of names.
    private static let detailHeight: CGFloat = 42

    private var palette: KboScoreboardPalette { style.palette }
    private var showsScore: Bool { game.status == .live || game.status == .final }

    var body: some View {
        if size.width > size.height * 4.5 {
            strip
        } else if size.height >= Self.detailHeight, game.status == .live || game.status == .final {
            detailed
        } else {
            scores(in: size)
        }
    }

    // MARK: Layouts

    private var detailed: some View {
        let lineHeight = size.height * 0.24
        let middle = size.height - lineHeight
        let isSwapped = style.left == .homeLineup
        let columnWidth = min(size.width * 0.23, middle * 0.72)
        let left = isSwapped ? game.lineups?.home : game.lineups?.away
        let right = isSwapped ? game.lineups?.away : game.lineups?.home
        let hasColumns = left != nil && right != nil

        return VStack(spacing: 0) {
            if style.linescore == .top {
                innings(height: lineHeight)
            }
            HStack(spacing: 0) {
                if hasColumns, let left {
                    names(left, isBatting: isBatting(isSwapped ? .bottom : .top), height: middle)
                        .frame(width: columnWidth)
                }
                scores(in: CGSize(width: size.width - (hasColumns ? columnWidth * 2 : 0), height: middle))
                if hasColumns, let right {
                    names(right, isBatting: isBatting(isSwapped ? .top : .bottom), height: middle)
                        .frame(width: columnWidth)
                }
            }
            if style.linescore == .bottom {
                innings(height: lineHeight)
            }
        }
    }

    private func scores(in area: CGSize) -> some View {
        let row = min(area.height * 0.33, area.width * 0.2)
        return VStack(spacing: row * 0.1) {
            teamRow(game.awayTeam, score: game.score.away, height: row)
            teamRow(game.homeTeam, score: game.score.home, height: row)
            status(height: row * 0.62)
        }
        .frame(width: area.width, height: area.height)
    }

    /// One line, for a screen with only its top edge in view.
    private var strip: some View {
        let height = size.height * 0.72
        return HStack(spacing: height * 0.4) {
            teamRow(game.awayTeam, score: game.score.away, height: height)
            teamRow(game.homeTeam, score: game.score.home, height: height)
            Text(statusText)
                .font(style.font(height * 0.66, .bold))
                .foregroundStyle(palette.accent)
                .fixedSize()
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: Parts

    private func isBatting(_ half: InningHalf) -> Bool {
        game.status == .live && game.inning?.half == half
    }

    private func teamRow(_ team: Team, score: Int, height: CGFloat) -> some View {
        let paints = TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
        let paint = team.id == game.awayTeam.id ? paints.away : paints.home
        return HStack(spacing: height * 0.2) {
            Text(team.name)
                .font(.system(size: height * 0.62, weight: .heavy))
                .foregroundStyle(paint.text)
                .fixedSize()
                .frame(width: height * 1.6, height: height * 0.92)
                .background(paint.fill)
                .overlay {
                    Rectangle()
                        .strokeBorder(Color.white.opacity(0.3), lineWidth: max(height * 0.03, 0.4))
                }
            if showsScore {
                Text("\(score)")
                    .font(style.font(height * 0.98, .heavy))
                    .monospacedDigit()
                    .foregroundStyle(palette.text)
                    .fixedSize()
                    .frame(minWidth: height * 0.6, alignment: .trailing)
            }
        }
        .frame(height: height)
    }

    private func status(height: CGFloat) -> some View {
        HStack(spacing: height * 0.45) {
            Text(statusText)
                .font(style.font(height * 0.86, .bold))
                .foregroundStyle(palette.accent)
                .fixedSize()
            if game.status == .live, let count = game.count {
                HStack(spacing: height * 0.16) {
                    lamps(count.balls, of: 3, color: KboColorToken.broadcastBall, size: height * 0.42)
                    lamps(count.strikes, of: 2, color: KboColorToken.broadcastStrike, size: height * 0.42)
                    lamps(count.outs, of: 2, color: KboColorToken.broadcastOut, size: height * 0.42)
                }
            }
        }
        .frame(height: height)
    }

    private func lamps(_ lit: Int, of total: Int, color: Color, size: CGFloat) -> some View {
        ForEach(0..<total, id: \.self) { index in
            Circle()
                .fill(index < lit ? color : palette.text.opacity(0.18))
                .frame(width: size, height: size)
        }
    }

    private var statusText: String {
        switch game.status {
        case .live:
            return game.inning.map { "\($0.number)회\($0.half == .top ? "초" : "말")" } ?? "LIVE"
        case .final:
            return "경기 종료"
        case .scheduled:
            return "경기 예정"
        case .delayed:
            return "경기 지연"
        case .cancelled:
            return "경기 취소"
        case .unknown:
            return "BALLPARK"
        }
    }

    private func names(_ lineup: TeamLineup, isBatting: Bool, height: CGFloat) -> some View {
        let row = height / 9.4
        return VStack(spacing: 0) {
            ForEach(lineup.batters, id: \.battingOrder) { batter in
                let isUp = isBatting && batter.name == game.current?.batter
                HStack(spacing: row * 0.3) {
                    Text("\(batter.battingOrder)")
                        .font(style.font(row * 0.76, .bold))
                        .foregroundStyle(isUp ? palette.text : palette.number)
                    Text(batter.name)
                        .font(.system(size: row * 0.74, weight: .bold))
                        .foregroundStyle(palette.text)
                        .fixedSize()
                    Spacer(minLength: 0)
                }
                .padding(.leading, row * 0.4)
                .frame(height: row)
                .background(isUp ? palette.batter : .clear)
            }
        }
        .frame(height: height)
        .clipped()
        .background(palette.column)
    }

    private func innings(height: CGFloat) -> some View {
        let scores = game.boxScore?.linescore ?? []
        let last = max(9, scores.map(\.inning).max() ?? 0, game.inning?.number ?? 0)
        let row = height * 0.44
        func line(_ team: Team, runs: Int, half: InningHalf, value: @escaping (InningScore) -> Int?) -> some View {
            HStack(spacing: 0) {
                Text(team.name)
                    .font(.system(size: row * 0.7, weight: .bold))
                    .foregroundStyle(palette.lineText)
                    .fixedSize()
                    .frame(width: size.width * 0.14)
                ForEach(1...last, id: \.self) { inning in
                    let isAtBat = isBatting(half) && inning == game.inning?.number
                    Text(scores.first { $0.inning == inning }.flatMap(value).map(String.init) ?? "")
                        .font(style.font(row * 0.84, .bold))
                        .foregroundStyle(palette.lineText)
                        .fixedSize()
                        // A fixed height: an empty inning's text is taller than the row and would cover the other team.
                        .frame(maxWidth: .infinity)
                        .frame(height: row)
                        .background(isAtBat ? palette.accent : .clear)
                }
                Text("\(runs)")
                    .font(style.font(row * 0.84, .heavy))
                    .foregroundStyle(palette.runs)
                    .fixedSize()
                    .frame(width: size.width * 0.1)
            }
            .monospacedDigit()
            .frame(height: row)
        }
        return VStack(spacing: 0) {
            line(game.awayTeam, runs: game.score.away, half: .top) { $0.away }
            line(game.homeTeam, runs: game.score.home, half: .bottom) { $0.home }
        }
        .frame(width: size.width, height: height)
        .background(palette.line)
    }
}
