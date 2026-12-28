import Foundation

public struct TodayGamesResponseDTO: Decodable, Sendable {
    public let date: String
    public let games: [GameDTO]

    public init(date: String, games: [GameDTO]) {
        self.date = date
        self.games = games
    }
}

public struct GameDetailResponseDTO: Decodable, Sendable {
    public let date: String
    public let game: GameDTO?

    public init(date: String, game: GameDTO?) {
        self.date = date
        self.game = game
    }
}

public struct GameDTO: Decodable, Identifiable, Sendable {
    public let gameId: String
    public let date: String
    public let venue: String?
    public let weather: GameWeatherDTO?
    public let startTime: String?
    public let broadcastChannels: [String]?
    public let homepageLinks: HomepageLinksDTO?
    public let pitcherDecisions: PitcherDecisionsDTO?
    public let status: GameStatusDTO
    public let starterStatus: StarterStatusDTO?
    public let awayTeam: TeamDTO
    public let homeTeam: TeamDTO
    public let score: ScoreDTO
    public let inning: InningDTO?
    public let count: CountDTO?
    public let bases: BasesDTO?
    public let runners: BaseRunnersDTO?
    public let defense: DefenseDTO?
    public let lineups: TeamLineupsDTO?
    public let current: CurrentMatchupDTO?
    public let probablePitchers: ProbablePitchersDTO
    public let recentPlay: String?
    public let playLog: PlayLogDTO?
    public let teamRecords: TeamRecordsDTO?
    public let boxScore: BoxScoreDTO?
    public let lineupPreview: LineupPreviewDTO?
    public let analysis: TeamAnalysisDTO?
    public let sourceMeta: SourceMetaDTO

    public var id: String { gameId }

    public init(
        gameId: String,
        date: String,
        venue: String?,
        weather: GameWeatherDTO? = nil,
        startTime: String?,
        broadcastChannels: [String]? = nil,
        homepageLinks: HomepageLinksDTO? = nil,
        pitcherDecisions: PitcherDecisionsDTO? = nil,
        status: GameStatusDTO,
        starterStatus: StarterStatusDTO? = nil,
        awayTeam: TeamDTO,
        homeTeam: TeamDTO,
        score: ScoreDTO,
        inning: InningDTO?,
        count: CountDTO?,
        bases: BasesDTO?,
        runners: BaseRunnersDTO? = nil,
        defense: DefenseDTO? = nil,
        lineups: TeamLineupsDTO? = nil,
        current: CurrentMatchupDTO?,
        probablePitchers: ProbablePitchersDTO,
        recentPlay: String?,
        playLog: PlayLogDTO? = nil,
        teamRecords: TeamRecordsDTO? = nil,
        boxScore: BoxScoreDTO? = nil,
        lineupPreview: LineupPreviewDTO? = nil,
        analysis: TeamAnalysisDTO? = nil,
        sourceMeta: SourceMetaDTO
    ) {
        self.gameId = gameId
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

public struct TeamDTO: Decodable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct ScoreDTO: Decodable, Sendable {
    public let away: Int
    public let home: Int

    public init(away: Int, home: Int) {
        self.away = away
        self.home = home
    }
}

public struct InningDTO: Decodable, Sendable {
    public let number: Int
    public let half: InningHalfDTO

    public init(number: Int, half: InningHalfDTO) {
        self.number = number
        self.half = half
    }
}

public struct CountDTO: Decodable, Sendable {
    public let balls: Int
    public let strikes: Int
    public let outs: Int

    public init(balls: Int, strikes: Int, outs: Int) {
        self.balls = balls
        self.strikes = strikes
        self.outs = outs
    }
}

public struct BasesDTO: Decodable, Sendable {
    public let first: Bool
    public let second: Bool
    public let third: Bool

    public init(first: Bool, second: Bool, third: Bool) {
        self.first = first
        self.second = second
        self.third = third
    }
}

public struct CurrentMatchupDTO: Decodable, Sendable {
    public let batter: String?
    public let pitcher: String?
    public let batterId: String?
    public let pitcherId: String?
    public let batterSeason: BatterSeasonDTO?
    public let pitcherSeason: PitcherSeasonDTO?
    public let scoringPosition: ScoringPositionDTO?
    public let matchup: MatchupRecordDTO?

    public init(
        batter: String?,
        pitcher: String?,
        batterId: String? = nil,
        pitcherId: String? = nil,
        batterSeason: BatterSeasonDTO? = nil,
        pitcherSeason: PitcherSeasonDTO? = nil,
        scoringPosition: ScoringPositionDTO? = nil,
        matchup: MatchupRecordDTO? = nil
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

public struct ScoringPositionDTO: Decodable, Sendable {
    public let avg: Double?
    public let seasonAvg: Double?
    public let comparedToSeason: String?
}

public struct MatchupRecordDTO: Decodable, Sendable {
    public let plateAppearances: Int?
    public let atBats: Int?
    public let hits: Int?
    public let doubles: Int?
    public let triples: Int?
    public let homeRuns: Int?
    public let walks: Int?
    public let hitByPitch: Int?
    public let strikeouts: Int?
    public let avg: Double?
    public let games: Int?
    public let from: String?
    public let to: String?
    public let recent: [MatchupPlateAppearanceDTO]?
}

public struct MatchupPlateAppearanceDTO: Decodable, Sendable {
    public let date: String
    public let inning: Int
    public let half: InningHalfDTO
    public let text: String
}

public struct BatterSeasonDTO: Decodable, Sendable {
    public let season: Int?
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
}

public struct PitcherSeasonDTO: Decodable, Sendable {
    public let season: Int?
    public let asOf: String?
    public let games: Int?
    public let wins: Int?
    public let losses: Int?
    public let saves: Int?
    public let holds: Int?
    public let inningsPitchedOuts: Int?
    public let strikeouts: Int?
    public let era: Double?
    public let whip: Double?
    public let strikeoutsPerNine: Double?
    public let walksPerNine: Double?
    public let opponentOps: Double?
}

public struct ProbablePitchersDTO: Decodable, Sendable {
    public let away: ProbablePitcherDTO?
    public let home: ProbablePitcherDTO?

    public init(away: ProbablePitcherDTO?, home: ProbablePitcherDTO?) {
        self.away = away
        self.home = home
    }
}

public struct ProbablePitcherDTO: Decodable, Sendable {
    public let name: String?
    public let record: PitcherSeasonSummaryDTO?

    public init(name: String?, record: PitcherSeasonSummaryDTO? = nil) {
        self.name = name
        self.record = record
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case record
    }

    public init(from decoder: Decoder) throws {
        if let singleValue = try? decoder.singleValueContainer(),
           singleValue.decodeNil() == false,
           let legacyName = try? singleValue.decode(String.self) {
            self.name = legacyName
            self.record = nil
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try container.decodeIfPresent(String.self, forKey: .name)
        self.record = try container.decodeIfPresent(PitcherSeasonSummaryDTO.self, forKey: .record)
    }
}

public struct PitcherSeasonSummaryDTO: Decodable, Sendable {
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

public struct HomepageLinksDTO: Decodable, Sendable {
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

public struct PitcherDecisionsDTO: Decodable, Sendable {
    public let win: String?
    public let loss: String?
    public let save: String?

    public init(win: String? = nil, loss: String? = nil, save: String? = nil) {
        self.win = win
        self.loss = loss
        self.save = save
    }
}

public struct TeamRecordsDTO: Decodable, Sendable {
    public let away: TeamRecordSummaryDTO?
    public let home: TeamRecordSummaryDTO?

    public init(away: TeamRecordSummaryDTO?, home: TeamRecordSummaryDTO?) {
        self.away = away
        self.home = home
    }
}

public struct TeamRecordSummaryDTO: Decodable, Sendable {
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

public struct BoxScoreDTO: Decodable, Sendable {
    public let away: TeamBoxScoreDTO
    public let home: TeamBoxScoreDTO
    public let linescore: [InningScoreDTO]

    public init(away: TeamBoxScoreDTO, home: TeamBoxScoreDTO, linescore: [InningScoreDTO] = []) {
        self.away = away
        self.home = home
        self.linescore = linescore
    }
}

public struct TeamBoxScoreDTO: Decodable, Sendable {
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

public struct InningScoreDTO: Decodable, Sendable {
    public let inning: Int
    public let away: Int?
    public let home: Int?

    public init(inning: Int, away: Int?, home: Int?) {
        self.inning = inning
        self.away = away
        self.home = home
    }
}

public struct LineupPreviewDTO: Decodable, Sendable {
    public let away: [String]
    public let home: [String]

    public init(away: [String] = [], home: [String] = []) {
        self.away = away
        self.home = home
    }
}

public struct TeamAnalysisDTO: Decodable, Sendable {
    public let awaySummary: String?
    public let homeSummary: String?
    public let keyPoints: [String]
    /// How the text was made, e.g. `rule`. Absent in responses from older backends.
    public let origin: String?
    /// Which seasons' records the text rests on, e.g. `currentSeason`, `previousSeason`.
    public let basis: [String]?

    public init(
        awaySummary: String? = nil,
        homeSummary: String? = nil,
        keyPoints: [String] = [],
        origin: String? = nil,
        basis: [String]? = nil
    ) {
        self.awaySummary = awaySummary
        self.homeSummary = homeSummary
        self.keyPoints = keyPoints
        self.origin = origin
        self.basis = basis
    }
}

public struct SourceMetaDTO: Decodable, Sendable {
    public let rawStatusCode: String?
    public let rawTopBottomCode: String?
    public let fetchedAt: String

    public init(rawStatusCode: String?, rawTopBottomCode: String?, fetchedAt: String) {
        self.rawStatusCode = rawStatusCode
        self.rawTopBottomCode = rawTopBottomCode
        self.fetchedAt = fetchedAt
    }
}

public enum GameStatusDTO: String, Decodable, Sendable {
    case scheduled
    case live
    case final
    case delayed
    case cancelled
    case unknown
}

public enum StarterStatusDTO: String, Decodable, Sendable {
    case ready
    case missing
    case notDue
}

public enum InningHalfDTO: String, Decodable, Sendable {
    case top
    case bottom
}

public struct BaseRunnersDTO: Decodable, Sendable {
    public let first: BaseRunnerDTO?
    public let second: BaseRunnerDTO?
    public let third: BaseRunnerDTO?

    public init(first: BaseRunnerDTO? = nil, second: BaseRunnerDTO? = nil, third: BaseRunnerDTO? = nil) {
        self.first = first
        self.second = second
        self.third = third
    }
}

public struct BaseRunnerDTO: Decodable, Sendable {
    public let battingOrder: Int
    public let name: String?

    public init(battingOrder: Int, name: String?) {
        self.battingOrder = battingOrder
        self.name = name
    }
}

public struct DefenseDTO: Decodable, Sendable {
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
}

public struct TeamLineupsDTO: Decodable, Sendable {
    public let away: TeamLineupDTO?
    public let home: TeamLineupDTO?
}

public struct TeamLineupDTO: Decodable, Sendable {
    public struct Batter: Decodable, Sendable {
        public let battingOrder: Int
        public let position: String
        public let name: String
        public let atBats: Int?
        public let hits: Int?
        public let results: [String]?
    }

    public struct Pitcher: Decodable, Sendable {
        public let name: String
        public let pitches: Int?
        public let strikeouts: Int?
    }

    public let batters: [Batter]
    public let pitcher: Pitcher?
}
