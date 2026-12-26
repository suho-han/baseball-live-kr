import Foundation
import Combine
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif

@MainActor
public final class GameDetailViewModel: ObservableObject {
    public enum State: Equatable {
        case idle
        case loading
        case loaded
        case failed(message: String)
    }

    public let gameID: String
    public let requestDate: String?

    @Published public private(set) var state: State
    @Published public private(set) var game: Game?
    @Published public private(set) var lastUpdatedAt: Date?

    private let client: GameFeedClient
    private let now: @Sendable () -> Date

    public init(
        client: GameFeedClient,
        gameID: String,
        requestDate: String?,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.client = client
        self.gameID = gameID
        self.requestDate = requestDate
        self.now = now
        self.state = .idle
        self.game = nil
        self.lastUpdatedAt = nil
    }

    public var isLoading: Bool {
        state == .loading
    }

    public func loadIfNeeded() async {
        guard state == .idle else { return }
        await load()
    }

    /// The game on screen is from an earlier response because the latest refresh failed.
    public var isShowingStaleGame: Bool {
        guard game != nil, case .failed = state else { return false }
        return true
    }

    public func load() async {
        await load(showsLoading: true)
    }

    private func load(showsLoading: Bool) async {
        if game == nil, showsLoading {
            state = .loading
        }

        do {
            let response = try await client.fetchGameDetail(gameId: gameID, date: requestDate)
            game = response.game
            lastUpdatedAt = now()
            state = .loaded
        } catch {
            // Leaving the screen cancels a background refresh; keep the loaded game as is.
            if Task.isCancelled, game != nil { return }
            state = .failed(message: Self.message(for: error))
        }
    }

    public func refresh() async {
        await load()
    }

    /// Keeps an unfinished game up to date, retrying after failures, until the calling task is cancelled.
    public func refreshUntilFinished() async {
        while needsRefresh {
            do {
                try await Task.sleep(for: client.pollingInterval)
            } catch {
                return
            }

            // Keep an error message on screen instead of flashing the loading view on every retry.
            await load(showsLoading: false)
        }
    }

    private var needsRefresh: Bool {
        guard let game else { return state != .loaded }
        return Self.canStillChange(game.status)
    }

    private static func canStillChange(_ status: GameStatus) -> Bool {
        switch status {
        case .scheduled, .live, .delayed, .unknown:
            return true
        case .final, .cancelled:
            return false
        }
    }

    private static func message(for error: Error) -> String {
        if error is URLError {
            return "백엔드 서버에 연결할 수 없습니다. 설정에서 Backend URL을 확인해 주세요."
        }

        if let localizedError = error as? LocalizedError,
           let description = localizedError.errorDescription,
           description.isEmpty == false {
            return description
        }

        return "경기 상세 데이터를 불러오지 못했습니다."
    }
}
