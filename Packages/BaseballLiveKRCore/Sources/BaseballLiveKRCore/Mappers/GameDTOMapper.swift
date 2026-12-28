import Foundation

public enum GameDTOMapper {
    public static func map(_ dto: GameDTO, now: Date = Date()) -> Game {
        let startTime = parseStartTime(dto.startTime)
        let status = normalizedStatus(dto.status, startTime: startTime, now: now)
        let suppressPregameLiveState = dto.status == .live && status == .scheduled
        let inning = suppressPregameLiveState ? nil : dto.inning.map { InningState(number: $0.number, half: InningHalf(rawValue: $0.half.rawValue) ?? .top) }
        let count = suppressPregameLiveState ? nil : dto.count.map { CountState(balls: $0.balls, strikes: $0.strikes, outs: $0.outs) }
        let bases = suppressPregameLiveState ? nil : dto.bases.map { BasesState(first: $0.first, second: $0.second, third: $0.third) }
        let probablePitchers = ProbablePitchers(
            away: mapProbablePitcher(dto.probablePitchers.away),
            home: mapProbablePitcher(dto.probablePitchers.home)
        )
        let starterStatus = mapStarterStatus(dto.starterStatus, probablePitchers: probablePitchers)
        let current = suppressPregameLiveState ? nil : mapCurrentMatchup(dto.current)
        let recentPlay = suppressPregameLiveState
            ? nil
            : nilIfBlank(dto.recentPlay)

        return Game(
            id: dto.gameId,
            date: dto.date,
            venue: nilIfBlank(dto.venue),
            weather: GameWeatherDTOMapper.map(dto.weather),
            startTime: startTime,
            broadcastChannels: (dto.broadcastChannels ?? []).compactMap(nilIfBlank),
            homepageLinks: mapHomepageLinks(dto.homepageLinks),
            pitcherDecisions: mapPitcherDecisions(dto.pitcherDecisions),
            status: status,
            starterStatus: starterStatus,
            awayTeam: Team(id: dto.awayTeam.id, name: dto.awayTeam.name),
            homeTeam: Team(id: dto.homeTeam.id, name: dto.homeTeam.name),
            score: Score(away: dto.score.away, home: dto.score.home),
            inning: inning,
            count: count,
            bases: bases,
            runners: suppressPregameLiveState ? nil : mapRunners(dto.runners),
            defense: suppressPregameLiveState ? nil : mapDefense(dto.defense),
            lineups: suppressPregameLiveState ? nil : mapLineups(dto.lineups),
            current: current,
            probablePitchers: probablePitchers,
            recentPlay: recentPlay,
            playLog: suppressPregameLiveState ? nil : mapPlayLog(dto.playLog),
            teamRecords: mapTeamRecords(dto.teamRecords),
            boxScore: mapBoxScore(dto.boxScore),
            lineupPreview: mapLineupPreview(dto.lineupPreview),
            analysis: mapAnalysis(dto.analysis),
            sourceMeta: SourceMeta(
                rawStatusCode: dto.sourceMeta.rawStatusCode,
                rawTopBottomCode: dto.sourceMeta.rawTopBottomCode,
                fetchedAt: dto.sourceMeta.fetchedAt
            )
        )
    }

    static func mapRunners(_ dto: BaseRunnersDTO?) -> BaseRunners? {
        guard let dto else { return nil }
        func map(_ runner: BaseRunnerDTO?) -> BaseRunner? {
            runner.map { BaseRunner(battingOrder: $0.battingOrder, name: nilIfBlank($0.name)) }
        }
        return BaseRunners(first: map(dto.first), second: map(dto.second), third: map(dto.third))
    }

    static func mapDefense(_ dto: DefenseDTO?) -> Defense? {
        guard let dto else { return nil }
        return Defense(
            teamId: nilIfBlank(dto.teamId),
            pitcher: nilIfBlank(dto.pitcher),
            catcher: nilIfBlank(dto.catcher),
            first: nilIfBlank(dto.first),
            second: nilIfBlank(dto.second),
            third: nilIfBlank(dto.third),
            short: nilIfBlank(dto.short),
            left: nilIfBlank(dto.left),
            center: nilIfBlank(dto.center),
            right: nilIfBlank(dto.right)
        )
    }

    static func mapLineups(_ dto: TeamLineupsDTO?) -> TeamLineups? {
        func map(_ lineup: TeamLineupDTO?) -> TeamLineup? {
            // The board shows a full order or none.
            guard let lineup, lineup.batters.count == 9 else { return nil }
            return TeamLineup(
                batters: lineup.batters.map {
                    LineupBatter(
                        battingOrder: $0.battingOrder, position: $0.position, name: $0.name, atBats: $0.atBats, hits: $0.hits, results: $0.results
                    )
                },
                pitcher: lineup.pitcher.map { LineupPitcher(name: $0.name, pitches: $0.pitches, strikeouts: $0.strikeouts) }
            )
        }
        let lineups = TeamLineups(away: map(dto?.away), home: map(dto?.home))
        return lineups.away == nil && lineups.home == nil ? nil : lineups
    }

    static func mapPlayLog(_ dto: PlayLogDTO?) -> PlayLog? {
        guard let dto else { return nil }
        let plays = dto.plays.compactMap(mapPlay)
        return plays.isEmpty ? nil : PlayLog(source: dto.source, plays: plays)
    }

    private static func mapPlay(_ dto: PlayDTO) -> Play? {
        guard let kind = Play.Kind(rawValue: dto.kind), let result = nilIfBlank(dto.result) else {
            return nil
        }

        var inning: InningState?
        if let number = dto.inning, let half = dto.half.flatMap(InningHalf.init(rawValue:)) {
            inning = InningState(number: number, half: half)
        }

        return Play(
            id: dto.id,
            kind: kind,
            inning: inning,
            batter: nilIfBlank(dto.batter),
            result: result,
            detail: nilIfBlank(dto.detail),
            runners: dto.runners.map {
                PlayRunner(name: $0.name, fromBase: $0.fromBase, text: $0.text, scored: $0.scored)
            },
            isScoring: dto.isScoring,
            contact: dto.contact.flatMap(Play.Contact.init(rawValue:)),
            battedBall: dto.battedBall.map {
                BattedBall(
                    zone: $0.zone.flatMap(BattedBall.Zone.init(rawValue:)),
                    kind: $0.kind.flatMap(BattedBall.Kind.init(rawValue:)),
                    isBunt: $0.isBunt,
                    isFoul: $0.isFoul,
                    isDoublePlay: $0.isDoublePlay,
                    distanceMeters: $0.distanceMeters
                )
            }
        )
    }

    static func mapCurrentMatchup(_ dto: CurrentMatchupDTO?) -> CurrentMatchup? {
        guard let dto else {
            return nil
        }

        return CurrentMatchup(
            batter: nilIfBlank(dto.batter),
            pitcher: nilIfBlank(dto.pitcher),
            batterId: nilIfBlank(dto.batterId),
            pitcherId: nilIfBlank(dto.pitcherId),
            batterSeason: dto.batterSeason.map {
                BatterSeason(
                    season: $0.season, asOf: nilIfBlank($0.asOf), games: $0.games, atBats: $0.atBats, hits: $0.hits,
                    homeRuns: $0.homeRuns, rbi: $0.rbi, avg: $0.avg, obp: $0.obp, slg: $0.slg, ops: $0.ops,
                    plateAppearances: $0.plateAppearances, scoringPositionAvg: $0.scoringPositionAvg, pinchHitAvg: $0.pinchHitAvg
                )
            },
            pitcherSeason: dto.pitcherSeason.map {
                PitcherSeason(
                    season: $0.season, asOf: nilIfBlank($0.asOf), games: $0.games, wins: $0.wins, losses: $0.losses,
                    saves: $0.saves, holds: $0.holds, inningsPitchedOuts: $0.inningsPitchedOuts,
                    strikeouts: $0.strikeouts, era: $0.era, whip: $0.whip,
                    strikeoutsPerNine: $0.strikeoutsPerNine, walksPerNine: $0.walksPerNine, opponentOps: $0.opponentOps
                )
            },
            scoringPosition: dto.scoringPosition.flatMap { note in
                note.avg.map {
                    ScoringPositionNote(
                        avg: $0,
                        seasonAvg: note.seasonAvg,
                        comparedToSeason: note.comparedToSeason.flatMap(ScoringPositionNote.Comparison.init(rawValue:))
                    )
                }
            },
            // A pair with no stored plate appearance has nothing to show.
            matchup: dto.matchup.flatMap { record in
                guard let plateAppearances = record.plateAppearances, plateAppearances > 0 else { return nil }
                return MatchupRecord(
                    plateAppearances: plateAppearances, atBats: record.atBats ?? 0, hits: record.hits ?? 0,
                    doubles: record.doubles ?? 0, triples: record.triples ?? 0, homeRuns: record.homeRuns ?? 0,
                    walks: record.walks ?? 0, hitByPitch: record.hitByPitch ?? 0, strikeouts: record.strikeouts ?? 0,
                    avg: record.avg, games: record.games, from: nilIfBlank(record.from), to: nilIfBlank(record.to),
                    recent: (record.recent ?? []).map {
                        MatchupPlateAppearance(
                            date: $0.date,
                            inning: InningState(number: $0.inning, half: InningHalf(rawValue: $0.half.rawValue) ?? .top),
                            text: $0.text
                        )
                    }
                )
            }
        )
    }

    static func mapProbablePitcher(_ dto: ProbablePitcherDTO?) -> ProbablePitcher {
        ProbablePitcher(
            name: nilIfBlank(dto?.name),
            record: mapPitcherSeasonSummary(dto?.record)
        )
    }

    static func mapPitcherSeasonSummary(_ dto: PitcherSeasonSummaryDTO?) -> PitcherSeasonSummary? {
        guard let dto else { return nil }
        let summary = PitcherSeasonSummary(
            wins: dto.wins,
            losses: dto.losses,
            era: dto.era,
            whip: dto.whip
        )
        guard summary.wins != nil || summary.losses != nil || summary.era != nil || summary.whip != nil else {
            return nil
        }
        return summary
    }

    static func mapStarterStatus(_ dto: StarterStatusDTO?, probablePitchers: ProbablePitchers) -> StarterStatus {
        guard let dto else {
            return probablePitchers.away.name != nil && probablePitchers.home.name != nil ? .ready : .notDue
        }

        switch dto {
        case .ready:
            return .ready
        case .missing:
            return .missing
        case .notDue:
            return .notDue
        }
    }

    static func normalizedStatus(_ dtoStatus: GameStatusDTO, startTime: Date?, now: Date) -> GameStatus {
        let status = GameStatus(rawValue: dtoStatus.rawValue) ?? .unknown
        guard status == .live,
              let startTime,
              now < startTime else {
            return status
        }

        return .scheduled
    }

    static func mapTeamRecords(_ dto: TeamRecordsDTO?) -> TeamRecords? {
        guard let dto else { return nil }
        return TeamRecords(
            away: dto.away.map(mapTeamRecordSummary),
            home: dto.home.map(mapTeamRecordSummary)
        )
    }

    static func mapHomepageLinks(_ dto: HomepageLinksDTO?) -> HomepageLinks? {
        guard let dto else { return nil }
        let links = HomepageLinks(
            gameCenter: nilIfBlank(dto.gameCenter),
            preview: nilIfBlank(dto.preview),
            review: nilIfBlank(dto.review),
            highlight: nilIfBlank(dto.highlight)
        )
        guard links.gameCenter != nil || links.preview != nil || links.review != nil || links.highlight != nil else {
            return nil
        }
        return links
    }

    static func mapPitcherDecisions(_ dto: PitcherDecisionsDTO?) -> PitcherDecisions? {
        guard let dto else { return nil }
        let decisions = PitcherDecisions(
            win: nilIfBlank(dto.win),
            loss: nilIfBlank(dto.loss),
            save: nilIfBlank(dto.save)
        )
        guard decisions.win != nil || decisions.loss != nil || decisions.save != nil else {
            return nil
        }
        return decisions
    }

    static func mapTeamRecordSummary(_ dto: TeamRecordSummaryDTO) -> TeamRecordSummary {
        TeamRecordSummary(
            wins: dto.wins,
            losses: dto.losses,
            draws: dto.draws,
            rank: dto.rank,
            streak: nilIfBlank(dto.streak)
        )
    }

    static func mapBoxScore(_ dto: BoxScoreDTO?) -> BoxScore? {
        guard let dto else { return nil }
        return BoxScore(
            away: mapTeamBoxScore(dto.away),
            home: mapTeamBoxScore(dto.home),
            linescore: dto.linescore.map { InningScore(inning: $0.inning, away: $0.away, home: $0.home) }
        )
    }

    static func mapTeamBoxScore(_ dto: TeamBoxScoreDTO) -> TeamBoxScore {
        TeamBoxScore(runs: dto.runs, hits: dto.hits, errors: dto.errors, walks: dto.walks)
    }

    static func mapLineupPreview(_ dto: LineupPreviewDTO?) -> LineupPreview? {
        guard let dto else { return nil }
        let away = dto.away.compactMap(nilIfBlank)
        let home = dto.home.compactMap(nilIfBlank)
        guard !away.isEmpty || !home.isEmpty else { return nil }
        return LineupPreview(away: away, home: home)
    }

    static func mapAnalysis(_ dto: TeamAnalysisDTO?) -> TeamAnalysis? {
        guard let dto else { return nil }
        let keyPoints = dto.keyPoints.compactMap(nilIfBlank)
        let awaySummary = nilIfBlank(dto.awaySummary)
        let homeSummary = nilIfBlank(dto.homeSummary)
        guard awaySummary != nil || homeSummary != nil || !keyPoints.isEmpty else { return nil }
        // Unknown origin or basis values from a newer backend are dropped instead of failing the game.
        return TeamAnalysis(
            awaySummary: awaySummary,
            homeSummary: homeSummary,
            keyPoints: keyPoints,
            origin: dto.origin.flatMap(AnalysisOrigin.init(rawValue:)),
            basis: (dto.basis ?? []).compactMap(AnalysisBasis.init(rawValue:))
        )
    }

    static func nilIfBlank(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func parseStartTime(_ value: String?) -> Date? {
        guard let value = nilIfBlank(value) else { return nil }
        return KBOStartTimeParser.shared.date(from: value)
    }

    private final class KBOStartTimeParser: @unchecked Sendable {
        static let shared = KBOStartTimeParser()

        private let lock = NSLock()
        private let kboStartTimeDateFormatter: DateFormatter
        private let kboBasicDateFormatter: ISO8601DateFormatter
        private let kboExtendedDateFormatter: ISO8601DateFormatter

        private init() {
            kboStartTimeDateFormatter = DateFormatter()
            kboStartTimeDateFormatter.locale = Locale(identifier: "en_US_POSIX")
            kboStartTimeDateFormatter.dateFormat = "yyyyMMdd'T'HH:mm:ssXXXXX"

            kboBasicDateFormatter = ISO8601DateFormatter()
            kboBasicDateFormatter.formatOptions = [.withFullDate, .withTime, .withTimeZone]

            kboExtendedDateFormatter = ISO8601DateFormatter()
            kboExtendedDateFormatter.formatOptions = [.withInternetDateTime]
        }

        func date(from value: String) -> Date? {
            lock.withLock {
                kboStartTimeDateFormatter.date(from: value)
                    ?? kboBasicDateFormatter.date(from: value)
                    ?? kboExtendedDateFormatter.date(from: value)
            }
        }
    }
}
