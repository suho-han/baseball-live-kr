import Foundation

public struct Game: Identifiable, Sendable, Equatable, Hashable {
    public let id: String
    public let date: String
    public let venue: String?
    public let weather: GameWeather?
    public let startTime: Date?
    public let broadcastChannels: [String]
    public let homepageLinks: HomepageLinks?
    public let pitcherDecisions: PitcherDecisions?
    public let status: GameStatus
    public let starterStatus: StarterStatus
    public let awayTeam: Team
    public let homeTeam: Team
    public let score: Score
    public let inning: InningState?
    public let count: CountState?
    public let bases: BasesState?
    public let runners: BaseRunners?
    public let defense: Defense?
    public let lineups: TeamLineups?
    public let current: CurrentMatchup?
    public let probablePitchers: ProbablePitchers
    public let recentPlay: String?
    public let playLog: PlayLog?
    public let teamRecords: TeamRecords?
    public let boxScore: BoxScore?
    public let lineupPreview: LineupPreview?
    public let analysis: TeamAnalysis?
    public let sourceMeta: SourceMeta

    public init(
        id: String,
        date: String,
        venue: String?,
        weather: GameWeather? = nil,
        startTime: Date?,
        broadcastChannels: [String] = [],
        homepageLinks: HomepageLinks? = nil,
        pitcherDecisions: PitcherDecisions? = nil,
        status: GameStatus,
        starterStatus: StarterStatus = .ready,
        awayTeam: Team,
        homeTeam: Team,
        score: Score,
        inning: InningState?,
        count: CountState?,
        bases: BasesState?,
        runners: BaseRunners? = nil,
        defense: Defense? = nil,
        lineups: TeamLineups? = nil,
        current: CurrentMatchup?,
        probablePitchers: ProbablePitchers,
        recentPlay: String?,
        playLog: PlayLog? = nil,
        teamRecords: TeamRecords? = nil,
        boxScore: BoxScore? = nil,
        lineupPreview: LineupPreview? = nil,
        analysis: TeamAnalysis? = nil,
        sourceMeta: SourceMeta
    ) {
        self.id = id
        self.date = date
        self.venue = venue
        self.weather = weather
        self.startTime = startTime
        self.broadcastChannels = broadcastChannels
        self.homepageLinks = homepageLinks
        self.pitcherDecisions = pitcherDecisions
        self.status = status
        self.starterStatus = starterStatus
        self.awayTeam = awayTeam
        self.homeTeam = homeTeam
        self.score = score
        self.inning = inning
        self.count = count
        self.bases = bases
        self.runners = runners
        self.defense = defense
        self.lineups = lineups
        self.current = current
        self.probablePitchers = probablePitchers
        self.recentPlay = recentPlay
        self.playLog = playLog
        self.teamRecords = teamRecords
        self.boxScore = boxScore
        self.lineupPreview = lineupPreview
        self.analysis = analysis
        self.sourceMeta = sourceMeta
    }
}

public struct Team: Sendable, Equatable, Hashable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct Score: Sendable, Equatable, Hashable {
    public let away: Int
    public let home: Int

    public init(away: Int, home: Int) {
        self.away = away
        self.home = home
    }
}

public struct InningState: Sendable, Equatable, Hashable {
    public let number: Int
    public let half: InningHalf

    public init(number: Int, half: InningHalf) {
        self.number = number
        self.half = half
    }
}

public struct CountState: Sendable, Equatable, Hashable {
    public let balls: Int
    public let strikes: Int
    public let outs: Int

    public init(balls: Int, strikes: Int, outs: Int) {
        self.balls = balls
        self.strikes = strikes
        self.outs = outs
    }
}

public struct BasesState: Codable, Sendable, Equatable, Hashable {
    public let first: Bool
    public let second: Bool
    public let third: Bool

    public init(first: Bool, second: Bool, third: Bool) {
        self.first = first
        self.second = second
        self.third = third
    }
}

public struct CurrentMatchup: Sendable, Equatable, Hashable {
    public let batter: String?
    public let pitcher: String?
    public let batterId: String?
    public let pitcherId: String?
    public let batterSeason: BatterSeason?
    public let pitcherSeason: PitcherSeason?
    /// Sent only while a runner is on second or third.
    public let scoringPosition: ScoringPositionNote?
    /// This batter against this pitcher; nil until at least one plate appearance is stored.
    public let matchup: MatchupRecord?

    public init(
        batter: String?,
        pitcher: String?,
        batterId: String? = nil,
        pitcherId: String? = nil,
        batterSeason: BatterSeason? = nil,
        pitcherSeason: PitcherSeason? = nil,
        scoringPosition: ScoringPositionNote? = nil,
        matchup: MatchupRecord? = nil
    ) {
        self.batter = batter
        self.pitcher = pitcher
        self.batterId = batterId
        self.pitcherId = pitcherId
        self.batterSeason = batterSeason
        self.pitcherSeason = pitcherSeason
        self.scoringPosition = scoringPosition
        self.matchup = matchup
    }
}

/// The batter's average with runners in scoring position, against the season average.
public struct ScoringPositionNote: Sendable, Equatable, Hashable {
    public enum Comparison: String, Sendable, Equatable, Hashable {
        case higher
        case lower
    }

    public let avg: Double
    public let seasonAvg: Double?
    /// Set only when the gap from the season average is worth pointing out.
    public let comparedToSeason: Comparison?

    public init(avg: Double, seasonAvg: Double? = nil, comparedToSeason: Comparison? = nil) {
        self.avg = avg
        self.seasonAvg = seasonAvg
        self.comparedToSeason = comparedToSeason
    }
}

/// One batter against one pitcher. Samples are small, so show the plate appearances with the average.
public struct MatchupRecord: Sendable, Equatable, Hashable {
    public let plateAppearances: Int
    public let atBats: Int
    public let hits: Int
    public let doubles: Int
    public let triples: Int
    public let homeRuns: Int
    public let walks: Int
    public let hitByPitch: Int
    public let strikeouts: Int
    public let avg: Double?
    public let games: Int?
    /// First and last game counted, `yyyyMMdd`. Only stored games count, so this is not a career record.
    public let from: String?
    public let to: String?
    /// Newest first.
    public let recent: [MatchupPlateAppearance]

    public init(
        plateAppearances: Int, atBats: Int, hits: Int, doubles: Int = 0, triples: Int = 0, homeRuns: Int = 0,
        walks: Int = 0, hitByPitch: Int = 0, strikeouts: Int = 0, avg: Double? = nil,
        games: Int? = nil, from: String? = nil, to: String? = nil, recent: [MatchupPlateAppearance] = []
    ) {
        self.games = games
        self.from = from
        self.to = to
        self.recent = recent
        self.plateAppearances = plateAppearances
        self.atBats = atBats
        self.hits = hits
        self.doubles = doubles
        self.triples = triples
        self.homeRuns = homeRuns
        self.walks = walks
        self.hitByPitch = hitByPitch
        self.strikeouts = strikeouts
        self.avg = avg
    }
}

/// One stored result between the batter and the pitcher.
public struct MatchupPlateAppearance: Sendable, Equatable, Hashable {
    /// `yyyyMMdd`.
    public let date: String
    public let inning: InningState
    public let text: String

    public init(date: String, inning: InningState, text: String) {
        self.date = date
        self.inning = inning
        self.text = text
    }
}

/// A batter's season line. Every value is optional: the backend sends what it has.
public struct BatterSeason: Sendable, Equatable, Hashable {
    public let season: Int?
    /// `yyyy-MM-dd` or `yyyyMMdd` day the numbers were collected.
    public let asOf: String?
    public let games: Int?
    public let atBats: Int?
    public let hits: Int?
    public let homeRuns: Int?
    public let rbi: Int?
    public let avg: Double?
    public let obp: Double?
    public let slg: Double?
    public let ops: Double?
    public let plateAppearances: Int?
    public let scoringPositionAvg: Double?
    public let pinchHitAvg: Double?

    public init(
        season: Int? = nil, asOf: String? = nil, games: Int? = nil, atBats: Int? = nil, hits: Int? = nil,
        homeRuns: Int? = nil, rbi: Int? = nil, avg: Double? = nil, obp: Double? = nil, slg: Double? = nil, ops: Double? = nil,
        plateAppearances: Int? = nil, scoringPositionAvg: Double? = nil, pinchHitAvg: Double? = nil
    ) {
        self.plateAppearances = plateAppearances
        self.scoringPositionAvg = scoringPositionAvg
        self.pinchHitAvg = pinchHitAvg
        self.season = season
        self.asOf = asOf
        self.games = games
        self.atBats = atBats
        self.hits = hits
        self.homeRuns = homeRuns
        self.rbi = rbi
        self.avg = avg
        self.obp = obp
        self.slg = slg
        self.ops = ops
    }
}

/// A pitcher's season line. Every value is optional: the backend sends what it has.
public struct PitcherSeason: Sendable, Equatable, Hashable {
    public let season: Int?
    /// `yyyy-MM-dd` or `yyyyMMdd` day the numbers were collected.
    public let asOf: String?
    public let games: Int?
    public let wins: Int?
    public let losses: Int?
    public let saves: Int?
    public let holds: Int?
    /// Innings pitched counted in outs: 157 is 52⅓ innings.
    public let inningsPitchedOuts: Int?
    public let strikeouts: Int?
    public let era: Double?
    public let whip: Double?
    public let strikeoutsPerNine: Double?
    public let walksPerNine: Double?
    public let opponentOps: Double?

    public init(
        season: Int? = nil, asOf: String? = nil, games: Int? = nil, wins: Int? = nil, losses: Int? = nil,
        saves: Int? = nil, holds: Int? = nil, inningsPitchedOuts: Int? = nil, strikeouts: Int? = nil,
        era: Double? = nil, whip: Double? = nil,
        strikeoutsPerNine: Double? = nil, walksPerNine: Double? = nil, opponentOps: Double? = nil
    ) {
        self.strikeoutsPerNine = strikeoutsPerNine
        self.walksPerNine = walksPerNine
        self.opponentOps = opponentOps
        self.season = season
        self.asOf = asOf
        self.games = games
        self.wins = wins
        self.losses = losses
        self.saves = saves
        self.holds = holds
        self.inningsPitchedOuts = inningsPitchedOuts
        self.strikeouts = strikeouts
        self.era = era
        self.whip = whip
    }
}

public struct ProbablePitchers: Sendable, Equatable, Hashable {
    public let away: ProbablePitcher
    public let home: ProbablePitcher

    public init(away: ProbablePitcher, home: ProbablePitcher) {
        self.away = away
        self.home = home
    }
}

public struct ProbablePitcher: Sendable, Equatable, Hashable {
    public let name: String?
    public let record: PitcherSeasonSummary?

    public init(name: String?, record: PitcherSeasonSummary? = nil) {
        self.name = name
        self.record = record
    }
}

public struct PitcherSeasonSummary: Sendable, Equatable, Hashable {
    public let wins: Int?
    public let losses: Int?
    public let era: Double?
    public let whip: Double?

    public init(wins: Int?, losses: Int?, era: Double?, whip: Double?) {
        self.wins = wins
        self.losses = losses
        self.era = era
        self.whip = whip
    }
}

public struct HomepageLinks: Sendable, Equatable, Hashable {
    public let gameCenter: String?
    public let preview: String?
    public let review: String?
    public let highlight: String?

    public init(gameCenter: String? = nil, preview: String? = nil, review: String? = nil, highlight: String? = nil) {
        self.gameCenter = gameCenter
        self.preview = preview
        self.review = review
        self.highlight = highlight
    }
}

public struct PitcherDecisions: Sendable, Equatable, Hashable {
    public let win: String?
    public let loss: String?
    public let save: String?

    public init(win: String? = nil, loss: String? = nil, save: String? = nil) {
        self.win = win
        self.loss = loss
        self.save = save
    }
}

public struct TeamRecords: Sendable, Equatable, Hashable {
    public let away: TeamRecordSummary?
    public let home: TeamRecordSummary?

    public init(away: TeamRecordSummary?, home: TeamRecordSummary?) {
        self.away = away
        self.home = home
    }
}

public struct TeamRecordSummary: Sendable, Equatable, Hashable {
    public let wins: Int
    public let losses: Int
    public let draws: Int
    public let rank: Int?
    public let streak: String?

    public init(wins: Int, losses: Int, draws: Int, rank: Int? = nil, streak: String? = nil) {
        self.wins = wins
        self.losses = losses
        self.draws = draws
        self.rank = rank
        self.streak = streak
    }
}

public struct BoxScore: Sendable, Equatable, Hashable {
    public let away: TeamBoxScore
    public let home: TeamBoxScore
    public let linescore: [InningScore]

    public init(away: TeamBoxScore, home: TeamBoxScore, linescore: [InningScore] = []) {
        self.away = away
        self.home = home
        self.linescore = linescore
    }
}

public struct TeamBoxScore: Sendable, Equatable, Hashable {
    public let runs: Int
    public let hits: Int?
    public let errors: Int?
    public let walks: Int?

    public init(runs: Int, hits: Int? = nil, errors: Int? = nil, walks: Int? = nil) {
        self.runs = runs
        self.hits = hits
        self.errors = errors
        self.walks = walks
    }
}

public struct InningScore: Sendable, Equatable, Hashable, Identifiable {
    public let inning: Int
    public let away: Int?
    public let home: Int?

    public var id: Int { inning }

    public init(inning: Int, away: Int?, home: Int?) {
        self.inning = inning
        self.away = away
        self.home = home
    }
}

public struct LineupPreview: Sendable, Equatable, Hashable {
    public let away: [String]
    public let home: [String]

    public init(away: [String] = [], home: [String] = []) {
        self.away = away
        self.home = home
    }
}

public struct TeamAnalysis: Sendable, Equatable, Hashable {
    public let awaySummary: String?
    public let homeSummary: String?
    public let keyPoints: [String]
    /// How the text was made. `nil` when the backend does not say.
    public let origin: AnalysisOrigin?
    public let basis: [AnalysisBasis]

    public init(
        awaySummary: String? = nil,
        homeSummary: String? = nil,
        keyPoints: [String] = [],
        origin: AnalysisOrigin? = nil,
        basis: [AnalysisBasis] = []
    ) {
        self.awaySummary = awaySummary
        self.homeSummary = homeSummary
        self.keyPoints = keyPoints
        self.origin = origin
        self.basis = basis
    }
}

public enum AnalysisOrigin: String, Sendable, Equatable, Hashable {
    /// Template text the backend builds from recorded stats, not an official KBO article.
    case rule
}

public enum AnalysisBasis: String, Sendable, Equatable, Hashable {
    case currentSeason
    case previousSeason
}

public struct SourceMeta: Sendable, Equatable, Hashable {
    public let rawStatusCode: String?
    public let rawTopBottomCode: String?
    public let fetchedAt: String

    public init(rawStatusCode: String?, rawTopBottomCode: String?, fetchedAt: String) {
        self.rawStatusCode = rawStatusCode
        self.rawTopBottomCode = rawTopBottomCode
        self.fetchedAt = fetchedAt
    }
}

public enum GameStatus: String, Codable, Sendable, Equatable, Hashable {
    case scheduled
    case live
    case final
    case delayed
    case cancelled
    case unknown
}

public enum StarterStatus: String, Codable, Sendable, Equatable, Hashable {
    case ready
    case missing
    case notDue
}

public enum InningHalf: String, Sendable, Equatable, Hashable {
    case top
    case bottom
}

public struct BaseRunners: Sendable, Equatable, Hashable {
    public let first: BaseRunner?
    public let second: BaseRunner?
    public let third: BaseRunner?

    public init(first: BaseRunner? = nil, second: BaseRunner? = nil, third: BaseRunner? = nil) {
        self.first = first
        self.second = second
        self.third = third
    }
}

public struct BaseRunner: Sendable, Equatable, Hashable {
    public let battingOrder: Int
    /// Nil when the live text does not prove who the runner is.
    public let name: String?

    public init(battingOrder: Int, name: String?) {
        self.battingOrder = battingOrder
        self.name = name
    }
}

/// Fielders of the team not batting. Nil where the live text does not settle who holds the position.
public struct Defense: Sendable, Equatable, Hashable {
    /// Matches `Game.awayTeam.id` or `Game.homeTeam.id`.
    public let teamId: String?
    public let pitcher: String?
    public let catcher: String?
    public let first: String?
    public let second: String?
    public let third: String?
    public let short: String?
    public let left: String?
    public let center: String?
    public let right: String?

    public init(
        teamId: String? = nil,
        pitcher: String? = nil,
        catcher: String? = nil,
        first: String? = nil,
        second: String? = nil,
        third: String? = nil,
        short: String? = nil,
        left: String? = nil,
        center: String? = nil,
        right: String? = nil
    ) {
        self.teamId = teamId
        self.pitcher = pitcher
        self.catcher = catcher
        self.first = first
        self.second = second
        self.third = third
        self.short = short
        self.left = left
        self.center = center
        self.right = right
    }
}

/// Batting orders as the official box score lists them right now. A side is `nil` when its table can't be read.
public struct TeamLineups: Sendable, Equatable, Hashable {
    public let away: TeamLineup?
    public let home: TeamLineup?

    public init(away: TeamLineup? = nil, home: TeamLineup? = nil) {
        self.away = away
        self.home = home
    }
}

public struct TeamLineup: Sendable, Equatable, Hashable {
    /// Nine batters, first to ninth.
    public let batters: [LineupBatter]
    public let pitcher: LineupPitcher?

    public init(batters: [LineupBatter], pitcher: LineupPitcher? = nil) {
        self.batters = batters
        self.pitcher = pitcher
    }
}

public struct LineupBatter: Sendable, Equatable, Hashable {
    public let battingOrder: Int
    /// KBO's code: `1` to `9`, `D`, or `H`.
    public let position: String
    public let name: String
    /// Today's at-bats and hits.
    public let atBats: Int?
    public let hits: Int?
    /// Today's results, first plate appearance first. Nil when the backend could not settle them.
    public let results: [String]?

    public init(battingOrder: Int, position: String, name: String, atBats: Int? = nil, hits: Int? = nil, results: [String]? = nil) {
        self.results = results
        self.battingOrder = battingOrder
        self.position = position
        self.name = name
        self.atBats = atBats
        self.hits = hits
    }

    /// "SS", "DH". Codes KBO may add later are shown as they come.
    public var positionLabel: String {
        switch position {
        case "1": "P"
        case "2": "C"
        case "3": "1B"
        case "4": "2B"
        case "5": "3B"
        case "6": "SS"
        case "7": "LF"
        case "8": "CF"
        case "9": "RF"
        case "D": "DH"
        case "H": "PH"
        default: position
        }
    }
}

public struct LineupPitcher: Sendable, Equatable, Hashable {
    public let name: String
    /// Thrown today.
    public let pitches: Int?
    public let strikeouts: Int?

    public init(name: String, pitches: Int? = nil, strikeouts: Int? = nil) {
        self.name = name
        self.pitches = pitches
        self.strikeouts = strikeouts
    }
}
