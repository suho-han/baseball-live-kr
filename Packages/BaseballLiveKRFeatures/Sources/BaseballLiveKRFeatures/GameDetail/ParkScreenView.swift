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
        /// One end that shows further down than the rest. It takes the board's color only.
        var corner: Corner?

        struct Corner: Decodable, Equatable {
            /// Meters across from the middle of the screen.
            let left: Double
            let right: Double
            let bottom: Double
        }
    }
}

/// A park screen as it appears in the picture: its four corners, and the closest box the board's
/// text can be laid out in.
struct ParkScreenPlacement {
    /// Top left, top right, bottom right, bottom left.
    let corners: [CGPoint]
    /// The same four points for the end that shows further down.
    let lowerEnd: [CGPoint]?
    let size: CGSize
    let transform: CGAffineTransform

    init(screen: LiveBallparkArt.Manifest.Screen, in picture: CGSize) {
        let angle = screen.angle * .pi / 180
        func point(_ across: Double, _ height: Double) -> CGPoint {
            LiveBallparkProjection.point(
                x: screen.distance * sin(angle) + cos(angle) * across,
                y: screen.distance * cos(angle) - sin(angle) * across,
                z: height,
                in: picture
            )
        }
        func corners(_ left: Double, _ right: Double, bottom: Double) -> [CGPoint] {
            [point(left, screen.top), point(right, screen.top), point(right, bottom), point(left, bottom)]
        }
        let main = corners(-screen.width / 2, screen.width / 2, bottom: screen.bottom)
        lowerEnd = screen.corner.map { corners($0.left, $0.right, bottom: $0.bottom) }
        // The camera turns the screen into a slightly uneven quadrilateral. The text uses the
        // parallelogram through the middles of its sides, which is under two points off.
        let across = CGVector(
            dx: (main[1].x - main[0].x + main[2].x - main[3].x) / 2,
            dy: (main[1].y - main[0].y + main[2].y - main[3].y) / 2
        )
        let down = CGVector(
            dx: (main[3].x - main[0].x + main[2].x - main[1].x) / 2,
            dy: (main[3].y - main[0].y + main[2].y - main[1].y) / 2
        )
        let middle = CGPoint(x: main.map(\.x).reduce(0, +) / 4, y: main.map(\.y).reduce(0, +) / 4)
        let width = max(hypot(across.dx, across.dy), 1)
        let height = max(hypot(down.dx, down.dy), 1)
        self.corners = main
        size = CGSize(width: width, height: height)
        transform = CGAffineTransform(
            a: across.dx / width, b: across.dy / width, c: down.dx / height, d: down.dy / height,
            tx: middle.x - (across.dx + down.dx) / 2, ty: middle.y - (across.dy + down.dy) / 2
        )
    }
}

extension ParkScreenPlacement {
    /// The visible areas moved out a little, so no line of the rendered screen shows along the edges.
    func areas(grownBy margin: CGFloat) -> [[CGPoint]] {
        [corners, lowerEnd].compactMap { $0 }.map { area in
            zip(area, [(-1, -1), (1, -1), (1, 1), (-1, 1)]).map { corner, side in
                CGPoint(x: corner.x + margin * CGFloat(side.0), y: corner.y + margin * CGFloat(side.1))
            }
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
                        Group {
                            if game.status == .live {
                                ParkScreenBoard(game: game, style: style, size: placement.size)
                            } else {
                                ParkScreenContent(game: game, style: style, size: placement.size)
                            }
                        }
                        .frame(width: placement.size.width, height: placement.size.height)
                        .transformEffect(placement.transform)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                    .clipShape(ScreenShape(areas: placement.areas(grownBy: proxy.size.width / 1000)))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private struct ScreenShape: Shape {
        let areas: [[CGPoint]]

        func path(in rect: CGRect) -> Path {
            var path = Path()
            for area in areas {
                path.addLines(area)
                path.closeSubpath()
            }
            return path
        }
    }
}

/// The screen when no inning is being played: the two teams, the score once there is one, and the state.
private struct ParkScreenContent: View {
    let game: Game
    let style: ParkScoreboardStyle
    let size: CGSize

    private var palette: KboScoreboardPalette { style.palette }

    var body: some View {
        if size.width > size.height * 4.5 {
            strip
        } else {
            scores
        }
    }

    private var scores: some View {
        let row = min(size.height * 0.33, size.width * 0.2)
        return VStack(spacing: row * 0.1) {
            teamRow(game.awayTeam, score: game.score.away, height: row)
            teamRow(game.homeTeam, score: game.score.home, height: row)
            status(size: row * 0.53)
                .frame(height: row * 0.62)
        }
        .frame(width: size.width, height: size.height)
    }

    /// One line, for a screen with only its top edge in view.
    private var strip: some View {
        let height = size.height * 0.72
        return HStack(spacing: height * 0.4) {
            teamRow(game.awayTeam, score: game.score.away, height: height)
            teamRow(game.homeTeam, score: game.score.home, height: height)
            status(size: height * 0.66)
        }
        .frame(width: size.width, height: size.height)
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
            if game.status == .final {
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

    private func status(size: CGFloat) -> some View {
        Text(statusText)
            .font(style.font(size, .bold))
            .foregroundStyle(palette.accent)
            .fixedSize()
    }

    private var statusText: String {
        switch game.status {
        case .live: "LIVE"
        case .final: "경기 종료"
        case .scheduled: "경기 예정"
        case .delayed: "경기 지연"
        case .cancelled: "경기 취소"
        case .unknown: "BALLPARK"
        }
    }
}
