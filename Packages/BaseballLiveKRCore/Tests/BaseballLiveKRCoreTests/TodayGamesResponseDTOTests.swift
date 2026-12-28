import Foundation
import Testing
@testable import BaseballLiveKRCore

struct TodayGamesResponseDTOTests {
    @Test func decodesTodayGamesFixture() throws {
        let data = try FixtureLoader.loadData(named: "today-games-response")
        let decoded = try JSONDecoder().decode(TodayGamesResponseDTO.self, from: data)

        #expect(decoded.date == "20260610")
        #expect(decoded.games.count == 2)
        #expect(decoded.games.first?.gameId == "20260610SKLG0")
        #expect(decoded.games.first?.awayTeam.name == "SSG")
        #expect(decoded.games.first?.homeTeam.name == "LG")
        #expect(decoded.games.first?.status == .scheduled)
    }

    @Test func mapsBlankStringsToNilInDomain() throws {
        let data = try FixtureLoader.loadData(named: "today-games-response")
        let decoded = try JSONDecoder().decode(TodayGamesResponseDTO.self, from: data)
        let game = try #require(decoded.games.first)
        let mapped = GameDTOMapper.map(game)

        #expect(mapped.current?.batter == nil)
        #expect(mapped.current?.pitcher == nil)
        #expect(mapped.probablePitchers.away.name == nil)
        #expect(mapped.probablePitchers.home.name == nil)
    }

    @Test func parsesIsoStartTimeIntoDate() throws {
        let data = try FixtureLoader.loadData(named: "today-games-response")
        let decoded = try JSONDecoder().decode(TodayGamesResponseDTO.self, from: data)
        let game = decoded.games[1]
        let mapped = GameDTOMapper.map(game)

        #expect(mapped.startTime != nil)
        #expect(mapped.status == .live)
        #expect(mapped.inning?.number == 7)
        #expect(mapped.inning?.half == .bottom)
        #expect(mapped.broadcastChannels == ["KBSN"])
        #expect(mapped.homepageLinks?.review?.contains("section=REVIEW") == true)
        #expect(mapped.pitcherDecisions?.save == "정해영")
        #expect(mapped.probablePitchers.home.record == PitcherSeasonSummary(wins: 5, losses: 4, era: 3.22, whip: 1.17))
    }

    @Test func decodesBackendLiveContractFixture() throws {
        let data = try FixtureLoader.loadData(named: "live-test-game-response")
        let decoded = try JSONDecoder().decode(TodayGamesResponseDTO.self, from: data)
        let game = try #require(decoded.games.first)
        let mapped = GameDTOMapper.map(game)

        #expect(decoded.date == "20260615")
        #expect(mapped.id == "20260615LTHH0")
        #expect(mapped.status == .live)
        #expect(mapped.score.away == 12)
        #expect(mapped.score.home == 9)
        #expect(mapped.inning?.number == 7)
        #expect(mapped.inning?.half == .bottom)
        #expect(mapped.bases?.first == true)
        #expect(mapped.bases?.second == true)
        #expect(mapped.bases?.third == false)
        #expect(mapped.current?.batter == "노시환")
        #expect(mapped.probablePitchers.away.name == "반즈")
        #expect(mapped.probablePitchers.home.name == "문동주")
        #expect(mapped.teamRecords?.home?.rank == 3)
        #expect(mapped.boxScore?.away.runs == 12)
        #expect(mapped.recentPlay == "7회말 한화 공격, 1사 1,2루에서 노시환 타석")

        #expect(mapped.runners == BaseRunners(
            first: BaseRunner(battingOrder: 3, name: "문현빈"),
            second: BaseRunner(battingOrder: 2, name: "손아섭")
        ))

        #expect(mapped.defense?.teamId == mapped.awayTeam.id)
        #expect(mapped.defense?.pitcher == "김원중")
        #expect(mapped.defense?.second == nil)
        #expect(mapped.defense?.right == "윤동희")

        #expect(mapped.lineups?.home?.batters.count == 9)
        #expect(mapped.lineups?.home?.batters[3] == LineupBatter(
            battingOrder: 4, position: "5", name: "노시환", atBats: 3, hits: 1, results: ["유격수 땅볼 아웃", "볼넷", "중견수 앞 1루타", "삼진 아웃"]
        ))
        #expect(mapped.lineups?.home?.batters[0].results == nil)
        #expect(mapped.lineups?.home?.batters[3].positionLabel == "3B")
        #expect(mapped.lineups?.away?.pitcher == LineupPitcher(name: "김원중", pitches: 18, strikeouts: 2))

        let log = try #require(mapped.playLog)
        #expect(log.sections.map(\.inning) == [
            InningState(number: 7, half: .bottom),
            InningState(number: 7, half: .top)
        ])
        #expect(log.sections.map(\.plays.count) == [2, 2])
        #expect(log.plays.first?.batter == "문현빈")
        #expect(log.plays.contains { $0.isScoring } == false)
        #expect(log.plays.last?.detail == "유격수->1루수 송구아웃")
        #expect(log.plays.map(\.contact) == [Play.Contact.none, .batted, nil, .batted])
        #expect(log.plays.map(\.battedBall) == [
            nil,
            BattedBall(zone: .center, kind: .single),
            nil,
            BattedBall(zone: .short, kind: .groundBall)
        ])
    }

    @Test func ignoresPlayKindsAddedByNewerBackends() throws {
        let json = """
        {"source": "future-source", "plays": [
          {"id": "a", "kind": "review", "inning": 1, "half": "top", "batter": null,
           "result": "판독", "detail": null, "runners": [], "isScoring": false},
          {"id": "b", "kind": "atBat", "inning": 1, "half": "top", "batter": "홍창기",
           "result": "볼넷", "detail": null, "runners": [], "isScoring": false}
        ]}
        """
        let dto = try JSONDecoder().decode(PlayLogDTO.self, from: Data(json.utf8))

        let plays = try #require(GameDTOMapper.mapPlayLog(dto)?.plays)
        #expect(plays.map(\.id) == ["b"])
        // Responses from before batted-ball data still decode.
        #expect(plays.first?.contact == nil)
        #expect(plays.first?.battedBall == nil)
    }

    @Test func parsesExtendedIsoStartTimeIntoDate() {
        let dto = GameDTO(
            gameId: "extended-iso",
            date: "20260610",
            venue: "잠실",
            startTime: "2026-06-10T18:30:00+09:00",
            status: .scheduled,
            awayTeam: TeamDTO(id: "LG", name: "LG"),
            homeTeam: TeamDTO(id: "OB", name: "두산"),
            score: ScoreDTO(away: 0, home: 0),
            inning: nil,
            count: nil,
            bases: nil,
            current: nil,
            probablePitchers: ProbablePitchersDTO(away: nil, home: nil),
            recentPlay: nil,
            sourceMeta: SourceMetaDTO(rawStatusCode: nil, rawTopBottomCode: nil, fetchedAt: "2026-06-10T10:05:00.000Z")
        )

        let mapped = GameDTOMapper.map(dto)

        #expect(mapped.startTime != nil)
    }

    @Test func mapsPregameLiveLikeResponseToScheduledBeforeStartTime() {
        let dto = GameDTO(
            gameId: "20260618LGHT0",
            date: "20260618",
            venue: "광주",
            startTime: "20260618T18:30:00+09:00",
            status: .live,
            awayTeam: TeamDTO(id: "LG", name: "LG"),
            homeTeam: TeamDTO(id: "HT", name: "KIA"),
            score: ScoreDTO(away: 0, home: 0),
            inning: InningDTO(number: 1, half: .top),
            count: CountDTO(balls: 0, strikes: 0, outs: 0),
            bases: BasesDTO(first: false, second: false, third: false),
            current: CurrentMatchupDTO(batter: "홍창기", pitcher: "양현종"),
            probablePitchers: ProbablePitchersDTO(
                away: ProbablePitcherDTO(name: "톨허스트"),
                home: ProbablePitcherDTO(name: "양현종")
            ),
            recentPlay: "1회초 홍창기 타석, 투수 양현종, 카운트 0-0, 0아웃, 주자 없음",
            sourceMeta: SourceMetaDTO(rawStatusCode: "1", rawTopBottomCode: "T", fetchedAt: "2026-06-18T08:56:50.000Z")
        )

        let mapped = GameDTOMapper.map(dto, now: Date(timeIntervalSince1970: 1_781_773_010))

        #expect(mapped.status == .scheduled)
        #expect(mapped.inning == nil)
        #expect(mapped.count == nil)
        #expect(mapped.bases == nil)
        #expect(mapped.current == nil)
        #expect(mapped.recentPlay == nil)
        #expect(mapped.probablePitchers.home.name == "양현종")
    }

    @Test func keepsBackendProvidedCurrentMatchupAuthoritative() {
        let dto = GameDTO(
            gameId: "20260618LGHT0",
            date: "20260618",
            venue: "광주",
            startTime: "20260618T18:30:00+09:00",
            status: .live,
            awayTeam: TeamDTO(id: "LG", name: "LG"),
            homeTeam: TeamDTO(id: "HT", name: "KIA"),
            score: ScoreDTO(away: 1, home: 0),
            inning: InningDTO(number: 2, half: .bottom),
            count: CountDTO(balls: 0, strikes: 0, outs: 2),
            bases: BasesDTO(first: false, second: false, third: false),
            current: CurrentMatchupDTO(batter: "시라카와", pitcher: "김규성"),
            probablePitchers: ProbablePitchersDTO(
                away: ProbablePitcherDTO(name: "톨허스트"),
                home: ProbablePitcherDTO(name: "양현종")
            ),
            recentPlay: "김규성 : 우익수 앞 1루타",
            sourceMeta: SourceMetaDTO(rawStatusCode: "1", rawTopBottomCode: "B", fetchedAt: "2026-06-18T10:09:28.000Z")
        )

        let mapped = GameDTOMapper.map(dto)

        #expect(mapped.current?.batter == "시라카와")
        #expect(mapped.current?.pitcher == "김규성")
        #expect(mapped.recentPlay == "김규성 : 우익수 앞 1루타")
    }

    @Test func keepsTopHalfCurrentMatchupWhenPitcherAndBatterAreAlreadyCorrect() {
        let dto = GameDTO(
            gameId: "20260618KTWO0",
            date: "20260618",
            venue: "잠실",
            startTime: "20260618T18:30:00+09:00",
            status: .live,
            awayTeam: TeamDTO(id: "KT", name: "KT"),
            homeTeam: TeamDTO(id: "OB", name: "두산"),
            score: ScoreDTO(away: 0, home: 0),
            inning: InningDTO(number: 3, half: .top),
            count: CountDTO(balls: 0, strikes: 2, outs: 2),
            bases: BasesDTO(first: false, second: true, third: true),
            current: CurrentMatchupDTO(batter: "힐리어드", pitcher: "최민석"),
            probablePitchers: ProbablePitchersDTO(
                away: ProbablePitcherDTO(name: "소형준"),
                home: ProbablePitcherDTO(name: "최민석")
            ),
            recentPlay: "3회초 힐리어드 타석, 투수 최민석, 카운트 0-2, 2아웃, 2,3루",
            sourceMeta: SourceMetaDTO(rawStatusCode: "1", rawTopBottomCode: "T", fetchedAt: "2026-06-18T10:09:28.000Z")
        )

        let mapped = GameDTOMapper.map(dto)

        #expect(mapped.current?.batter == "힐리어드")
        #expect(mapped.current?.pitcher == "최민석")
        #expect(mapped.recentPlay == "3회초 힐리어드 타석, 투수 최민석, 카운트 0-2, 2아웃, 2,3루")
    }

    @Test func mapsOptionalDetailFieldsIntoDomain() {
        let dto = GameDTO(
            gameId: "detail-rich",
            date: "20260610",
            venue: "잠실",
            startTime: "2026-06-10T18:30:00+09:00",
            broadcastChannels: ["SPO-2T"],
            homepageLinks: HomepageLinksDTO(gameCenter: "https://example.test/game", preview: nil, review: nil, highlight: nil),
            pitcherDecisions: PitcherDecisionsDTO(win: "임찬규", loss: "원태인", save: "유영찬"),
            status: .live,
            awayTeam: TeamDTO(id: "SS", name: "삼성"),
            homeTeam: TeamDTO(id: "LG", name: "LG"),
            score: ScoreDTO(away: 4, home: 3),
            inning: InningDTO(number: 6, half: .bottom),
            count: CountDTO(balls: 2, strikes: 1, outs: 1),
            bases: BasesDTO(first: true, second: true, third: false),
            current: CurrentMatchupDTO(batter: "문보경", pitcher: "원태인"),
            probablePitchers: ProbablePitchersDTO(
                away: ProbablePitcherDTO(name: "원태인"),
                home: ProbablePitcherDTO(name: "임찬규")
            ),
            recentPlay: "우전 안타",
            teamRecords: TeamRecordsDTO(
                away: TeamRecordSummaryDTO(wins: 34, losses: 29, draws: 2, rank: 4, streak: "2승"),
                home: TeamRecordSummaryDTO(wins: 36, losses: 27, draws: 1, rank: 2, streak: "1패")
            ),
            boxScore: BoxScoreDTO(
                away: TeamBoxScoreDTO(runs: 4, hits: 8, errors: 1, walks: 3),
                home: TeamBoxScoreDTO(runs: 3, hits: 7, errors: 0, walks: 4),
                linescore: [InningScoreDTO(inning: 1, away: 1, home: 0)]
            ),
            lineupPreview: LineupPreviewDTO(away: ["김지찬"], home: ["홍창기"]),
            analysis: TeamAnalysisDTO(awaySummary: "원정 흐름", homeSummary: "홈 흐름", keyPoints: ["득점권"]),
            sourceMeta: SourceMetaDTO(rawStatusCode: "1", rawTopBottomCode: "B", fetchedAt: "2026-06-10T10:05:00.000Z")
        )

        let mapped = GameDTOMapper.map(dto)

        #expect(mapped.teamRecords?.away?.rank == 4)
        #expect(mapped.broadcastChannels == ["SPO-2T"])
        #expect(mapped.homepageLinks?.gameCenter == "https://example.test/game")
        #expect(mapped.pitcherDecisions?.win == "임찬규")
        #expect(mapped.boxScore?.away.hits == 8)
        #expect(mapped.boxScore?.linescore.first?.home == 0)
        #expect(mapped.lineupPreview?.home == ["홍창기"])
        #expect(mapped.analysis?.keyPoints == ["득점권"])
        #expect(mapped.analysis?.origin == nil)
        #expect(mapped.analysis?.basis == [])
    }

    @Test func decodesLegacyStringProbablePitchersAndStructuredRecordPayload() throws {
        let data = """
        {
          "date": "20260630",
          "games": [{
            "gameId": "20260630SKHT0",
            "date": "20260630",
            "venue": "광주",
            "startTime": "20260630T18:30:00+09:00",
            "broadcastChannels": ["MS-T"],
            "homepageLinks": null,
            "pitcherDecisions": null,
            "status": "scheduled",
            "awayTeam": { "id": "SK", "name": "SSG" },
            "homeTeam": { "id": "HT", "name": "KIA" },
            "score": { "away": 0, "home": 0 },
            "inning": null,
            "count": null,
            "bases": null,
            "current": null,
            "probablePitchers": {
              "away": "김건우",
              "home": {
                "name": "올러",
                "record": { "wins": 7, "losses": 5, "era": 2.58, "whip": 0.95 }
              }
            },
            "recentPlay": null,
            "sourceMeta": {
              "rawStatusCode": null,
              "rawTopBottomCode": null,
              "fetchedAt": "2026-06-29T00:00:00.000Z"
            }
          }]
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(TodayGamesResponseDTO.self, from: data)
        let mapped = GameDTOMapper.map(try #require(decoded.games.first))

        #expect(mapped.probablePitchers.away.name == "김건우")
        #expect(mapped.probablePitchers.away.record == nil)
        #expect(mapped.probablePitchers.home.record == PitcherSeasonSummary(wins: 7, losses: 5, era: 2.58, whip: 0.95))
    }

    @Test func decodesAndMapsStarterStatusWhenBackendProvidesIt() throws {
        let data = """
        {
          "date": "20260702",
          "games": [{
            "gameId": "20260702LGSS0",
            "date": "20260702",
            "venue": "대구",
            "startTime": "20260702T18:30:00+09:00",
            "status": "scheduled",
            "starterStatus": "missing",
            "awayTeam": { "id": "LG", "name": "LG" },
            "homeTeam": { "id": "SS", "name": "삼성" },
            "score": { "away": 0, "home": 0 },
            "inning": null,
            "count": null,
            "bases": null,
            "current": null,
            "probablePitchers": {
              "away": { "name": null, "record": null },
              "home": { "name": null, "record": null }
            },
            "recentPlay": null,
            "sourceMeta": {
              "rawStatusCode": "1",
              "rawTopBottomCode": null,
              "fetchedAt": "2026-07-01T00:00:00.000Z"
            }
          }]
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(TodayGamesResponseDTO.self, from: data)
        let dto = try #require(decoded.games.first)
        let mapped = GameDTOMapper.map(dto)

        #expect(dto.starterStatus == .missing)
        #expect(mapped.starterStatus == .missing)
    }
}

struct TeamAnalysisOriginTests {
    @Test func decodesOriginAndBasisAndIgnoresUnknownValues() throws {
        let json = #"{"awaySummary":"원정","homeSummary":null,"keyPoints":[],"origin":"rule","basis":["currentSeason","nextDecade"]}"#
        let dto = try JSONDecoder().decode(TeamAnalysisDTO.self, from: Data(json.utf8))
        let mapped = GameDTOMapper.mapAnalysis(dto)
        #expect(mapped?.origin == .rule)
        #expect(mapped?.basis == [.currentSeason])
    }

    @Test func olderResponsesWithoutOriginStillDecode() throws {
        let json = #"{"awaySummary":"원정","homeSummary":"홈","keyPoints":["득점권"]}"#
        let dto = try JSONDecoder().decode(TeamAnalysisDTO.self, from: Data(json.utf8))
        let mapped = GameDTOMapper.mapAnalysis(dto)
        #expect(mapped?.origin == nil)
        #expect(mapped?.basis == [])

        let unknown = #"{"awaySummary":"원정","homeSummary":null,"keyPoints":[],"origin":"llm"}"#
        let unknownDTO = try JSONDecoder().decode(TeamAnalysisDTO.self, from: Data(unknown.utf8))
        #expect(GameDTOMapper.mapAnalysis(unknownDTO)?.origin == nil)
    }
}

struct CurrentPlayerStatTests {
    @Test func decodesSeasonLinesMatchupAndScoringPosition() throws {
        let json = #"""
        {"batter":"노시환","pitcher":"네일","batterId":"67893","pitcherId":"54640",
         "batterSeason":{"season":2026,"asOf":"20260612","games":60,"atBats":230,"hits":66,"homeRuns":14,"rbi":51,
                         "avg":0.287,"obp":0.36,"slg":0.511,"ops":0.871,"plateAppearances":262,"scoringPositionAvg":0.345,"pinchHitAvg":null},
         "pitcherSeason":{"season":2026,"asOf":"20260614","games":14,"wins":7,"losses":3,"saves":0,"holds":0,
                          "inningsPitchedOuts":157,"strikeouts":88,"era":2.84,"whip":1.09,
                          "strikeoutsPerNine":9.6,"walksPerNine":2.1,"opponentOps":0.64},
         "scoringPosition":{"avg":0.345,"seasonAvg":0.287,"comparedToSeason":"higher"},
         "matchup":{"plateAppearances":5,"atBats":4,"hits":2,"doubles":0,"triples":0,"homeRuns":1,"walks":1,
                    "hitByPitch":0,"strikeouts":1,"avg":0.5,"games":2,"from":"20270401","to":"20270612",
                    "recent":[{"date":"20270612","inning":3,"half":"bottom","text":"좌월 홈런"}]}}
        """#
        let current = try #require(GameDTOMapper.mapCurrentMatchup(JSONDecoder().decode(CurrentMatchupDTO.self, from: Data(json.utf8))))
        #expect(GameProjectionFormatter.seasonLine(for: current.batterSeason) == "타율 .287 · 14홈런 · 51타점 · OPS .871")
        #expect(GameProjectionFormatter.seasonLine(for: current.pitcherSeason) == "7승 3패 · ERA 2.84 · WHIP 1.09 · 52⅓이닝 · 88K")
        #expect(GameProjectionFormatter.seasonLine(for: current.pitcherSeason, includesRates: false) == "7승 3패 · 52⅓이닝 · 88K")
        #expect(GameProjectionFormatter.rateLine(for: current.pitcherSeason) == "K/9 9.6 · BB/9 2.1 · 피OPS .640")
        #expect(GameProjectionFormatter.matchupLine(for: current.matchup) == "5타석 4타수 2안타 1홈런 1볼넷 1삼진 · .500")
        let matchup = try #require(current.matchup)
        #expect(GameProjectionFormatter.matchupPeriod(for: matchup) == "2027.4.1 ~ 2027.6.12 · 2경기")
        #expect(matchup.recent == [
            MatchupPlateAppearance(date: "20270612", inning: InningState(number: 3, half: .bottom), text: "좌월 홈런")
        ])
        #expect(GameProjectionFormatter.scoringPositionLine(for: current.scoringPosition) == "득점권 .345 (시즌 .287)")
        #expect(current.scoringPosition?.comparedToSeason == .higher)
        #expect(GameProjectionFormatter.staleStatNote(asOf: "20260612", gameDate: "20260614") == "6.12 기준")
        #expect(GameProjectionFormatter.staleStatNote(asOf: "20260614", gameDate: "20260614") == nil)
    }

    @Test func olderResponsesAndEmptyMatchupsShowNothing() throws {
        let plain = try JSONDecoder().decode(CurrentMatchupDTO.self, from: Data(#"{"batter":"노시환","pitcher":"네일"}"#.utf8))
        let current = try #require(GameDTOMapper.mapCurrentMatchup(plain))
        #expect(current.batterSeason == nil)
        #expect(GameProjectionFormatter.seasonLine(for: current.batterSeason) == nil)
        #expect(GameProjectionFormatter.matchupLine(for: current.matchup) == nil)

        let empty = try JSONDecoder().decode(
            CurrentMatchupDTO.self,
            from: Data(#"{"batter":"a","pitcher":"b","matchup":{"plateAppearances":0,"atBats":0,"hits":0},"batterSeason":{"season":2026,"asOf":"20260612"}}"#.utf8)
        )
        let emptyCurrent = try #require(GameDTOMapper.mapCurrentMatchup(empty))
        #expect(emptyCurrent.matchup == nil)
        #expect(GameProjectionFormatter.seasonLine(for: emptyCurrent.batterSeason) == nil)
    }
}
