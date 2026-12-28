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

// MARK: - Inputs the game model does not carry yet

/// What the sky is doing over the park, as the artwork needs it. Built from `Game.weather`;
/// a game without weather draws the default clear night.
struct BallparkWeather: Equatable, Sendable {
    enum Sky: String, Sendable, CaseIterable {
        case clear
        case partlyCloudy
        case cloudy
        case rain
        case snow

        var isOvercast: Bool { self == .cloudy || self == .rain || self == .snow }
    }

    enum Daypart: String, Sendable, CaseIterable {
        case day
        case dusk
        case night
    }

    var sky: Sky
    var daypart: Daypart

    static let clearNight = BallparkWeather(sky: .clear, daypart: .night)

    init(sky: Sky, daypart: Daypart) {
        self.sky = sky
        self.daypart = daypart
    }

    init(_ weather: GameWeather) {
        switch weather.condition {
        case .clear: sky = .clear
        case .partlyCloudy: sky = .partlyCloudy
        case .cloudy: sky = .cloudy
        case .rain: sky = .rain
        case .snow: sky = .snow
        }
        switch weather.daylight {
        case .day: daypart = .day
        case .sunset: daypart = .dusk
        case .night: daypart = .night
        }
    }
}

enum FieldPosition: String, CaseIterable, Sendable {
    case catcher
    case firstBase
    case secondBase
    case thirdBase
    case shortstop
    case leftField
    case centerField
    case rightField

    func name(in defense: Defense?) -> String? {
        switch self {
        case .catcher: defense?.catcher
        case .firstBase: defense?.first
        case .secondBase: defense?.second
        case .thirdBase: defense?.third
        case .shortstop: defense?.short
        case .leftField: defense?.left
        case .centerField: defense?.center
        case .rightField: defense?.right
        }
    }

    /// Usual standing spot in field meters: x toward first base, y toward center field.
    var spot: (x: Double, y: Double) {
        switch self {
        case .catcher: (-4.2, -1.2)
        case .firstBase: (24.0, 33.0)
        case .secondBase: (11.5, 45.0)
        case .thirdBase: (-24.0, 33.0)
        case .shortstop: (-11.5, 45.0)
        case .leftField: (-39.0, 74.0)
        case .centerField: (0.0, 94.0)
        case .rightField: (39.0, 74.0)
        }
    }
}

extension BattedBall.Zone {
    /// Where the ball went in field meters, for infield zones the fielder who handled it.
    var infieldSpot: (x: Double, y: Double)? {
        switch self {
        case .pitcher: (0.0, 17.0)
        case .catcher: (0.0, 2.5)
        case .first: (17.5, 25.5)
        case .second: (9.5, 41.5)
        case .short: (-9.5, 41.5)
        case .third: (-17.5, 25.5)
        case .left, .leftCenter, .center, .rightCenter, .right: nil
        }
    }

    /// Degrees from straightaway center for outfield zones; negative is the left-field side.
    var outfieldAngle: Double? {
        switch self {
        case .left: -32
        case .leftCenter: -16
        case .center: 0
        case .rightCenter: 16
        case .right: 32
        case .pitcher, .catcher, .first, .second, .short, .third: nil
        }
    }

    var label: String {
        switch self {
        case .left: "좌익수 쪽"
        case .leftCenter: "좌중간"
        case .center: "중견수 쪽"
        case .rightCenter: "우중간"
        case .right: "우익수 쪽"
        case .pitcher: "투수 앞"
        case .catcher: "포수 앞"
        case .first: "1루수 쪽"
        case .second: "2루수 쪽"
        case .short: "유격수 쪽"
        case .third: "3루수 쪽"
        }
    }
}

extension BattedBall.Kind {
    var label: String {
        switch self {
        case .groundBall: "땅볼"
        case .flyBall: "뜬공"
        case .lineDrive: "직선타"
        case .infieldHit: "내야안타"
        case .single: "안타"
        case .double: "2루타"
        case .triple: "3루타"
        case .homeRun: "홈런"
        }
    }
}

/// Extra state drawn on the park. Every field is optional so the view works with today's data.
struct LiveBallparkExtras: Equatable, Sendable {
    /// Overrides `Game.weather`; used by previews and tests.
    var weather: BallparkWeather?
    /// Overrides `Game.defense` per position; used by previews and tests.
    var fielders: [FieldPosition: String] = [:]

    static let none = LiveBallparkExtras()
}

// MARK: - Projection

/// Maps field positions in meters to a point in the park image, using the camera every park shares.
///
/// Values come from the `projection` entry of the `anchors.json` that
/// `design/ballpark/build_ballpark.py` writes. Update them together with `LiveBallparkAnchors`.
enum LiveBallparkProjection {
    private static let m: [Double] = [
        0.75, 0.48553586, -0.11939406, 34.65611649,
        0.0, 0.22110015, -1.42742229, 56.9730835,
        0.0, 0.97108781, -0.23879208, 69.11338043,
        0.0, 0.97107172, -0.23878811, 69.31223297
    ]

    /// Image position as fractions of width and height, origin top-left.
    static func unitPoint(x: Double, y: Double, z: Double = 0) -> CGPoint {
        let w = m[12] * x + m[13] * y + m[14] * z + m[15]
        return CGPoint(
            x: (m[0] * x + m[1] * y + m[2] * z + m[3]) / w,
            y: (m[4] * x + m[5] * y + m[6] * z + m[7]) / w
        )
    }

    static func point(x: Double, y: Double, z: Double = 0, in size: CGSize) -> CGPoint {
        let unit = unitPoint(x: x, y: y, z: z)
        return CGPoint(x: unit.x * size.width, y: unit.y * size.height)
    }
}

// MARK: - Team colors

/// Fill and text colors for one team's boxes, tags, and crowd.
struct TeamPaint: Equatable {
    /// The club's main color: boxes, tags, and the score bug always use it.
    let fill: Color
    let text: Color
    /// Set when the two clubs' main colors are close: the club's second color, drawn as a border or
    /// bar so the two sides can still be told apart.
    let accent: Color?
    /// Color the crowd wears: the main color, or the second color when the main ones are close.
    let crowd: Color

    @MainActor
    init(fill: Color, accent: Color? = nil, crowd: Color? = nil) {
        self.fill = fill
        self.text = TeamPaintResolver.luminance(of: fill) > 0.42 ? Color.black.opacity(0.88) : Color.white
        self.accent = accent
        self.crowd = crowd ?? fill
    }
}

@MainActor
enum TeamPaintResolver {
    /// Colors closer than this read as the same team at a glance.
    static let minimumSeparation = 0.30

    /// Away and home paints. Both clubs keep their main color. When the two are close, the visitors
    /// are told apart by their own second color (as on a road uniform): their crowd wears it and
    /// their boxes get a border in it.
    static func paints(away: Team, home: Team) -> (away: TeamPaint, home: TeamPaint) {
        let homeColor = TeamColorResolver.color(forTeamID: home.id)
        let awayColor = TeamColorResolver.color(forTeamID: away.id)
        guard distance(homeColor, awayColor) < minimumSeparation else {
            return (TeamPaint(fill: awayColor), TeamPaint(fill: homeColor))
        }
        var second = TeamColorResolver.secondaryColor(forTeamID: away.id) ?? Color(white: 0.9)
        if distance(homeColor, second) < minimumSeparation {
            // The second color is close too: fall back to whichever of white and near-black is further away.
            second = luminance(of: homeColor) > 0.3 ? Color(white: 0.12) : Color(white: 0.92)
        }
        return (TeamPaint(fill: awayColor, accent: second, crowd: second), TeamPaint(fill: homeColor))
    }

    static func components(of color: Color) -> (red: Double, green: Double, blue: Double) {
        #if canImport(AppKit)
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return (1, 1, 1) }
        return (Double(rgb.redComponent), Double(rgb.greenComponent), Double(rgb.blueComponent))
        #elseif canImport(UIKit)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return (1, 1, 1) }
        return (Double(red), Double(green), Double(blue))
        #else
        return (1, 1, 1)
        #endif
    }

    static func luminance(of color: Color) -> Double {
        let rgb = components(of: color)
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
    }

    static func saturation(of color: Color) -> Double {
        let rgb = components(of: color)
        let high = max(rgb.red, rgb.green, rgb.blue)
        let low = min(rgb.red, rgb.green, rgb.blue)
        return high <= 0 ? 0 : (high - low) / high
    }

    static func distance(_ a: Color, _ b: Color) -> Double {
        let first = components(of: a)
        let second = components(of: b)
        let red = first.red - second.red
        let green = first.green - second.green
        let blue = first.blue - second.blue
        return (red * red + green * green + blue * blue).squareRoot()
    }

    static func mix(_ color: Color, with other: Color, amount: Double) -> Color {
        let first = components(of: color)
        let second = components(of: other)
        return Color(
            red: first.red + (second.red - first.red) * amount,
            green: first.green + (second.green - first.green) * amount,
            blue: first.blue + (second.blue - first.blue) * amount
        )
    }
}

// MARK: - Artwork with sky, crowd colors, and weather

/// The park image layered so one render serves every weather and every pair of teams:
/// a sky drawn in code, the park cut out along its skyline, and the two cheering sections tinted.
struct BallparkArtwork: View {
    let game: Game
    let weather: BallparkWeather?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let park = LiveBallparkArt.park(forVenue: game.venue, date: game.date)
        let key = park?.key ?? LiveBallparkArt.genericKey
        let conditions = weather ?? game.weather.map(BallparkWeather.init) ?? .clearNight
        let usesDayImage = conditions.daypart == .day && park?.hasDay == true
        let base = LiveBallparkArt.layer(key, usesDayImage ? "-day" : "")
            ?? LiveBallparkArt.layer(LiveBallparkArt.genericKey, "")

        ZStack {
            if let base {
                if park?.hasLayers == true, park?.dome != true, let ground = LiveBallparkArt.layer(key, "-ground") {
                    BallparkSkyView(weather: conditions)
                    toned(fill(base), for: conditions, usesDayImage: usesDayImage)
                        .mask { fill(ground).luminanceToAlpha() }
                } else {
                    fill(base)
                }

                crowdTint(key: key, homeSide: park?.homeSideByTeam?[game.homeTeam.id] ?? park?.homeSide ?? "first")

                if let screens = park?.screens {
                    ParkScreensOverlay(game: game, screens: screens)
                }

                if conditions.sky == .rain || conditions.sky == .snow, park?.dome != true {
                    BallparkRainView(isSnow: conditions.sky == .snow, isAnimated: reduceMotion == false)
                }
            } else {
                KboColorToken.broadcastTurf
            }
        }
    }

    private func fill(_ image: Image) -> some View {
        image
            .resizable()
            .interpolation(.high)
            .scaledToFill()
    }

    /// Nudges the park's light toward the weather so it does not look pasted under a different sky.
    @ViewBuilder
    private func toned(_ content: some View, for weather: BallparkWeather, usesDayImage: Bool) -> some View {
        let tint: (color: Color, amount: Double) = {
            switch (weather.daypart, weather.sky) {
            case (_, .rain): (Color(red: 0.30, green: 0.40, blue: 0.55), 0.22)
            case (_, .snow): (Color(red: 0.78, green: 0.84, blue: 0.92), 0.20)
            case (.dusk, _): (Color(red: 1.0, green: 0.56, blue: 0.28), 0.18)
            case (_, .cloudy): (Color(red: 0.55, green: 0.58, blue: 0.62), 0.14)
            default: (Color.clear, 0)
            }
        }()
        // A night render under a day sky: lift it, since no daylight image exists for this park.
        let lift = weather.daypart == .day && usesDayImage == false ? 0.10 : 0.0

        content
            .saturation(weather.sky.isOvercast ? 0.80 : 1.0)
            .brightness(lift - (weather.sky == .rain ? 0.04 : 0.0))
            .overlay { tint.color.opacity(tint.amount).blendMode(.softLight) }
    }

    @ViewBuilder
    private func crowdTint(key: String, homeSide: String) -> some View {
        let paints = TeamPaintResolver.paints(away: game.awayTeam, home: game.homeTeam)
        let homeSuffix = homeSide == "third" ? "-seats-third" : "-seats-first"
        let awaySuffix = homeSide == "third" ? "-seats-first" : "-seats-third"

        if let homeMask = LiveBallparkArt.layer(key, homeSuffix) {
            tintLayer(paints.home.crowd, mask: homeMask)
        }
        if let awayMask = LiveBallparkArt.layer(key, awaySuffix) {
            tintLayer(paints.away.crowd, mask: awayMask)
        }
    }

    /// Recolors the spectators under the mask. Colorful teams replace the hue and keep the shading;
    /// black, white, and gray teams have no hue to give, so they are laid on as a wash instead.
    @ViewBuilder
    private func tintLayer(_ color: Color, mask: Image) -> some View {
        let isNeutral = TeamPaintResolver.saturation(of: color) < 0.2
        ZStack {
            if isNeutral {
                color.opacity(0.55)
            } else {
                // Mostly hue, so seat rows and shading still show through the crowd.
                color.opacity(0.8).blendMode(.color)
                color.opacity(0.12)
            }
        }
        .compositingGroup()
        .mask { fill(mask).luminanceToAlpha() }
        .blendMode(isNeutral ? .normal : .normal)
    }
}

/// Sky gradient with stars or cloud bands, drawn in code so no extra images are needed per weather.
struct BallparkSkyView: View {
    let weather: BallparkWeather

    var body: some View {
        Canvas { context, size in
            // Only the top of the frame is sky; the gradient is squeezed into that band.
            let band = CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.30)
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(
                    Gradient(colors: colors),
                    startPoint: CGPoint(x: 0, y: band.minY),
                    endPoint: CGPoint(x: 0, y: band.maxY * 0.55)
                )
            )

            var generator = SeededGenerator(seed: 11)
            if weather.sky == .clear, weather.daypart == .night {
                for _ in 0..<70 {
                    let x = Double.random(in: 0...1, using: &generator) * size.width
                    let y = Double.random(in: 0...1, using: &generator) * band.maxY * 0.5
                    let radius = Double.random(in: 0.4...1.1, using: &generator)
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 2)),
                        with: .color(.white.opacity(Double.random(in: 0.35...0.9, using: &generator)))
                    )
                }
            }

            if weather.sky != .clear {
                context.addFilter(.blur(radius: size.width * 0.018))
                for _ in 0..<(weather.sky == .partlyCloudy ? 6 : 16) {
                    let width = Double.random(in: 0.18...0.42, using: &generator) * size.width
                    let x = Double.random(in: -0.1...0.9, using: &generator) * size.width
                    let y = Double.random(in: -0.02...0.16, using: &generator) * size.height
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: width, height: width * 0.16)),
                        with: .color(cloudColor.opacity(Double.random(in: 0.25...0.6, using: &generator)))
                    )
                }
            }
        }
    }

    private var colors: [Color] {
        switch (weather.daypart, weather.sky) {
        case (.night, .clear): [Color(red: 0.02, green: 0.04, blue: 0.11), Color(red: 0.09, green: 0.14, blue: 0.30)]
        case (.night, .partlyCloudy): [Color(red: 0.03, green: 0.05, blue: 0.12), Color(red: 0.11, green: 0.15, blue: 0.29)]
        case (.night, .cloudy): [Color(red: 0.10, green: 0.12, blue: 0.17), Color(red: 0.24, green: 0.25, blue: 0.30)]
        case (.night, .rain): [Color(red: 0.06, green: 0.08, blue: 0.11), Color(red: 0.17, green: 0.19, blue: 0.23)]
        case (.night, .snow): [Color(red: 0.14, green: 0.16, blue: 0.21), Color(red: 0.30, green: 0.32, blue: 0.37)]
        case (.dusk, .clear), (.dusk, .partlyCloudy):
            [Color(red: 0.10, green: 0.15, blue: 0.36), Color(red: 0.55, green: 0.32, blue: 0.48), Color(red: 0.93, green: 0.55, blue: 0.30)]
        case (.dusk, .cloudy): [Color(red: 0.20, green: 0.21, blue: 0.30), Color(red: 0.46, green: 0.36, blue: 0.40), Color(red: 0.72, green: 0.50, blue: 0.38)]
        case (.dusk, .rain), (.dusk, .snow): [Color(red: 0.13, green: 0.15, blue: 0.20), Color(red: 0.30, green: 0.29, blue: 0.32)]
        case (.day, .clear), (.day, .partlyCloudy): [Color(red: 0.22, green: 0.50, blue: 0.86), Color(red: 0.66, green: 0.82, blue: 0.95)]
        case (.day, .cloudy): [Color(red: 0.55, green: 0.60, blue: 0.65), Color(red: 0.78, green: 0.80, blue: 0.83)]
        case (.day, .rain): [Color(red: 0.36, green: 0.40, blue: 0.44), Color(red: 0.56, green: 0.59, blue: 0.62)]
        case (.day, .snow): [Color(red: 0.62, green: 0.66, blue: 0.70), Color(red: 0.82, green: 0.84, blue: 0.86)]
        }
    }

    private var cloudColor: Color {
        switch weather.daypart {
        case .day: weather.sky == .rain ? Color(white: 0.42) : Color(white: 0.95)
        case .dusk: Color(red: 0.62, green: 0.46, blue: 0.46)
        case .night: Color(red: 0.36, green: 0.37, blue: 0.42)
        }
    }
}

#if canImport(AppKit)
/// Whether any of the app's own windows can be seen: false while they are all covered, minimized,
/// closed, or on another desktop. Kept app-wide because the artwork is composited off screen,
/// where a probe view does not hear about its window.
@MainActor
final class WindowVisibilityMonitor: ObservableObject {
    static let shared = WindowVisibilityMonitor()
    @Published private(set) var isOnScreen = true
    private var observers: [NSObjectProtocol] = []

    private init() {
        let names = [
            NSWindow.didChangeOcclusionStateNotification, NSWindow.didMiniaturizeNotification,
            NSWindow.didDeminiaturizeNotification, NSWindow.willCloseNotification, NSWindow.didBecomeKeyNotification
        ]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // After the current event, so a closing window is already gone from the list.
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.refresh() } }
            }
        }
        refresh()
    }

    private func refresh() {
        let visible = NSApplication.shared.windows.contains { window in
            // The menu bar item is a window too, and is always on screen.
            !String(describing: type(of: window)).contains("StatusBar")
                && window.isVisible && !window.isMiniaturized && window.occlusionState.contains(.visible)
        }
        if visible != isOnScreen { isOnScreen = visible }
    }
}
#endif

/// Falling rain or snow over the whole frame. Still when motion is reduced.
struct BallparkRainView: View {
    var isSnow = false
    let isAnimated: Bool
    #if !canImport(AppKit)
    @Environment(\.scenePhase) private var scenePhase
    #endif
    #if canImport(AppKit)
    @ObservedObject private var visibility = WindowVisibilityMonitor.shared
    #endif

    var body: some View {
        if isAnimated {
            // 20 frames a second: in a real window 30 cost about 16% of a core, and falling rain reads the same.
            // The app stays open for a whole game, so nothing is drawn while nobody can see it.
            TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: isPaused)) { timeline in
                streaks(phase: timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            streaks(phase: 0)
        }
    }

    private var isPaused: Bool {
        #if canImport(AppKit)
        // The windows' own state, not the scene phase: a view hosted outside a SwiftUI scene never leaves `.background`.
        return !visibility.isOnScreen
        #else
        return scenePhase == .background
        #endif
    }

    private func streaks(phase: TimeInterval) -> some View {
        Canvas { context, size in
            var generator = SeededGenerator(seed: 29)
            for _ in 0..<220 {
                let x = Double.random(in: -0.05...1.05, using: &generator)
                let start = Double.random(in: 0...1, using: &generator)
                let speed = Double.random(in: 0.9...1.5, using: &generator) * (isSnow ? 0.12 : 1.0)
                let length = Double.random(in: 0.025...0.055, using: &generator) * size.height
                let y = (start + phase * speed).truncatingRemainder(dividingBy: 1.0) * (size.height + length) - length
                if isSnow {
                    let radius = Double.random(in: 0.9...2.2, using: &generator)
                    let drift = sin(phase * 0.8 + start * 20) * 6
                    context.fill(
                        Path(ellipseIn: CGRect(x: x * size.width + drift, y: y, width: radius * 2, height: radius * 2)),
                        with: .color(.white.opacity(Double.random(in: 0.45...0.9, using: &generator)))
                    )
                    continue
                }
                var path = Path()
                path.move(to: CGPoint(x: x * size.width, y: y))
                path.addLine(to: CGPoint(x: x * size.width - length * 0.18, y: y + length))
                context.stroke(path, with: .color(.white.opacity(Double.random(in: 0.10...0.28, using: &generator))), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Small deterministic generator so stars, clouds, and rain sit in the same place on every redraw.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &* 0x9E3779B97F4A7C15 | 1
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

// MARK: - Batted ball

enum BattedBallPath {
    struct Flight {
        let angle: Double
        let distance: Double
        let apex: Double
    }

    /// Landing spot and height for a batted ball, sized to this park's fence.
    /// `nil` when the play-by-play did not say where the ball went or what it was, or it went foul.
    static func flight(for ball: BattedBall, fence: [[Double]]?) -> Flight? {
        guard let zone = ball.zone, let kind = ball.kind, ball.isFoul == false else { return nil }

        if let spot = zone.infieldSpot {
            let angle = atan2(spot.x, spot.y) * 180 / .pi
            let distance = (spot.x * spot.x + spot.y * spot.y).squareRoot()
            switch kind {
            case .flyBall: return Flight(angle: angle, distance: distance, apex: 19)
            case .lineDrive: return Flight(angle: angle, distance: distance, apex: 3.2)
            default: return Flight(angle: angle, distance: ball.isBunt ? min(distance, 9) : distance, apex: 0.5)
            }
        }

        guard var angle = zone.outfieldAngle else { return nil }
        // Triples run to the gaps and corners rather than straight at a fielder.
        if kind == .triple {
            angle += angle < 0 ? -5 : (angle > 0 ? 5 : 9)
        }
        let wall = fenceDistance(at: angle, fence: fence)
        switch kind {
        case .groundBall:
            return Flight(angle: angle, distance: 58, apex: 0.5)
        case .infieldHit:
            return Flight(angle: angle, distance: 36, apex: 0.8)
        case .lineDrive:
            return Flight(angle: angle, distance: 70, apex: 5)
        case .flyBall:
            return Flight(angle: angle, distance: wall.distance * 0.78, apex: 27)
        case .single:
            return Flight(angle: angle, distance: 66, apex: 8)
        case .double:
            return Flight(angle: angle, distance: wall.distance - 7, apex: 15)
        case .triple:
            return Flight(angle: angle, distance: wall.distance - 2.5, apex: 13)
        case .homeRun:
            let distance = max(wall.distance + 8, Double(ball.distanceMeters ?? 0), wall.distance + 14)
            // High enough to clear this park's wall at the point where the ball crosses it.
            let crossing = wall.distance / distance
            let needed = (wall.height + 4) / (4 * crossing * (1 - crossing))
            return Flight(angle: angle, distance: distance, apex: max(28, needed))
        }
    }

    /// Fence distance and wall height at an angle, from the park's table or a typical park.
    static func fenceDistance(at angle: Double, fence: [[Double]]?) -> (distance: Double, height: Double) {
        guard let fence, fence.count > 1 else {
            return (100 + 22 * cos(2 * angle * .pi / 180), 3.4)
        }
        let clamped = min(max(angle, fence[0][0]), fence[fence.count - 1][0])
        for (lower, upper) in zip(fence, fence.dropFirst()) where clamped >= lower[0] && clamped <= upper[0] {
            let t = upper[0] == lower[0] ? 0 : (clamped - lower[0]) / (upper[0] - lower[0])
            return (lower[1] + (upper[1] - lower[1]) * t, max(lower[2], upper[2]))
        }
        return (fence[0][1], fence[0][2])
    }

    static func point(of flight: Flight, at t: Double, grounded: Bool = false) -> (x: Double, y: Double, z: Double) {
        let radians = flight.angle * .pi / 180
        let travelled = flight.distance * t
        return (
            travelled * sin(radians),
            travelled * cos(radians),
            grounded ? 0 : 4 * flight.apex * t * (1 - t) + 1.0 * (1 - t)
        )
    }
}

/// The flight of the last batted ball: an arc in the air, its track along the ground, and where it came down.
struct BattedBallOverlay: View {
    let ball: BattedBall
    let fence: [[Double]]?
    let scale: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Starts complete so a still render (or reduced motion) shows the whole path.
    @State private var progress: CGFloat = 1

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if let flight = BattedBallPath.flight(for: ball, fence: fence) {
                drawing(flight, in: size)
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .onAppear { play() }
        .onChange(of: ball) { play() }
    }

    private var label: String {
        [ball.zone?.label, ball.kind?.label].compactMap { $0 }.joined(separator: " ")
    }

    private func drawing(_ flight: BattedBallPath.Flight, in size: CGSize) -> some View {
        let landing = BattedBallPath.point(of: flight, at: 1, grounded: true)
        let landingPoint = LiveBallparkProjection.point(x: landing.x, y: landing.y, in: size)

        return ZStack {
                path(flight, grounded: true, in: size)
                    .trim(from: 0, to: progress)
                    .stroke(Color.black.opacity(0.35), style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, dash: [2, 5]))

                path(flight, grounded: false, in: size)
                    .trim(from: 0, to: progress)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2.6 * scale, lineCap: .round))
                    .shadow(color: Color.white.opacity(0.8), radius: 3 * scale)

                Group {
                    Ellipse()
                        .strokeBorder(Color.white, lineWidth: 1.6 * scale)
                        .frame(width: 18 * scale, height: 8 * scale)
                        .position(landingPoint)

                    Text(label)
                        .font(.system(size: 11 * scale, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.88))
                        .padding(.horizontal, 6 * scale)
                        .frame(height: 19 * scale)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: LiveBallparkStyle.tagRadius))
                        .fixedSize()
                        .position(x: landingPoint.x, y: landingPoint.y - 16 * scale)
                }
                .opacity(progress >= 1 ? 1 : 0)
        }
    }

    private func play() {
        guard reduceMotion == false else {
            progress = 1
            return
        }
        progress = 0
        withAnimation(.easeOut(duration: 1.1)) {
            progress = 1
        }
    }

    private func path(_ flight: BattedBallPath.Flight, grounded: Bool, in size: CGSize) -> Path {
        var path = Path()
        for step in 0...48 {
            let position = BattedBallPath.point(of: flight, at: Double(step) / 48, grounded: grounded)
            let point = LiveBallparkProjection.point(x: position.x, y: position.y, z: position.z, in: size)
            if step == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }
}
