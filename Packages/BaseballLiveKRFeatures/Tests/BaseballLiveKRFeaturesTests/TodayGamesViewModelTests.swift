import Foundation
import Combine
import BaseballLiveKRCore
import Testing
@testable import BaseballLiveKRFeatures

@MainActor
struct TodayGamesViewModelTests {
    @Test func loadOrdersGamesUsingSharedCoreRule() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [
                            makeGame(id: "final", status: .final, startHour: 18),
                            makeGame(id: "scheduled", status: .scheduled, startHour: 19),
                            makeGame(id: "live", status: .live, startHour: 17)
                        ]
                    )
                )
            ),
            filter: .all,
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in },
            now: { Date(timeIntervalSince1970: 1_781_254_800) }
        )

        await viewModel.load()

        #expect(viewModel.state == .loaded)
        #expect(viewModel.visibleGames.map(\.id) == ["live", "scheduled", "final"])
        #expect(viewModel.lastUpdatedAt == Date(timeIntervalSince1970: 1_781_254_800))
    }

    @Test func initialListShowsEveryGameWithLiveFirst() async {
        let viewModel = makeViewModel(games: [
            makeGame(id: "final", status: .final, startHour: 14),
            makeGame(id: "live", status: .live, startHour: 17)
        ])

        await viewModel.load()

        #expect(viewModel.filter == .all)
        #expect(viewModel.visibleGames.map(\.id) == ["live", "final"])
    }

    @Test func finishedGamesStayVisibleInTheEvening() async {
        let viewModel = makeViewModel(games: [makeGame(id: "final", status: .final, startHour: 18)])

        await viewModel.load()

        #expect(viewModel.visibleGames.map(\.id) == ["final"])
    }

    @Test func leagueListStartsWithTodayInsteadOfTheFirstOfTheMonth() {
        let dates = ["20260601", "20260611", "20260612", "20260613", "20260630"]

        #expect(
            TodayGamesView.orderedLeagueDates(dates, liveDates: [], activeDate: "20260612")
                == ["20260612", "20260613", "20260630", "20260611", "20260601"]
        )
        #expect(
            TodayGamesView.orderedLeagueDates(dates, liveDates: ["20260611"], activeDate: "20260612")
                == ["20260611", "20260612", "20260613", "20260630", "20260601"]
        )
    }

    @Test func spotlightGameAndTeamRecordIgnoreOtherDaysInTheMonth() async {
        let oldRecords = TeamRecords(
            away: TeamRecordSummary(wins: 30, losses: 25, draws: 0, rank: 7),
            home: TeamRecordSummary(wins: 31, losses: 24, draws: 0, rank: 6)
        )
        let standing = TeamStanding(team: Team(id: "LG", name: "LG"), wins: 40, losses: 25, draws: 0, rank: 2)
        let repository = StandingsScriptRepository(
            todayGames: TodayGames(date: "20260612", games: [
                makeGame(id: "first-of-month", status: .final, date: "20260601", startHour: 18, teamRecords: oldRecords)
            ]),
            standings: [.success([standing])]
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(3_600)),
            selectedTeamID: "LG",
            loadSelectedTeamID: { "LG" },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.spotlightGame == nil)
        #expect(viewModel.selectedTeamRecord?.rank == 2)
    }

    @Test func spotlightGameIgnoresTheListFilter() async {
        let viewModel = makeViewModel(games: [makeGame(id: "final", status: .final, startHour: 18)])

        await viewModel.load()
        viewModel.setFilter(.scheduled)

        #expect(viewModel.visibleGames.isEmpty)
        #expect(viewModel.spotlightGame?.id == "final")
    }

    @Test func scoreIsHiddenUntilTheGameStarts() {
        #expect(makeGame(id: "a", status: .cancelled, startHour: 17).showsScore == false)
        #expect(makeGame(id: "b", status: .scheduled, startHour: 17).showsScore == false)
        #expect(makeGame(id: "c", status: .live, startHour: 17).showsScore)
        #expect(makeGame(id: "d", status: .final, startHour: 17).showsScore)
    }

    @Test func standingsFailureKeepsTheLoadedTable() async {
        let full = TeamStanding(team: Team(id: "LG", name: "LG"), wins: 40, losses: 20, draws: 1, rank: 1, winRate: "0.667", recentTen: "7승0무3패", gamesBack: "-")
        let records = TeamRecords(
            away: TeamRecordSummary(wins: 40, losses: 20, draws: 1, rank: 1),
            home: TeamRecordSummary(wins: 30, losses: 30, draws: 1, rank: 5)
        )
        let repository = StandingsScriptRepository(
            todayGames: TodayGames(date: "20260612", games: [makeGame(id: "g", status: .live, startHour: 17, teamRecords: records)]),
            standings: [.success([full]), .failure(TestError.offline)]
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(3_600)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()
        await viewModel.refresh()

        #expect(viewModel.standings == [full])
        #expect(viewModel.standingsState == .loaded)
    }

    @Test func offSeasonUsesTheStandingsForTheSelectedTeam() async {
        let standing = TeamStanding(team: Team(id: "HH", name: "한화"), wins: 80, losses: 60, draws: 4, rank: 4, streak: "2패")
        let repository = StandingsScriptRepository(todayGames: TodayGames(date: "20261225", games: []), standings: [.success([standing])])
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(3_600)),
            selectedTeamID: "HH",
            loadSelectedTeamID: { "HH" },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.selectedTeamRecord?.rank == 4)
        #expect(viewModel.isOffSeason)
        #expect(viewModel.standingsSeason == 2026)

        var states: [TodayGamesViewModel.State] = []
        let cancellable = viewModel.$state.sink { states.append($0) }
        await viewModel.refresh()
        #expect(states.contains(.loading) == false)
        cancellable.cancel()
    }

    @Test(arguments: [("20270110", 2026, true), ("20270320", 2026, false), ("20270401", 2027, false), ("20261114", 2026, false), ("20261115", 2026, true)])
    func seasonFollowsTheCalendar(date: String, season: Int, isOffSeason: Bool) async {
        let standing = TeamStanding(team: Team(id: "HH", name: "한화"), wins: 80, losses: 60, draws: 4, rank: 4)
        let repository = StandingsScriptRepository(todayGames: TodayGames(date: date, games: []), standings: [.success([standing])])
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(3_600)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.standingsSeason == season)
        #expect(viewModel.isOffSeason == isOffSeason)
    }

    @Test func connectionFailureDoesNotPointToAMissingSetting() async {
        let repository = ScriptedGameRepository(
            responses: [.failure(URLError(.cannotConnectToHost))],
            fallback: TodayGames(date: "20260612", games: [])
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(3_600)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.errorMessage == "서버에 연결하지 못했습니다. 잠시 후 다시 시도해 주세요.")
    }

    private func makeViewModel(games: [Game]) -> TodayGamesViewModel {
        TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(todayGames: TodayGames(date: "20260612", games: games)),
                pollingInterval: .seconds(3_600)
            ),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )
    }

    @Test func setFilterNarrowsVisibleGames() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [
                            makeGame(id: "live", status: .live, startHour: 17),
                            makeGame(id: "delayed", status: .delayed, startHour: 18),
                            makeGame(id: "scheduled", status: .scheduled, startHour: 19)
                        ]
                    )
                )
            ),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()
        viewModel.setFilter(.scheduled)

        #expect(viewModel.visibleGames.map(\.id) == ["scheduled", "delayed"])
    }

    @Test func selectedTeamGameAppearsFirstInLeagueList() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [
                            makeGame(
                                id: "live-other",
                                status: .live,
                                startHour: 17,
                                awayTeam: Team(id: "KT", name: "KT"),
                                homeTeam: Team(id: "NC", name: "NC")
                            ),
                            makeGame(
                                id: "scheduled-favorite",
                                status: .scheduled,
                                startHour: 19,
                                awayTeam: Team(id: "LG", name: "LG"),
                                homeTeam: Team(id: "OB", name: "두산")
                            ),
                            makeGame(
                                id: "final-other",
                                status: .final,
                                startHour: 18,
                                awayTeam: Team(id: "HH", name: "한화"),
                                homeTeam: Team(id: "SS", name: "삼성")
                            )
                        ]
                    )
                )
            ),
            filter: .all,
            selectedTeamID: "LG",
            loadSelectedTeamID: { "LG" },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.leagueGames.map { $0.id } == ["scheduled-favorite", "live-other", "final-other"])
        #expect(viewModel.visibleGames.map { $0.id } == ["scheduled-favorite", "live-other", "final-other"])
    }

    @Test func dashboardSummaryCountsGameStates() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [
                            makeGame(id: "live", status: .live, startHour: 17),
                            makeGame(id: "scheduled", status: .scheduled, startHour: 18),
                            makeGame(id: "delayed", status: .delayed, startHour: 19),
                            makeGame(id: "final", status: .final, startHour: 20),
                            makeGame(id: "cancelled", status: .cancelled, startHour: 21)
                        ]
                    )
                )
            ),
            filter: .all,
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        let summary = viewModel.dashboardSummary
        #expect(summary.totalGames == 5)
        #expect(summary.liveGames == 1)
        #expect(summary.scheduledGames == 2)
        #expect(summary.finalGames == 2)
        #expect(summary.headline == "LG 0:0 두산")
        #expect(summary.detail == "진행 중 · 잠실 · 전체 5경기 · 진행 1 · 예정 2 · 종료 2")
    }

    @Test func dashboardSummaryFocusesSelectedTeamGame() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [
                            makeGame(
                                id: "favorite",
                                status: .scheduled,
                                startHour: 19,
                                awayTeam: Team(id: "LG", name: "LG"),
                                homeTeam: Team(id: "OB", name: "두산")
                            ),
                            makeGame(
                                id: "other-live",
                                status: .live,
                                startHour: 17,
                                awayTeam: Team(id: "KT", name: "KT"),
                                homeTeam: Team(id: "NC", name: "NC")
                            )
                        ]
                    )
                )
            ),
            filter: .all,
            selectedTeamID: "LG",
            loadSelectedTeamID: { "LG" },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        let summary = viewModel.dashboardSummary
        #expect(summary.headline == "LG vs 두산")
        #expect(summary.detail == "19:30 예정 · 잠실 · 전체 2경기 · 진행 1 · 예정 1 · 종료 0")
    }

    @Test func dashboardSummaryKeepsSelectedTeamNoGameCopy() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [
                            makeGame(
                                id: "other-live",
                                status: .live,
                                startHour: 17,
                                awayTeam: Team(id: "KT", name: "KT"),
                                homeTeam: Team(id: "NC", name: "NC")
                            )
                        ]
                    )
                )
            ),
            filter: .all,
            selectedTeamID: "LG",
            loadSelectedTeamID: { "LG" },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        let summary = viewModel.dashboardSummary
        #expect(summary.headline == "오늘은 LG 경기가 없습니다")
        #expect(summary.detail == "전체 1경기 · 진행 1 · 예정 0 · 종료 0")
    }

    @Test func finishedGameTodayStaysAheadOfOtherDaysInTheMonth() async {
        let viewModel = makeMonthViewModel(games: [
            makeGame(id: "first-of-month", status: .final, date: "20260601", startHour: 18),
            makeGame(id: "today", status: .final, startHour: 18),
            makeGame(id: "tomorrow", status: .scheduled, date: "20260613", startHour: 18)
        ])

        await viewModel.load()

        #expect(viewModel.menuBarGame?.id == "today")
        #expect(viewModel.favoriteGame?.id == "today")
        #expect(viewModel.dashboardSummary.totalGames == 1)
        #expect(viewModel.visibleGames.map(\.id) == ["today"])
        #expect(viewModel.leagueGames.count == 3)
    }

    @Test func dayWithoutATeamGameShowsNoScoreFromAnotherDay() async {
        let viewModel = makeMonthViewModel(games: [
            makeGame(id: "first-of-month", status: .final, date: "20260601", startHour: 18)
        ])

        await viewModel.load()

        #expect(viewModel.menuBarGame == nil)
        #expect(viewModel.dashboardSummary.headline == "오늘은 LG 경기가 없습니다")
        #expect(viewModel.dashboardSummary.detail == "전체 0경기 · 진행 0 · 예정 0 · 종료 0")
    }

    @Test func activeDateIsReadyWhenGamesArePublished() async {
        let viewModel = makeMonthViewModel(games: [makeGame(id: "today", status: .live, startHour: 18)])
        var publishedDate: String?
        let cancellable = viewModel.$games.dropFirst().sink { _ in
            publishedDate = viewModel.activeDateString
        }

        await viewModel.load()

        #expect(publishedDate == "20260612")
        cancellable.cancel()
    }

    @Test func loadStoresFriendlyFailureMessage() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: FailingGameRepository()),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in },
            now: { Date(timeIntervalSince1970: 1_781_254_800) }
        )

        await viewModel.load()

        #expect(viewModel.state == .failed(message: "서버에 연결할 수 없습니다."))
        #expect(viewModel.errorMessage == "서버에 연결할 수 없습니다.")
        #expect(viewModel.lastUpdatedAt == nil)
    }

    @Test func loadStoresTeamStandings() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(date: "20260612", games: []),
                    teamStandings: TeamStandings(
                        date: "20260612",
                        standings: [
                            TeamStanding(
                                team: Team(id: "LG", name: "LG"),
                                wins: 41,
                                losses: 24,
                                draws: 0,
                                rank: 1,
                                streak: "2승",
                                winRate: "0.631",
                                recentTen: "7승0무3패",
                                gamesBack: "0"
                            )
                        ]
                    )
                )
            ),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.standingsState == .loaded)
        #expect(viewModel.standings.first?.team.id == "LG")
        #expect(viewModel.standings.first?.recentTen == "7승0무3패")
    }

    @Test func standingsFailureDoesNotFailLoadedGames() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: StandingsFailingRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [makeGame(id: "live", status: .live, startHour: 17)]
                    )
                )
            ),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.state == .loaded)
        #expect(viewModel.games.map(\.id) == ["live"])
        #expect(viewModel.standingsState == .failed(message: "서버에 연결할 수 없습니다."))
    }

    @Test func gamesFailureDoesNotBlockLoadedStandings() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: GamesFailingStandingsRepository(
                    teamStandings: TeamStandings(
                        date: "20260612",
                        standings: [
                            TeamStanding(
                                team: Team(id: "LG", name: "LG"),
                                wins: 41,
                                losses: 24,
                                draws: 0,
                                rank: 1,
                                streak: "2승"
                            )
                        ]
                    )
                )
            ),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.state == .failed(message: "서버에 연결할 수 없습니다."))
        #expect(viewModel.standingsState == .loaded)
        #expect(viewModel.standings.map(\.team.id) == ["LG"])
    }

    @Test func standingsFailureUsesGameRecordFallback() async {
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: StandingsFailingRepository(
                    todayGames: TodayGames(
                        date: "20260612",
                        games: [
                            makeGame(
                                id: "fallback",
                                status: .live,
                                startHour: 17,
                                teamRecords: TeamRecords(
                                    away: TeamRecordSummary(wins: 39, losses: 24, draws: 2, rank: 2, streak: "1승"),
                                    home: TeamRecordSummary(wins: 41, losses: 22, draws: 1, rank: 1, streak: "3승")
                                )
                            )
                        ]
                    )
                )
            ),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()

        #expect(viewModel.state == .loaded)
        #expect(viewModel.standingsState == .loaded)
        #expect(viewModel.standings.map(\.team.id) == ["OB", "LG"])
        #expect(viewModel.standings.first?.rank == 1)
        #expect(viewModel.standings.first?.streak == "3승")
    }

    @Test func loadWithoutDatePreservesExplicitRequestDate() async {
        let repository = RecordingGameRepository(
            todayGames: TodayGames(
                date: "20260612",
                games: [makeGame(id: "live", status: .live, startHour: 17)]
            )
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load(date: "2026-06-12")
        await viewModel.load()

        #expect(viewModel.requestDate == "2026-06-12")
        let requestedDates = await repository.requestedDates
        #expect(requestedDates.count >= 2)
        #expect(requestedDates.allSatisfy { $0 == "2026-06-12" })
    }

    @Test func repeatedIdenticalLoadDoesNotPublishGamesAgain() async {
        let game = makeGame(id: "live", status: .live, startHour: 17)
        let clock = TestClock(Date(timeIntervalSince1970: 1_781_254_800))
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(
                repository: MockGameRepository(
                    todayGames: TodayGames(date: "20260612", games: [game])
                )
            ),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in },
            now: { clock.now }
        )

        await viewModel.load()
        clock.now += 60
        var publishedGames: [[Game]] = []
        let cancellable = viewModel.$games.dropFirst().sink { games in
            publishedGames.append(games)
        }

        await viewModel.load()

        #expect(publishedGames.isEmpty)
        #expect(viewModel.games == [game])
        #expect(viewModel.lastUpdatedAt == clock.now)
        cancellable.cancel()
    }

    @Test func unchangedSuccessfulReloadRecoversFailedState() async throws {
        let game = makeGame(id: "live", status: .live, startHour: 17)
        let repository = RecoveringGameRepository(
            responses: [
                .success(TodayGames(date: "20260612", games: [game])),
                .failure(TestError.offline),
                .success(TodayGames(date: "20260612", games: [game]))
            ]
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(3_600)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()
        try await waitUntilState(viewModel, equals: .failed(message: "서버에 연결할 수 없습니다."))

        await viewModel.load()

        #expect(viewModel.state == .loaded)
        #expect(viewModel.games == [game])
    }

    @Test func pollingRecoversWithoutUserActionAfterStreamFailure() async throws {
        let initialGame = makeGame(id: "live", status: .live, startHour: 17)
        let updatedGame = makeGame(id: "live", status: .final, startHour: 17)
        let repository = ScriptedGameRepository(
            responses: [
                .success(TodayGames(date: "20260612", games: [initialGame])),
                .failure(TestError.offline)
            ],
            fallback: TodayGames(date: "20260612", games: [updatedGame])
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .milliseconds(20)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()
        try await waitUntilFetchCount(repository, isAtLeast: 4)

        #expect(viewModel.state == .loaded)
        #expect(viewModel.games == [updatedGame])
    }

    @Test func pollingStartsAfterInitialLoadFails() async throws {
        let game = makeGame(id: "live", status: .live, startHour: 17)
        let repository = ScriptedGameRepository(
            responses: [.failure(TestError.offline)],
            fallback: TodayGames(date: "20260612", games: [game])
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .milliseconds(20)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()
        try await waitUntilFetchCount(repository, isAtLeast: 3)

        #expect(viewModel.state == .loaded)
        #expect(viewModel.menuBarGame == game)
    }

    @Test func loadIfNeededRetriesAfterFailedLoad() async {
        let game = makeGame(id: "live", status: .live, startHour: 17)
        let repository = ScriptedGameRepository(
            responses: [.failure(TestError.offline)],
            fallback: TodayGames(date: "20260612", games: [game])
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(3_600)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.loadIfNeeded()

        #expect(viewModel.state == .failed(message: "서버에 연결할 수 없습니다."))

        await viewModel.loadIfNeeded()

        #expect(viewModel.state == .loaded)
        #expect(viewModel.games == [game])
    }

    @Test func pollingIdenticalPayloadDoesNotPublishGamesAgain() async throws {
        let game = makeGame(id: "live", status: .live, startHour: 17)
        let repository = SequenceGameRepository(
            todayGamesResponses: [
                TodayGames(date: "20260612", games: [game]),
                TodayGames(date: "20260612", games: [game])
            ]
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(60)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )

        await viewModel.load()
        var publishedGames: [[Game]] = []
        let cancellable = viewModel.$games.dropFirst().sink { games in
            publishedGames.append(games)
        }

        try await waitUntilFetchCount(repository, isAtLeast: 2)

        #expect(publishedGames.isEmpty)
        #expect(viewModel.games == [game])
        cancellable.cancel()
    }

    @Test func pollingChangedPayloadPublishesImmediately() async throws {
        let initialGame = makeGame(id: "scheduled", status: .scheduled, startHour: 19)
        let liveGame = makeGame(id: "live", status: .live, startHour: 17)
        let repository = SequenceGameRepository(
            todayGamesResponses: [
                TodayGames(date: "20260612", games: [initialGame]),
                TodayGames(date: "20260612", games: [liveGame])
            ]
        )
        let viewModel = TodayGamesViewModel(
            client: GameFeedClient(repository: repository, pollingInterval: .seconds(60)),
            loadSelectedTeamID: { nil },
            saveSelectedTeamID: { _ in }
        )
        var publishedGames: [[Game]] = []
        let cancellable = viewModel.$games.dropFirst().sink { games in
            publishedGames.append(games)
        }

        await viewModel.load()
        try await waitUntilGames(viewModel, equal: [liveGame])

        #expect(publishedGames.contains([liveGame]))
        #expect(viewModel.games == [liveGame])
        cancellable.cancel()
    }
}

@MainActor
private func makeMonthViewModel(games: [Game]) -> TodayGamesViewModel {
    TodayGamesViewModel(
        client: GameFeedClient(
            repository: MockGameRepository(todayGames: TodayGames(date: "20260612", games: games))
        ),
        filter: .all,
        selectedTeamID: "LG",
        loadSelectedTeamID: { "LG" },
        saveSelectedTeamID: { _ in }
    )
}

private func makeGame(
    id: String,
    status: GameStatus,
    date: String = "20260612",
    startHour: Int,
    awayTeam: Team = Team(id: "LG", name: "LG"),
    homeTeam: Team = Team(id: "OB", name: "두산"),
    teamRecords: TeamRecords? = nil
) -> Game {
    let calendar = Calendar(identifier: .gregorian)
    let startTime = calendar.date(from: DateComponents(
        timeZone: TimeZone(identifier: "Asia/Seoul"),
        year: 2026,
        month: 6,
        day: 12,
        hour: startHour,
        minute: 30
    ))

    return Game(
        id: id,
        date: date,
        venue: "잠실",
        startTime: startTime,
        status: status,
        awayTeam: awayTeam,
        homeTeam: homeTeam,
        score: Score(away: 0, home: 0),
        inning: nil,
        count: nil,
        bases: nil,
        current: nil,
        probablePitchers: ProbablePitchers(
            away: ProbablePitcher(name: nil),
            home: ProbablePitcher(name: nil)
        ),
        recentPlay: nil,
        teamRecords: teamRecords,
        sourceMeta: SourceMeta(rawStatusCode: nil, rawTopBottomCode: nil, fetchedAt: "2026-06-12T10:05:00.000Z")
    )
}

private func waitUntilFetchCount(
    _ repository: some FetchCountingRepository,
    isAtLeast expectedCount: Int
) async throws {
    for _ in 0..<100 {
        if await repository.fetchCount >= expectedCount {
            return
        }

        try await Task.sleep(for: .milliseconds(10))
    }

    #expect(Bool(false), "Timed out waiting for fetch count \(expectedCount)")
}

@MainActor
private func waitUntilGames(_ viewModel: TodayGamesViewModel, equal expectedGames: [Game]) async throws {
    for _ in 0..<100 {
        if viewModel.games == expectedGames {
            return
        }

        try await Task.sleep(for: .milliseconds(10))
    }

    #expect(Bool(false), "Timed out waiting for games update")
}

@MainActor
private func waitUntilState(_ viewModel: TodayGamesViewModel, equals expectedState: TodayGamesViewModel.State) async throws {
    for _ in 0..<100 {
        if viewModel.state == expectedState {
            return
        }

        try await Task.sleep(for: .milliseconds(10))
    }

    #expect(Bool(false), "Timed out waiting for state \(expectedState)")
}

private protocol FetchCountingRepository: Actor {
    var fetchCount: Int { get }
}

private actor SequenceGameRepository: GameRepository, FetchCountingRepository {
    private let todayGamesResponses: [TodayGames]
    private(set) var fetchCount = 0

    init(todayGamesResponses: [TodayGames]) {
        self.todayGamesResponses = todayGamesResponses
    }

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        defer { fetchCount += 1 }
        let index = min(fetchCount, todayGamesResponses.count - 1)
        return todayGamesResponses[index]
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        let games = todayGamesResponses[min(fetchCount, todayGamesResponses.count - 1)].games
        return GameDetail(date: date ?? "", game: games.first(where: { $0.id == gameId }))
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        TeamStandings(date: date ?? "", standings: [])
    }
}

private actor ScriptedGameRepository: GameRepository, FetchCountingRepository {
    private var responses: [Result<TodayGames, Error>]
    private let fallback: TodayGames
    private(set) var fetchCount = 0

    init(responses: [Result<TodayGames, Error>], fallback: TodayGames) {
        self.responses = responses
        self.fallback = fallback
    }

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        defer { fetchCount += 1 }

        guard responses.isEmpty == false else { return fallback }
        return try responses.removeFirst().get()
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        GameDetail(date: date ?? "", game: fallback.games.first(where: { $0.id == gameId }))
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        TeamStandings(date: date ?? "", standings: [])
    }
}

private actor RecoveringGameRepository: GameRepository {
    private var responses: [Result<TodayGames, Error>]

    init(responses: [Result<TodayGames, Error>]) {
        self.responses = responses
    }

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        let response = responses.isEmpty
            ? Result<TodayGames, Error>.success(TodayGames(date: date ?? "", games: []))
            : responses.removeFirst()
        return try response.get()
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        GameDetail(date: date ?? "", game: nil)
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        TeamStandings(date: date ?? "", standings: [])
    }
}

private struct FailingGameRepository: GameRepository, Sendable {
    func fetchTodayGames(date: String?) async throws -> TodayGames {
        throw TestError.offline
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        throw TestError.offline
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        throw TestError.offline
    }
}

private actor RecordingGameRepository: GameRepository {
    let todayGames: TodayGames
    private(set) var requestedDates: [String?] = []

    init(todayGames: TodayGames) {
        self.todayGames = todayGames
    }

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        requestedDates.append(date)
        return todayGames
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        GameDetail(date: todayGames.date, game: todayGames.games.first(where: { $0.id == gameId }))
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        TeamStandings(date: todayGames.date, standings: [])
    }
}

private struct StandingsFailingRepository: GameRepository, Sendable {
    let todayGames: TodayGames

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        todayGames
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        GameDetail(date: todayGames.date, game: todayGames.games.first(where: { $0.id == gameId }))
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        throw TestError.offline
    }
}

private struct GamesFailingStandingsRepository: GameRepository, Sendable {
    let teamStandings: TeamStandings

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        throw TestError.offline
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        throw TestError.offline
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        teamStandings
    }
}

private enum TestError: LocalizedError {
    case offline

    var errorDescription: String? {
        switch self {
        case .offline:
            return "서버에 연결할 수 없습니다."
        }
    }
}

private final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Date

    init(_ value: Date) {
        self.value = value
    }

    var now: Date {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }
}

private actor StandingsScriptRepository: GameRepository {
    private let todayGames: TodayGames
    private var standings: [Result<[TeamStanding], Error>]

    init(todayGames: TodayGames, standings: [Result<[TeamStanding], Error>]) {
        self.todayGames = todayGames
        self.standings = standings
    }

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        todayGames
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        GameDetail(date: todayGames.date, game: nil)
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        let response = standings.count > 1 ? standings.removeFirst() : standings[0]
        return TeamStandings(date: todayGames.date, standings: try response.get())
    }
}
