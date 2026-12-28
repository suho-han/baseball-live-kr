import Foundation
import BaseballLiveKRCore
import Testing
@testable import BaseballLiveKRFeatures

@MainActor
struct GameDetailViewModelTests {
    @Test func refreshRecoversAfterFirstLoadFails() async {
        let viewModel = makeViewModel(
            responses: [.failure(DetailTestError.offline), .success(makeGame(status: .live))],
            fallback: makeGame(status: .final)
        )

        await viewModel.loadIfNeeded()
        #expect(viewModel.game == nil)
        #expect(viewModel.isShowingStaleGame == false)

        // Returns by itself once the game is final.
        await viewModel.refreshUntilFinished()

        #expect(viewModel.state == .loaded)
        #expect(viewModel.game?.status == .final)
    }

    @Test func failedRefreshMarksLoadedGameAsStaleUntilNextSuccess() async {
        let viewModel = makeViewModel(
            responses: [.success(makeGame(status: .live)), .failure(DetailTestError.offline)],
            fallback: makeGame(status: .final)
        )

        await viewModel.load()
        #expect(viewModel.isShowingStaleGame == false)

        await viewModel.refresh()
        #expect(viewModel.game?.status == .live)
        #expect(viewModel.isShowingStaleGame)

        await viewModel.refresh()
        #expect(viewModel.game?.status == .final)
        #expect(viewModel.isShowingStaleGame == false)
    }

    private func makeViewModel(responses: [Result<Game, Error>], fallback: Game) -> GameDetailViewModel {
        GameDetailViewModel(
            client: GameFeedClient(
                repository: ScriptedDetailRepository(responses: responses, fallback: fallback),
                pollingInterval: .milliseconds(5)
            ),
            gameID: fallback.id,
            requestDate: fallback.date
        )
    }

    private func makeGame(status: GameStatus) -> Game {
        Game(
            id: "detail",
            date: "20260612",
            venue: "잠실",
            startTime: nil,
            status: status,
            awayTeam: Team(id: "LG", name: "LG"),
            homeTeam: Team(id: "OB", name: "두산"),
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
            teamRecords: nil,
            sourceMeta: SourceMeta(rawStatusCode: nil, rawTopBottomCode: nil, fetchedAt: "2026-06-12T10:05:00.000Z")
        )
    }
}

private enum DetailTestError: Error {
    case offline
}

private actor ScriptedDetailRepository: GameRepository {
    private var responses: [Result<Game, Error>]
    private let fallback: Game

    init(responses: [Result<Game, Error>], fallback: Game) {
        self.responses = responses
        self.fallback = fallback
    }

    func fetchTodayGames(date: String?) async throws -> TodayGames {
        TodayGames(date: date ?? "", games: [fallback])
    }

    func fetchGameDetail(gameId: String, date: String?) async throws -> GameDetail {
        let game = responses.isEmpty ? fallback : try responses.removeFirst().get()
        return GameDetail(date: date ?? "", game: game)
    }

    func fetchTeamStandings(date: String?) async throws -> TeamStandings {
        TeamStandings(date: date ?? "", standings: [])
    }
}
