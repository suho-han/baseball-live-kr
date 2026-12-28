import Foundation
import SwiftUI
import Testing
import BaseballLiveKRCore
import BaseballLiveKRDesignSystem
@testable import BaseballLiveKRFeatures

@MainActor
struct LiveBallparkViewTests {
    @Test func situationTextCombinesOutsAndRunners() {
        #expect(LiveSituation.text(for: makeGame(outs: 1, bases: BasesState(first: true, second: false, third: true))) == "1사 1,3루")
        #expect(LiveSituation.text(for: makeGame(outs: 0, bases: BasesState(first: true, second: true, third: true))) == "무사 만루")
        #expect(LiveSituation.text(for: makeGame(outs: 2, bases: BasesState(first: false, second: false, third: false))) == "2사 주자 없음")
    }

    @Test func battingAndFieldingTeamsFollowTheInningHalf() {
        let top = makeGame(half: .top)
        #expect(LiveSituation.battingTeam(in: top)?.id == "NC")
        #expect(LiveSituation.fieldingTeam(in: top)?.id == "KT")

        let bottom = makeGame(half: .bottom)
        #expect(LiveSituation.battingTeam(in: bottom)?.id == "KT")
        #expect(LiveSituation.fieldingTeam(in: bottom)?.id == "NC")
    }

    @Test func everyParkInTheManifestHasItsImage() {
        #expect(LiveBallparkArt.manifest.parks.contains { $0.key == LiveBallparkArt.genericKey })
        for park in LiveBallparkArt.manifest.parks {
            let date = park.validFrom ?? park.validUntil ?? "20260614"
            for venue in park.venues {
                #expect(LiveBallparkArt.parkKey(forVenue: venue, date: date) == park.key)
                #expect(LiveBallparkArt.image(forVenue: venue, date: date) != nil)
            }
        }
        #expect(LiveBallparkArt.image(forVenue: nil) != nil)
    }

    @Test func venueWithoutItsOwnParkUsesTheGenericPark() {
        let manifest = LiveBallparkArt.Manifest(parks: [
            .init(key: "generic", venues: []),
            .init(key: "gocheok", venues: ["고척"])
        ])
        #expect(LiveBallparkArt.parkKey(forVenue: "고척", in: manifest) == "gocheok")
        #expect(LiveBallparkArt.parkKey(forVenue: " 고척 ", in: manifest) == "gocheok")
        #expect(LiveBallparkArt.parkKey(forVenue: "고척스카이돔", in: manifest) == "gocheok")
        #expect(LiveBallparkArt.parkKey(forVenue: "마산", in: manifest) == "generic")
        #expect(LiveBallparkArt.parkKey(forVenue: nil, in: manifest) == "generic")
    }

    @Test func venueNameThatMovesParksIsResolvedByGameDate() {
        let manifest = LiveBallparkArt.Manifest(parks: [
            .init(key: "generic", venues: []),
            .init(key: "jamsilmain", venues: ["잠실"], validFrom: "20270101")
        ])
        #expect(LiveBallparkArt.parkKey(forVenue: "잠실", date: "20261004", in: manifest) == "generic")
        #expect(LiveBallparkArt.parkKey(forVenue: "잠실", date: "20270403", in: manifest) == "jamsilmain")
    }

    @Test func jamsilGamesUseTheExistingBallparkInEverySeason() {
        for date in ["20260614", "20270403"] {
            #expect(LiveBallparkArt.parkKey(forVenue: "잠실", date: date) == "jamsil")
            #expect(LiveBallparkArt.parkKey(forVenue: "잠실(임시)", date: date) == "jamsilmain")
        }
    }

    /// Writes each game state to `LIVE_BALLPARK_SNAPSHOT_DIR` for design review. Skipped unless the variable is set.
    @Test func writesSnapshotsWhenRequested() async throws {
        guard let directory = ProcessInfo.processInfo.environment["LIVE_BALLPARK_SNAPSHOT_DIR"] else { return }

        func weather(_ condition: WeatherCondition, _ daylight: Daylight) -> GameWeather {
            GameWeather(
                ballpark: "daejeon", condition: condition, daylight: daylight,
                attribution: WeatherAttribution(text: "Open-Meteo.com", url: URL(string: "https://open-meteo.com/")!)
            )
        }

        let cases: [(name: String, game: Game, extras: LiveBallparkExtras, width: CGFloat)] = [
            ("live", makeGame(playLog: makePlayLog(), analysis: nil), .none, 840),
            ("live-no-playlog", makeGame(), .none, 840),
            ("scheduled", makeScheduledGame(analysis: nil, lineup: nil), .none, 840),
            ("scheduled-sample", makeScheduledGame(), .none, 840),
            ("scheduled-credits", makeScheduledGame(venue: "사직", weather: weather(.partlyCloudy, .sunset)), .none, 840),
            ("final", makeFinalGame(), .none, 840),
            ("final-credits", makeFinalGame(venue: "사직"), .none, 840),
            ("daejeon-night", makeDaejeonGame(weather: weather(.clear, .night)), .none, 840),
            ("daejeon-rain", makeDaejeonGame(weather: weather(.rain, .night)), .none, 840),
            ("daejeon-snow", makeDaejeonGame(weather: weather(.snow, .night)), .none, 840),
            ("daejeon-dusk", makeDaejeonGame(weather: weather(.cloudy, .sunset)), .none, 840),
            ("daejeon-day", makeDaejeonGame(weather: weather(.clear, .day)), .none, 840),
            ("daejeon-no-weather", makeDaejeonGame(), .none, 840),
            ("daejeon-small", makeDaejeonGame(weather: weather(.clear, .night)), .none, 520),
            ("gocheok", makeParkGame(.gocheok), .none, 840),
            ("sajik", makeParkGame(.sajik, weather: weather(.partlyCloudy, .night)), .none, 840),
            ("sajik-day", makeParkGame(.sajik, weather: weather(.clear, .day)), .none, 840),
            ("daegu", makeParkGame(.daegu, weather: weather(.clear, .night)), .none, 840),
            ("daegu-day", makeParkGame(.daegu, weather: weather(.clear, .day)), .none, 840),
            ("suwon", makeParkGame(.suwon, weather: weather(.clear, .night)), .none, 840),
            ("suwon-day", makeParkGame(.suwon, weather: weather(.clear, .day)), .none, 840),
            ("changwon", makeParkGame(.changwon, weather: weather(.clear, .night)), .none, 840),
            ("changwon-day", makeParkGame(.changwon, weather: weather(.clear, .day)), .none, 840),
            ("incheon", makeParkGame(.incheon, weather: weather(.clear, .night)), .none, 840),
            ("incheon-day", makeParkGame(.incheon, weather: weather(.clear, .day)), .none, 840),
            ("jamsil", makeParkGame(.jamsil, weather: weather(.clear, .night)), .none, 840),
            ("jamsil-lg", makeParkGame(.jamsilLG, weather: weather(.clear, .night)), .none, 840),
            ("sajik-no-lineups", makeParkGame(.sajik, hasLineups: false), .none, 840),
            ("jamsil-day", makeParkGame(.jamsil, weather: weather(.clear, .day)), .none, 840),
            ("pohang", makeParkGame(.pohang, weather: weather(.clear, .night)), .none, 840),
            ("pohang-day", makeParkGame(.pohang, weather: weather(.clear, .day)), .none, 840),
            ("ulsan", makeParkGame(.ulsan, weather: weather(.clear, .night)), .none, 840),
            ("ulsan-day", makeParkGame(.ulsan, weather: weather(.clear, .day)), .none, 840),
            ("cheongju", makeParkGame(.cheongju, weather: weather(.clear, .night)), .none, 840),
            ("cheongju-day", makeParkGame(.cheongju, weather: weather(.clear, .day)), .none, 840),
            ("gwangju", makeParkGame(.gwangju, weather: weather(.clear, .night)), .none, 840),
            ("daejeon-away", makeAwayBatting(.daejeon), .none, 840),
            ("incheon-away", makeAwayBatting(.incheon), .none, 840),
            ("changwon-away", makeAwayBatting(.changwon), .none, 840),
            ("gwangju-day", makeParkGame(.gwangju, weather: weather(.clear, .day)), .none, 840)
        ]

        for item in cases {
            let game = item.game
            let viewModel = GameDetailViewModel(
                client: GameFeedClient(repository: MockGameRepository(
                    todayGames: TodayGames(date: game.date, games: [game]),
                    gameDetailsById: [game.id: GameDetail(date: game.date, game: game)]
                )),
                gameID: game.id,
                requestDate: game.date
            )
            await viewModel.load()

            for (name, scheme) in [("dark", ColorScheme.dark), ("light", ColorScheme.light)] {
                var detail = GameDetailView(viewModel: viewModel)
                detail.extras = item.extras
                let content = detail
                    .snapshotContent
                    .frame(width: item.width)
                    .background(scheme == .dark ? Color(white: 0.106) : Color(white: 0.945))
                    .environment(\.colorScheme, scheme)

                let renderer = ImageRenderer(content: content)
                renderer.scale = 2
                let image = try #require(renderer.cgImage)
                let url = URL(fileURLWithPath: directory).appendingPathComponent("detail-\(item.name)-\(name).png")
                let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
                CGImageDestinationAddImage(destination, image, nil)
                #expect(CGImageDestinationFinalize(destination))
            }
        }
    }

    /// 한화 (orange) batting at home against KIA (red) in the bottom of the sixth. 페라자 walked and
    /// 문현빈 doubled him to third, so the runners are 문현빈 on second and 페라자 on third, 노시환 is up,
    /// and the nine fielders are KIA's. Player names are sample values, not a real box score.
    /// One sample game per park, always with that park's home team at home and batting in the bottom of
    /// the sixth: a walk, then a double to left-center, so runners stand on second and third. The nine
    /// fielders belong to the visiting team. Player names are sample values, not a real box score.
    private struct ParkSample {
        let venue: String
        let away: Team
        let home: Team
        let batter: String
        let doubled: String
        let walked: String
        /// Pitcher, catcher, first, second, third, short, left, center, right.
        let fielders: [String]
        let homeStarter: String
        /// Batting order of the home team. The batter is up fourth; made-up names fill the rest.
        var homeOrder: [String] {
            ["김민준", walked, doubled, batter, "이서준", "박도윤", "최하준", "정지호", "강우진"]
        }
        var date = "20260614"

        static let daejeon = ParkSample(
            venue: "대전", away: Team(id: "HT", name: "KIA"), home: Team(id: "HH", name: "한화"),
            batter: "노시환", doubled: "문현빈", walked: "페라자",
            fielders: ["네일", "김태군", "오선우", "김선빈", "김도영", "김규성", "이창진", "김호령", "나성범"], homeStarter: "류현진"
        )
        static let gocheok = ParkSample(
            venue: "고척", away: Team(id: "LG", name: "LG"), home: Team(id: "WO", name: "키움"),
            batter: "송성문", doubled: "이주형", walked: "임지열",
            fielders: ["임찬규", "박동원", "오스틴", "신민재", "문보경", "오지환", "문성주", "박해민", "홍창기"], homeStarter: "하영민"
        )
        static let daegu = ParkSample(
            venue: "대구", away: Team(id: "OB", name: "두산"), home: Team(id: "SS", name: "삼성"),
            batter: "구자욱", doubled: "김지찬", walked: "김성윤",
            fielders: ["곽빈", "양의지", "양석환", "강승호", "임종성", "이유찬", "김민석", "정수빈", "케이브"], homeStarter: "원태인"
        )
        static let sajik = ParkSample(
            venue: "사직", away: Team(id: "NC", name: "NC"), home: Team(id: "LT", name: "롯데"),
            batter: "레이예스", doubled: "윤동희", walked: "황성빈",
            fielders: ["라일리", "김형준", "데이비슨", "박민우", "김휘집", "김주원", "권희동", "최정원", "박건우"], homeStarter: "박세웅"
        )
        static let suwon = ParkSample(
            venue: "수원", away: Team(id: "HH", name: "한화"), home: Team(id: "KT", name: "KT"),
            batter: "안현민", doubled: "김민혁", walked: "허경민",
            fielders: ["류현진", "최재훈", "채은성", "황영묵", "노시환", "심우준", "문현빈", "이원석", "이진영"], homeStarter: "고영표"
        )
        static let changwon = ParkSample(
            venue: "창원", away: Team(id: "SS", name: "삼성"), home: Team(id: "NC", name: "NC"),
            batter: "데이비슨", doubled: "박민우", walked: "김주원",
            fielders: ["원태인", "강민호", "디아즈", "류지혁", "김영웅", "이재현", "구자욱", "김지찬", "김성윤"], homeStarter: "라일리"
        )
        static let incheon = ParkSample(
            venue: "문학", away: Team(id: "LT", name: "롯데"), home: Team(id: "SK", name: "SSG"),
            batter: "최정", doubled: "박성한", walked: "최지훈",
            fielders: ["박세웅", "유강남", "나승엽", "고승민", "손호영", "전민재", "레이예스", "황성빈", "윤동희"], homeStarter: "김광현"
        )
        static let jamsil = ParkSample(
            venue: "잠실", away: Team(id: "KT", name: "KT"), home: Team(id: "OB", name: "두산"),
            batter: "양의지", doubled: "정수빈", walked: "케이브",
            fielders: ["고영표", "장성우", "황재균", "김상수", "허경민", "권동진", "김민혁", "배정대", "안현민"], homeStarter: "곽빈"
        )
        static let pohang = ParkSample(
            venue: "포항", away: Team(id: "WO", name: "키움"), home: Team(id: "SS", name: "삼성"),
            batter: "구자욱", doubled: "김지찬", walked: "김성윤",
            fielders: ["하영민", "김건희", "최주환", "송성문", "여동욱", "어준서", "이주형", "박주홍", "임지열"], homeStarter: "원태인"
        )
        static let ulsan = ParkSample(
            venue: "울산", away: Team(id: "OB", name: "두산"), home: Team(id: "LT", name: "롯데"),
            batter: "레이예스", doubled: "윤동희", walked: "황성빈",
            fielders: ["곽빈", "양의지", "양석환", "강승호", "임종성", "이유찬", "김민석", "정수빈", "케이브"], homeStarter: "박세웅"
        )
        static let cheongju = ParkSample(
            venue: "청주", away: Team(id: "NC", name: "NC"), home: Team(id: "HH", name: "한화"),
            batter: "노시환", doubled: "문현빈", walked: "페라자",
            fielders: ["라일리", "김형준", "데이비슨", "박민우", "김휘집", "김주원", "권희동", "최정원", "박건우"], homeStarter: "류현진"
        )
        static let gwangju = ParkSample(
            venue: "광주", away: Team(id: "SK", name: "SSG"), home: Team(id: "HT", name: "KIA"),
            batter: "김도영", doubled: "김선빈", walked: "김호령",
            fielders: ["김광현", "이지영", "고명준", "정준재", "최정", "박성한", "에레디아", "최지훈", "한유섬"], homeStarter: "양현종"
        )
        static let jamsilLG = ParkSample(
            venue: "잠실", away: Team(id: "WO", name: "키움"), home: Team(id: "LG", name: "LG"),
            batter: "문보경", doubled: "오스틴", walked: "신민재",
            fielders: ["하영민", "김건희", "최주환", "송성문", "여동욱", "어준서", "이주형", "박주홍", "임지열"], homeStarter: "임찬규"
        )

        var lineups: TeamLineups {
            func batters(_ names: [String], _ positions: [String], _ hits: [Int]) -> [LineupBatter] {
                names.indices.map {
                    LineupBatter(battingOrder: $0 + 1, position: positions[$0], name: names[$0], atBats: $0 < 4 ? 3 : 2, hits: hits[$0])
                }
            }
            // The visitors' designated hitter bats fourth; their eight fielders fill the rest.
            let visitors = [fielders[7], fielders[3], fielders[8], "한지훈", fielders[2], fielders[4], fielders[6], fielders[1], fielders[5]]
            return TeamLineups(
                away: TeamLineup(
                    batters: batters(visitors, ["8", "4", "9", "D", "3", "5", "7", "2", "6"], [1, 1, 0, 2, 1, 0, 1, 1, 0]),
                    pitcher: LineupPitcher(name: fielders[0], pitches: 84, strikeouts: 6)
                ),
                home: TeamLineup(
                    batters: batters(homeOrder, ["8", "7", "9", "5", "3", "D", "4", "2", "6"], [1, 0, 2, 1, 1, 1, 0, 1, 1]),
                    pitcher: LineupPitcher(name: homeStarter, pitches: 91, strikeouts: 4)
                )
            )
        }
    }

    private func makeDaejeonGame(weather: GameWeather? = nil) -> Game {
        makeParkGame(.daejeon, weather: weather)
    }

    private func makeParkGame(_ sample: ParkSample, weather: GameWeather? = nil, hasLineups: Bool = true) -> Game {
        let bottom6 = InningState(number: 6, half: .bottom)
        let field = sample.fielders
        return Game(
            id: "\(sample.date)\(sample.away.id)\(sample.home.id)0",
            date: sample.date,
            venue: sample.venue,
            weather: weather,
            startTime: nil,
            status: .live,
            awayTeam: sample.away,
            homeTeam: sample.home,
            score: Score(away: 3, home: 4),
            inning: bottom6,
            count: CountState(balls: 2, strikes: 1, outs: 1),
            bases: BasesState(first: false, second: true, third: true),
            runners: BaseRunners(second: BaseRunner(battingOrder: 3, name: sample.doubled), third: BaseRunner(battingOrder: 2, name: sample.walked)),
            defense: Defense(
                teamId: sample.away.id, pitcher: field[0], catcher: field[1], first: field[2], second: field[3], third: field[4],
                short: field[5], left: field[6], center: field[7], right: field[8]
            ),
            lineups: hasLineups ? sample.lineups : nil,
            current: CurrentMatchup(
                batter: sample.batter,
                pitcher: field[0],
                batterSeason: BatterSeason(
                    season: 2026, asOf: "20260612", games: 61, atBats: 230, hits: 66, homeRuns: 14, rbi: 51, avg: 0.287, obp: 0.358, slg: 0.513, ops: 0.871
                ),
                pitcherSeason: PitcherSeason(
                    season: 2026, asOf: "20260614", wins: 7, losses: 3, inningsPitchedOuts: 247, strikeouts: 88, era: 2.84, whip: 1.09,
                    strikeoutsPerNine: 9.6, walksPerNine: 2.1, opponentOps: 0.64
                ),
                scoringPosition: ScoringPositionNote(avg: 0.345, seasonAvg: 0.287, comparedToSeason: .higher),
                matchup: MatchupRecord(
                    plateAppearances: 5, atBats: 4, hits: 2, homeRuns: 1, walks: 1, avg: 0.5,
                    games: 2, from: "20260418", to: "20260520",
                    recent: [
                        ("20260520", 7, "좌월 홈런 (홈런거리:120M)"), ("20260520", 4, "볼넷"), ("20260520", 2, "유격수 땅볼 아웃"),
                        ("20260418", 6, "중견수 앞 1루타"), ("20260418", 3, "우익수 플라이 아웃")
                    ].map { MatchupPlateAppearance(date: $0.0, inning: InningState(number: $0.1, half: .bottom), text: $0.2) }
                )
            ),
            probablePitchers: ProbablePitchers(away: ProbablePitcher(name: field[0]), home: ProbablePitcher(name: sample.homeStarter)),
            recentPlay: "6회말 \(sample.home.name) \(sample.doubled) 좌중간 2루타, 1사 2,3루",
            playLog: PlayLog(source: "kbo-official", plays: [
                Play(id: "6b-2", kind: .atBat, inning: bottom6, batter: sample.doubled, result: "좌중간 2루타",
                     runners: [PlayRunner(name: sample.walked, fromBase: 1, text: "3루까지 진루", scored: false)],
                     contact: .batted, battedBall: BattedBall(zone: .leftCenter, kind: .double)),
                Play(id: "6b-1", kind: .atBat, inning: bottom6, batter: sample.walked, result: "볼넷", contact: Play.Contact.none),
                Play(id: "4b-1", kind: .atBat, inning: InningState(number: 4, half: .bottom), batter: sample.batter, result: "중견수 앞 1루타"),
                Play(id: "3b-1", kind: .atBat, inning: InningState(number: 3, half: .bottom), batter: sample.batter, result: "삼진 아웃"),
                Play(id: "1b-1", kind: .atBat, inning: InningState(number: 1, half: .bottom), batter: sample.batter, result: "유격수 땅볼 아웃")
            ]),
            boxScore: BoxScore(
                away: TeamBoxScore(runs: 3, hits: 7, errors: 0, walks: 2),
                home: TeamBoxScore(runs: 4, hits: 8, errors: 1, walks: 3),
                linescore: [(1, 0, 1), (2, 2, 0), (3, 0, 0), (4, 0, 3), (5, 1, 0)].map { InningScore(inning: $0.0, away: $0.1, home: $0.2) }
                    + [InningScore(inning: 6, away: 0, home: nil)]
            ),
            sourceMeta: SourceMeta(rawStatusCode: "1", rawTopBottomCode: "B", fetchedAt: "2026-06-14T19:42:00.000+09:00")
        )
    }

    /// The same game in the top of the sixth: the visitors' fourth batter against the home starter.
    private func makeAwayBatting(_ sample: ParkSample) -> Game {
        let game = makeParkGame(sample)
        let top6 = InningState(number: 6, half: .top)
        let order = sample.homeOrder
        return Game(
            id: game.id, date: game.date, venue: game.venue, startTime: nil, status: .live,
            awayTeam: game.awayTeam, homeTeam: game.homeTeam, score: game.score, inning: top6, count: game.count,
            bases: BasesState(first: false, second: false, third: false),
            defense: Defense(
                teamId: game.homeTeam.id, pitcher: sample.homeStarter, catcher: order[7], first: order[4], second: "고은성", third: order[3],
                short: order[8], left: order[6], center: order[0], right: order[2]
            ),
            lineups: game.lineups,
            current: CurrentMatchup(
                batter: "한지훈", pitcher: sample.homeStarter,
                batterSeason: game.current?.batterSeason, pitcherSeason: game.current?.pitcherSeason
            ),
            probablePitchers: game.probablePitchers,
            recentPlay: nil,
            playLog: PlayLog(source: "kbo-official", plays: [
                Play(id: "4t-1", kind: .atBat, inning: InningState(number: 4, half: .top), batter: "한지훈", result: "우중간 2루타"),
                Play(id: "2t-1", kind: .atBat, inning: InningState(number: 2, half: .top), batter: "한지훈", result: "우익수 플라이 아웃")
            ]),
            boxScore: BoxScore(
                away: TeamBoxScore(runs: 3, hits: 7, errors: 0, walks: 2), home: TeamBoxScore(runs: 4, hits: 8, errors: 1, walks: 3),
                linescore: game.boxScore?.linescore.filter { $0.inning < 6 } ?? []
            ),
            sourceMeta: game.sourceMeta
        )
    }

    @Test func battedBallFlightsFitThePark() throws {
        let fence: [[Double]] = [[-45, 99, 2.4], [0, 122, 2.4], [26, 108, 2.4], [26.1, 108, 8.0], [45, 95, 8.0]]
        let homer = try #require(BattedBallPath.flight(for: BattedBall(zone: .right, kind: .homeRun), fence: fence))
        let wall = BattedBallPath.fenceDistance(at: homer.angle, fence: fence)
        // The ball is still above the 8 m wall where it crosses the fence.
        let crossing = BattedBallPath.point(of: homer, at: wall.distance / homer.distance)
        #expect(homer.distance > wall.distance)
        #expect(crossing.z > wall.height)

        let double = try #require(BattedBallPath.flight(for: BattedBall(zone: .leftCenter, kind: .double), fence: fence))
        #expect(double.distance < BattedBallPath.fenceDistance(at: double.angle, fence: fence).distance)

        #expect(BattedBallPath.flight(for: BattedBall(zone: nil, kind: .single), fence: fence) == nil)
        #expect(BattedBallPath.flight(for: BattedBall(zone: .left, kind: nil), fence: fence) == nil)
        #expect(BattedBallPath.flight(for: BattedBall(zone: .left, kind: .flyBall, isFoul: true), fence: fence) == nil)
    }

    @Test func projectionAgreesWithTheBaseAnchors() {
        let d = 27.432 / 2.0.squareRoot()
        let first = LiveBallparkProjection.unitPoint(x: d, y: d)
        let ring = LiveBallparkAnchors.ring(for: .first).center
        #expect(abs(first.x - ring.x) < 0.003)
        #expect(abs(first.y - ring.y) < 0.003)
        let home = LiveBallparkProjection.unitPoint(x: 0, y: 0)
        #expect(abs(home.y - LiveBallparkAnchors.home.y) < 0.003)
    }

    @Test func everyPairOfClubsCanBeToldApart() {
        let clubs = ["LG", "OB", "HT", "LT", "SK", "HH", "NC", "KT", "SS", "WO"]
        for home in clubs {
            for away in clubs where away != home {
                let paints = TeamPaintResolver.paints(away: Team(id: away, name: away), home: Team(id: home, name: home))
                // Each club always shows its own main color on boxes and tags.
                #expect(paints.home.fill == TeamColorResolver.color(forTeamID: home))
                #expect(paints.away.fill == TeamColorResolver.color(forTeamID: away))
                // The two crowds never wear colors that read as the same.
                #expect(
                    TeamPaintResolver.distance(paints.away.crowd, paints.home.crowd) >= TeamPaintResolver.minimumSeparation,
                    "\(away) at \(home)"
                )
                // Close main colors: the visitors carry a border that stands out from the home color.
                if TeamPaintResolver.distance(paints.away.fill, paints.home.fill) < TeamPaintResolver.minimumSeparation {
                    let accent = paints.away.accent
                    #expect(accent != nil, "\(away) at \(home)")
                    if let accent {
                        #expect(TeamPaintResolver.distance(accent, paints.home.fill) >= TeamPaintResolver.minimumSeparation)
                    }
                } else {
                    #expect(paints.away.accent == nil)
                }
            }
        }
    }

    @Test func fielderNamesNeverComeFromTheBattingSide() {
        let game = makeDaejeonGame()
        let names = LiveSituation.fielderNames(in: game)
        #expect(names[.thirdBase] == "김도영")
        #expect(names.count == 8)

        // A defense list left over from the other half-inning: its pitcher is not the one on the mound.
        let stale = Game(
            id: game.id, date: game.date, venue: game.venue, startTime: nil, status: .live,
            awayTeam: game.awayTeam, homeTeam: game.homeTeam, score: game.score, inning: game.inning,
            count: game.count, bases: game.bases, runners: game.runners,
            defense: Defense(teamId: "HT", pitcher: "류현진", catcher: "최재훈", third: "노시환"),
            current: game.current, probablePitchers: game.probablePitchers, recentPlay: nil, sourceMeta: game.sourceMeta
        )
        #expect(LiveSituation.fielderNames(in: stale).isEmpty)

        // No pitcher listed to compare: the batter and runners are still kept out of the field.
        let partial = Game(
            id: game.id, date: game.date, venue: game.venue, startTime: nil, status: .live,
            awayTeam: game.awayTeam, homeTeam: game.homeTeam, score: game.score, inning: game.inning,
            count: game.count, bases: game.bases, runners: game.runners,
            defense: Defense(teamId: "HT", catcher: "김태군", third: "노시환", left: "문현빈"),
            current: game.current, probablePitchers: game.probablePitchers, recentPlay: nil, sourceMeta: game.sourceMeta
        )
        #expect(LiveSituation.fielderNames(in: partial) == [.catcher: "김태군"])

        // A list for the team at bat, or with no team at all, shows no names.
        for teamId in ["HH", nil] as [String?] {
            let wrongSide = Game(
                id: game.id, date: game.date, venue: game.venue, startTime: nil, status: .live,
                awayTeam: game.awayTeam, homeTeam: game.homeTeam, score: game.score, inning: game.inning,
                count: game.count, bases: game.bases, runners: game.runners,
                defense: Defense(teamId: teamId, pitcher: "네일", catcher: "김태군"),
                current: game.current, probablePitchers: game.probablePitchers, recentPlay: nil, sourceMeta: game.sourceMeta
            )
            #expect(LiveSituation.fielderNames(in: wrongSide).isEmpty)
        }
    }

    @Test func parkScreensLieInsideThePicture() {
        let picture = CGSize(width: 800, height: 450)
        for park in LiveBallparkArt.manifest.parks {
            // The seats hide nearly all of the board at 잠실(임시), so its picture keeps the rendered one.
            #expect((park.screens ?? []).isEmpty == (park.key == "jamsilmain"), "\(park.key)")
            for screen in park.screens ?? [] {
                let placement = ParkScreenPlacement(screen: screen, in: picture)
                #expect(placement.corners.allSatisfy { CGRect(origin: .zero, size: picture).contains($0) }, "\(park.key)")
                // The text box stays within two points of every corner.
                let box = [
                    CGPoint.zero, CGPoint(x: placement.size.width, y: 0),
                    CGPoint(x: placement.size.width, y: placement.size.height), CGPoint(x: 0, y: placement.size.height)
                ].map { $0.applying(placement.transform) }
                for (corner, text) in zip(placement.corners, box) {
                    #expect(hypot(corner.x - text.x, corner.y - text.y) < 2, "\(park.key)")
                }
            }
        }
    }

    @Test func parkScreenLayoutFollowsItsSizeAndData() {
        #expect(ParkScreenBoard.layout(for: CGSize(width: 118, height: 65), hasLineups: true) == .full)
        // An older server sends no lineups.
        #expect(ParkScreenBoard.layout(for: CGSize(width: 118, height: 65), hasLineups: false) == .brief)
        #expect(ParkScreenBoard.layout(for: CGSize(width: 92, height: 29), hasLineups: true) == .full)
        #expect(ParkScreenBoard.layout(for: CGSize(width: 57, height: 18), hasLineups: true) == .brief)
        #expect(ParkScreenBoard.layout(for: CGSize(width: 28, height: 24), hasLineups: true) == .portrait)
        #expect(ParkScreenBoard.layout(for: CGSize(width: 93, height: 14), hasLineups: true) == .linescore)
    }

    @Test func parkBoardSwapsFieldersWithTheHalfInning() {
        let game = makeAwayBatting(.changwon)
        let columns = ParkScoreboardColumn.pair(for: .style(for: game), in: game)
        guard case let .lineup(batting, _) = columns.left, case let .field(fielding, names) = columns.right else {
            Issue.record("unexpected columns")
            return
        }
        #expect(batting.id == "SS")
        #expect(fielding.id == "NC")
        #expect(names[.centerField] == "김민준")
    }

    @Test func parkScreenShortensResults() {
        #expect(ParkScreenBoard.shortResult("유격수 땅볼 아웃") == "땅볼")
        #expect(ParkScreenBoard.shortResult("중견수 앞 1루타") == "안타")
        #expect(ParkScreenBoard.shortResult("좌월 홈런 (홈런거리:120M)") == "홈런")
        #expect(ParkScreenBoard.shortResult("우익수 플라이 아웃") == "뜬공")
        #expect(ParkScreenBoard.shortResult("삼진 아웃") == "삼진")
    }

    @Test func scoreboardFollowsTheParkAndAtJamsilTheHomeTeam() {
        #expect(ParkScoreboardStyle.style(for: makeParkGame(.jamsil)).palette == .jamsilOB)
        #expect(ParkScoreboardStyle.style(for: makeParkGame(.jamsilLG)).palette == .jamsilLG)
        #expect(ParkScoreboardStyle.style(for: makeParkGame(.daegu)).left == .homeLineup)
        #expect(ParkScoreboardStyle.style(parkKey: "masan", homeTeamID: "NC").palette == .neutral)
    }

    @Test func scoreboardColumnsUseOnlyTheDataTheyHave() {
        let game = makeParkGame(.gocheok)
        let columns = ParkScoreboardColumn.pair(for: .style(for: game), in: game)
        // Bottom of the sixth: the visitors field, the home team bats.
        guard case let .field(fielding, names) = columns.left, case let .lineup(batting, lineup) = columns.right else {
            Issue.record("unexpected columns")
            return
        }
        #expect(fielding.id == "LG")
        #expect(names[.catcher] == "박동원")
        #expect(batting.id == "WO")
        #expect(lineup.batters[3].name == game.current?.batter)

        // An older server sends no lineups: the fielders alone are left.
        let older = makeParkGame(.sajik, hasLineups: false)
        let fallback = ParkScoreboardColumn.pair(for: .style(for: older), in: older)
        #expect(fallback.left == nil)
        guard case .field = fallback.right else {
            Issue.record("expected the fielders")
            return
        }
    }

    @Test func matchupSectionLeavesOutWhatTheBoardShows() {
        let details = LiveMatchupDetails(game: makeParkGame(.sajik))
        #expect(details.pitcherLines == ["7승 3패 · 82⅓이닝 · 88K", "K/9 9.6 · BB/9 2.1 · 피OPS .640"])
        #expect(details.batterLines == ["시즌 기록 6.12 기준"])
        #expect(details.scoringPosition?.avg == 0.345)

        // Names and the count alone are on the board, so the section goes away.
        #expect(LiveMatchupDetails(game: makeGame()).isEmpty)
    }

    @Test func lastBattedBallOnlyComesFromTheHalfInningBeingPlayed() {
        let game = makeDaejeonGame()
        #expect(LiveSituation.lastBattedBall(in: game)?.kind == .double)
        #expect(LiveSituation.lastBattedBall(in: makeGame(playLog: makePlayLog())) == nil)
    }

    @Test func playLogSectionTitlesNameTheBattingTeam() {
        let game = makeGame()
        let top = PlaySection(inning: InningState(number: 8, half: .top), plays: [])
        let bottom = PlaySection(inning: InningState(number: 8, half: .bottom), plays: [])
        #expect(PlayLogSection.title(for: top, in: game) == "8회초 NC 공격")
        #expect(PlayLogSection.title(for: bottom, in: game) == "8회말 KT 공격")
        #expect(PlayLogSection.sectionKey(top, index: 0) != PlayLogSection.sectionKey(bottom, index: 1))
    }

    @Test func playLogBadgeShowsLinescoreRunsNotScoringPlays() {
        let linescore = [InningScore(inning: 4, away: 4, home: 0), InningScore(inning: 5, away: nil, home: nil)]
        let game = makeGame(linescore: linescore)
        func section(_ number: Int, _ half: InningHalf, isScoring: Bool) -> PlaySection {
            let inning = InningState(number: number, half: half)
            return PlaySection(inning: inning, plays: [
                Play(id: "p", kind: .atBat, inning: inning, batter: "데이비슨", result: "좌익수 뒤 홈런", isScoring: isScoring)
            ])
        }

        #expect(PlayLogSection.scoringText(for: section(4, .top, isScoring: true), in: game) == "득점 4")
        #expect(PlayLogSection.scoringText(for: section(4, .bottom, isScoring: false), in: game) == nil)
        #expect(PlayLogSection.scoringText(for: section(5, .top, isScoring: true), in: game) == "득점")
        #expect(PlayLogSection.scoringText(for: section(5, .top, isScoring: false), in: game) == nil)
    }

    @Test func originNoteAppearsOnlyForRuleMadeText() {
        #expect(AnalysisOriginNote.text(for: nil) == nil)
        #expect(AnalysisOriginNote.text(for: TeamAnalysis(keyPoints: ["득점권"])) == nil)
        #expect(AnalysisOriginNote.text(for: TeamAnalysis(keyPoints: ["득점권"], origin: .rule, basis: [.currentSeason])) == "기록 기반 자동 문구")
        #expect(
            AnalysisOriginNote.text(for: TeamAnalysis(keyPoints: ["득점권"], origin: .rule, basis: [.previousSeason]))
                == "기록 기반 자동 문구 · 지난해 기록 포함"
        )
    }

    private func makePlayLog() -> PlayLog {
        let top5 = InningState(number: 5, half: .top)
        let bottom4 = InningState(number: 4, half: .bottom)
        let top4 = InningState(number: 4, half: .top)
        return PlayLog(source: "kbo-official", plays: [
            Play(id: "5t-3", kind: .atBat, inning: top5, batter: "김주원", result: "우익수 앞 1루타",
                 runners: [PlayRunner(name: "서호철", fromBase: 1, text: "3루까지 진루", scored: false)]),
            Play(id: "5t-2", kind: .atBat, inning: top5, batter: "서호철", result: "볼넷"),
            Play(id: "5t-1", kind: .atBat, inning: top5, batter: "김형준", result: "삼진 아웃", detail: "헛스윙 삼진"),
            Play(id: "4b-3", kind: .atBat, inning: bottom4, batter: "문상철", result: "유격수 땅볼 아웃", detail: "유격수->1루수 송구아웃"),
            Play(id: "4b-2", kind: .substitution, inning: bottom4, batter: nil, result: "투수 김준원 → 투수 류진욱"),
            Play(id: "4b-1", kind: .atBat, inning: bottom4, batter: "강백호", result: "중견수 뜬공 아웃"),
            Play(id: "4t-2", kind: .atBat, inning: top4, batter: "데이비슨", result: "좌익수 뒤 2루타", detail: "좌익수 키 넘기는 타구",
                 runners: [PlayRunner(name: "박민우", fromBase: 1, text: "홈인", scored: true)], isScoring: true),
            Play(id: "4t-1", kind: .atBat, inning: top4, batter: "박민우", result: "볼넷")
        ])
    }

    private func makeScheduledGame(
        analysis: TeamAnalysis? = TeamAnalysis(
            awaySummary: "한화는 선발이 6이닝을 버텨 주면 불펜 운용에 여유가 생깁니다.",
            homeSummary: "키움은 로젠버그의 초반 제구가 관건입니다.",
            keyPoints: ["좌완 선발 맞대결", "한화 최근 5경기 3승", "고척 인조잔디 타구 속도"]
        ),
        lineup: LineupPreview? = LineupPreview(away: ["이원석", "페라자", "문현빈"], home: ["송성문", "이주형", "최주환"]),
        venue: String = "고척",
        weather: GameWeather? = nil
    ) -> Game {
        Game(
            id: "20260614HHWO0",
            date: "20260614",
            venue: venue,
            weather: weather,
            startTime: Date(timeIntervalSince1970: 1_781_433_000),
            broadcastChannels: ["SPOTV"],
            status: .scheduled,
            awayTeam: Team(id: "HH", name: "한화"),
            homeTeam: Team(id: "WO", name: "키움"),
            score: Score(away: 0, home: 0),
            inning: nil,
            count: nil,
            bases: nil,
            current: nil,
            probablePitchers: ProbablePitchers(
                away: ProbablePitcher(name: "왕옌청", record: PitcherSeasonSummary(wins: 5, losses: 4, era: 3.41, whip: 1.18)),
                home: ProbablePitcher(name: "로젠버그", record: PitcherSeasonSummary(wins: 7, losses: 3, era: 2.87, whip: 1.06))
            ),
            recentPlay: nil,
            teamRecords: TeamRecords(
                away: TeamRecordSummary(wins: 34, losses: 31, draws: 1, rank: 5, streak: "1승"),
                home: TeamRecordSummary(wins: 27, losses: 39, draws: 2, rank: 10, streak: "2패")
            ),
            lineupPreview: lineup,
            analysis: analysis,
            sourceMeta: SourceMeta(rawStatusCode: "0", rawTopBottomCode: nil, fetchedAt: "2026-06-14T17:42:00.000+09:00")
        )
    }

    private func makeFinalGame(venue: String = "잠실") -> Game {
        Game(
            id: "20260614LGOB0",
            date: "20260614",
            venue: venue,
            startTime: Date(timeIntervalSince1970: 1_781_424_000),
            broadcastChannels: ["KBS N SPORTS"],
            pitcherDecisions: PitcherDecisions(win: "임찬규", loss: "곽빈", save: "유영찬"),
            status: .final,
            awayTeam: Team(id: "LG", name: "LG"),
            homeTeam: Team(id: "OB", name: "두산"),
            score: Score(away: 5, home: 3),
            inning: nil,
            count: nil,
            bases: nil,
            current: nil,
            probablePitchers: ProbablePitchers(away: ProbablePitcher(name: "임찬규"), home: ProbablePitcher(name: "곽빈")),
            recentPlay: nil,
            teamRecords: TeamRecords(
                away: TeamRecordSummary(wins: 41, losses: 24, draws: 1, rank: 1, streak: "3승"),
                home: TeamRecordSummary(wins: 30, losses: 35, draws: 1, rank: 8, streak: "2패")
            ),
            boxScore: BoxScore(
                away: TeamBoxScore(runs: 5, hits: 9, errors: 0, walks: 3),
                home: TeamBoxScore(runs: 3, hits: 7, errors: 1, walks: 2),
                linescore: [
                    (1, 0, 1), (2, 2, 0), (3, 0, 0), (4, 0, 2), (5, 1, 0), (6, 0, 0), (7, 2, 0), (8, 0, 0), (9, 0, 0)
                ].map { InningScore(inning: $0.0, away: $0.1, home: $0.2) }
            ),
            analysis: TeamAnalysis(keyPoints: ["7회 2사 후 역전 적시타", "LG 불펜 3이닝 무실점"]),
            sourceMeta: SourceMeta(rawStatusCode: "3", rawTopBottomCode: nil, fetchedAt: "2026-06-14T21:42:00.000+09:00")
        )
    }

    private func makeGame(
        outs: Int = 1,
        bases: BasesState = BasesState(first: true, second: false, third: true),
        half: InningHalf = .top,
        venue: String = "수원",
        playLog: PlayLog? = nil,
        analysis: TeamAnalysis? = TeamAnalysis(keyPoints: ["1사 1,3루", "한 점 차 접전", "KT 불펜 대기"]),
        linescore: [InningScore] = [
            InningScore(inning: 1, away: 0, home: 0),
            InningScore(inning: 2, away: 1, home: 0),
            InningScore(inning: 3, away: 0, home: 1),
            InningScore(inning: 4, away: 1, home: 0),
            InningScore(inning: 5, away: nil, home: nil)
        ]
    ) -> Game {
        Game(
            id: "20260614NCKT0",
            date: "20260614",
            venue: venue,
            startTime: nil,
            status: .live,
            awayTeam: Team(id: "NC", name: "NC"),
            homeTeam: Team(id: "KT", name: "KT"),
            score: Score(away: 2, home: 1),
            inning: InningState(number: 5, half: half),
            count: CountState(balls: 1, strikes: 2, outs: outs),
            bases: bases,
            current: CurrentMatchup(batter: "박민우", pitcher: "고영표"),
            probablePitchers: ProbablePitchers(
                away: ProbablePitcher(name: "김준원"),
                home: ProbablePitcher(name: "고영표")
            ),
            recentPlay: "5회초 NC 박민우 타석, 1사 1,3루 기회",
            playLog: playLog,
            boxScore: BoxScore(
                away: TeamBoxScore(runs: 2, hits: 6, errors: 0, walks: 2),
                home: TeamBoxScore(runs: 1, hits: 4, errors: 1, walks: 1),
                linescore: linescore
            ),
            analysis: analysis,
            sourceMeta: SourceMeta(rawStatusCode: "1", rawTopBottomCode: "T", fetchedAt: "2026-06-14T17:42:00.000+09:00")
        )
    }
}
