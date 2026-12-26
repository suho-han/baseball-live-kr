import Foundation
import Combine
#if canImport(BaseballLiveKRCore)
import BaseballLiveKRCore
#endif

public struct TodayDashboardSummary: Equatable, Sendable {
    public let totalGames: Int
    public let liveGames: Int
    public let scheduledGames: Int
    public let finalGames: Int
    public let headline: String
    public let detail: String
}

@MainActor
public final class TodayGamesViewModel: ObservableObject {
    public enum State: Equatable {
        case idle
        case loading
        case loaded
        case failed(message: String)
    }

    public enum TeamStandingsState: Equatable {
        case idle
        case loading
        case loaded
        case failed(message: String)
    }

    public let title: String
    @Published public var filter: GameListFilter {
        didSet { updateDerivedState() }
    }
    @Published public private(set) var selectedTeamID: String?
    @Published public private(set) var state: State
    @Published public private(set) var games: [Game]
    @Published public private(set) var standingsState: TeamStandingsState
    @Published public private(set) var standings: [TeamStanding]
    @Published public private(set) var lastUpdatedAt: Date?
    @Published public private(set) var requestDate: String?
    @Published public private(set) var responseDate: String?

    private var client: GameFeedClient
    private let now: @Sendable () -> Date
    private let loadSelectedTeamID: @Sendable () -> String?
    private let saveSelectedTeamID: @Sendable (String?) -> Void
    private var pollingTask: Task<Void, Never>?
    private var pollingDate: String?
    private var needsStandingsReload = false
    private var usesFallbackStandings = false
    private var derivedState = DerivedState.empty

    public convenience init(
        client: GameFeedClient,
        title: String = "오늘 경기",
        filter: GameListFilter = .all,
        selectedTeamID: String? = nil,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        let selectionStore = UserDefaultsMyTeamSelectionStore()
        self.init(
            client: client,
            title: title,
            filter: filter,
            selectedTeamID: selectedTeamID,
            loadSelectedTeamID: {
                selectionStore.loadSelectedTeamID()
            },
            saveSelectedTeamID: { teamID in
                selectionStore.saveSelectedTeamID(teamID)
            },
            now: now
        )
    }

    init(
        client: GameFeedClient,
        title: String = "오늘 경기",
        filter: GameListFilter = .all,
        selectedTeamID: String? = nil,
        loadSelectedTeamID: @escaping @Sendable () -> String?,
        saveSelectedTeamID: @escaping @Sendable (String?) -> Void,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.client = client
        self.title = title
        self.filter = filter
        self.loadSelectedTeamID = loadSelectedTeamID
        self.saveSelectedTeamID = saveSelectedTeamID
        self.selectedTeamID = selectedTeamID ?? loadSelectedTeamID()
        self.state = .idle
        self.games = []
        self.standingsState = .idle
        self.standings = []
        self.lastUpdatedAt = nil
        self.requestDate = nil
        self.responseDate = nil
        self.pollingTask = nil
        self.pollingDate = nil
        self.now = now
        updateDerivedState()
    }

    deinit {
        pollingTask?.cancel()
    }
    @MainActor
    private struct DerivedState {
        let todaysGames: [Game]
        let visibleGames: [Game]
        let allTeams: [KboTeamOption]
        let favoriteGame: Game?
        let spotlightGame: Game?
        let leagueGames: [Game]
        let dashboardSummary: TodayDashboardSummary

        static let empty = DerivedState(
            games: [],
            filter: .all,
            selectedTeamID: nil,
            requestDate: nil,
            responseDate: nil
        )

        init(
            games: [Game],
            filter: GameListFilter,
            selectedTeamID: String?,
            requestDate: String?,
            responseDate: String?
        ) {
            let activeDate = requestDate ?? responseDate ?? ""
            let todaysGames = TodayGames(date: activeDate, games: games).gamesOnDate
            let visibleGames = TodayGames(date: activeDate, games: todaysGames).orderedGames(
                filter: filter,
                preferredTeamID: selectedTeamID
            )
            let leagueGames = TodayGames(date: activeDate, games: games).orderedGames(
                filter: filter,
                preferredTeamID: selectedTeamID
            )
            let allOrderedGames = TodayGames(date: activeDate, games: todaysGames).orderedGames(
                filter: .all,
                preferredTeamID: selectedTeamID
            )
            let allTeams = KboTeamOption.sortedByStandings(games: games)
            let selectedTeam = selectedTeamID.flatMap { teamID in
                allTeams.first(where: { $0.id == teamID })
            }
            let favoriteGame = selectedTeamID.flatMap { teamID in
                allOrderedGames.first(where: { $0.involves(teamID: teamID) })
            }

            let liveGames = todaysGames.filter { $0.status == .live }.count
            let scheduledGames = todaysGames.filter { $0.status == .scheduled || $0.status == .delayed }.count
            let finalGames = todaysGames.filter { $0.status == .final || $0.status == .cancelled }.count
            let countsText = TodayGamesViewModel.countsText(
                totalGames: todaysGames.count,
                liveGames: liveGames,
                scheduledGames: scheduledGames,
                finalGames: finalGames
            )

            let headline: String
            let detail: String
            if let favoriteGame {
                headline = TodayGamesViewModel.headline(for: favoriteGame)
                detail = TodayGamesViewModel.detail(for: favoriteGame, countsText: countsText)
            } else if let selectedTeam {
                headline = "오늘은 \(selectedTeam.name) 경기가 없습니다"
                detail = countsText
            } else if let spotlightGame = allOrderedGames.first {
                headline = TodayGamesViewModel.headline(for: spotlightGame)
                detail = TodayGamesViewModel.detail(for: spotlightGame, countsText: countsText)
            } else {
                headline = "오늘 편성된 경기가 없습니다"
                detail = countsText
            }

            self.todaysGames = todaysGames
            self.visibleGames = visibleGames
            self.allTeams = allTeams
            self.favoriteGame = favoriteGame
            self.spotlightGame = allOrderedGames.first
            self.leagueGames = leagueGames
            self.dashboardSummary = TodayDashboardSummary(
                totalGames: todaysGames.count,
                liveGames: liveGames,
                scheduledGames: scheduledGames,
                finalGames: finalGames,
                headline: headline,
                detail: detail
            )
        }
    }

    /// Games of the active date. `games` and `leagueGames` hold the whole month.
    public var todaysGames: [Game] {
        derivedState.todaysGames
    }

    public var visibleGames: [Game] {
        derivedState.visibleGames
    }

    public var isLoading: Bool {
        state == .loading
    }

    public var allTeams: [KboTeamOption] {
        derivedState.allTeams
    }

    public var selectedTeam: KboTeamOption? {
        guard let selectedTeamID else { return nil }
        return allTeams.first(where: { $0.id == selectedTeamID })
    }

    public var favoriteGame: Game? {
        derivedState.favoriteGame
    }

    /// First game of the day regardless of the list filter; nil only when there are no games.
    public var spotlightGame: Game? {
        derivedState.spotlightGame
    }

    /// Season record of the selected team, taken from the standings when it has no game today.
    public var selectedTeamRecord: TeamRecordSummary? {
        guard let selectedTeamID else { return nil }

        for game in todaysGames {
            if game.awayTeam.id == selectedTeamID, let record = game.teamRecords?.away {
                return record
            }

            if game.homeTeam.id == selectedTeamID, let record = game.teamRecords?.home {
                return record
            }
        }

        return standings.first(where: { $0.team.id == selectedTeamID }).map { standing in
            TeamRecordSummary(
                wins: standing.wins,
                losses: standing.losses,
                draws: standing.draws,
                rank: standing.rank,
                streak: standing.streak
            )
        }
    }

    /// Year of the season the standings belong to. Early in the year the last full season is still listed.
    public var standingsSeason: Int? {
        guard standings.isEmpty == false,
              activeDateString.count == 8,
              let year = Int(activeDateString.prefix(4)),
              let month = Int(activeDateString.dropFirst(4).prefix(2)) else {
            return nil
        }

        let playedGames = standings.map { $0.wins + $0.losses + $0.draws }.max() ?? 0
        return month <= 3 && playedGames >= 100 ? year - 1 : year
    }

    /// Mid-November to the end of February, when no KBO games are scheduled.
    public var isOffSeason: Bool {
        guard activeDateString.count == 8,
              let monthDay = Int(activeDateString.suffix(4)) else {
            return false
        }

        return monthDay >= 1115 || monthDay < 301
    }

    /// Game whose score is shown next to the menu bar icon.
    public var menuBarGame: Game? {
        favoriteGame ?? todaysGames.first(where: { $0.status == .live })
    }

    public var leagueGames: [Game] {
        derivedState.leagueGames
    }

    public var dashboardSummary: TodayDashboardSummary {
        derivedState.dashboardSummary
    }

    public var standingsErrorMessage: String? {
        guard case let .failed(message) = standingsState else { return nil }
        return message
    }

    public var activeDateString: String {
        requestDate ?? responseDate ?? ""
    }

    public var errorMessage: String? {
        guard case let .failed(message) = state else { return nil }
        return message
    }

    public func selectTeam(_ teamID: String?) {
        selectedTeamID = teamID
        updateDerivedState()
        saveSelectedTeamID(teamID)
    }

    public func setFilter(_ filter: GameListFilter) {
        self.filter = filter
    }

    public func loadIfNeeded(date: String? = nil) async {
        switch state {
        case .idle, .failed:
            await load(date: date)
        case .loading, .loaded:
            break
        }
    }

    public func load(date: String? = nil) async {
        if let date {
            requestDate = date
            updateDerivedState()
        }
        let effectiveRequestDate = requestDate

        if games.isEmpty, state != .loaded {
            state = .loading
        }
        if standings.isEmpty {
            standingsState = .loading
        }

        do {
            let response = try await client.fetchTodayGames(date: effectiveRequestDate)
            applyTodayGames(response, timestamp: now())
            restartPollingIfNeeded(date: effectiveRequestDate)
        } catch {
            state = .failed(message: Self.message(for: error))
            restartPollingIfNeeded(date: effectiveRequestDate, delaysFirstFetch: true)
        }

        await loadStandings(date: effectiveRequestDate)
    }

    public func refresh() async {
        await load(date: requestDate)
    }

    public func updateClient(_ client: GameFeedClient) async {
        pollingTask?.cancel()
        pollingTask = nil
        pollingDate = nil
        self.client = client
        state = .idle
        games = []
        standingsState = .idle
        standings = []
        lastUpdatedAt = nil
        responseDate = nil
        updateDerivedState()
        await load(date: requestDate)
    }

    public func makeDetailViewModel(for game: Game) -> GameDetailViewModel {
        GameDetailViewModel(
            client: client,
            gameID: game.id,
            requestDate: requestDate ?? game.date,
            now: now
        )
    }

    private func updateDerivedState() {
        derivedState = DerivedState(
            games: games,
            filter: filter,
            selectedTeamID: selectedTeamID,
            requestDate: requestDate,
            responseDate: responseDate
        )
    }
    private static func message(for error: Error) -> String {
        if error is URLError {
            return "서버에 연결하지 못했습니다. 잠시 후 다시 시도해 주세요."
        }

        if let localizedError = error as? LocalizedError,
           let description = localizedError.errorDescription,
           description.isEmpty == false {
            return description
        }

        return "경기 데이터를 불러오지 못했습니다."
    }

    nonisolated private static func headline(for game: Game) -> String {
        switch game.status {
        case .scheduled, .delayed, .cancelled, .unknown:
            return "\(game.awayTeam.name) vs \(game.homeTeam.name)"
        case .live, .final:
            return GameProjectionFormatter.scoreLine(for: game)
        }
    }

    nonisolated private static func detail(for game: Game, countsText: String) -> String {
        var parts: [String] = []

        if game.status == .live, game.inning == nil {
            parts.append(shortStatusText(for: game.status))
        } else if let gameStateText = GameProjectionFormatter.inningText(for: game), gameStateText.isEmpty == false {
            parts.append(gameStateText)
        } else {
            parts.append(shortStatusText(for: game.status))
        }

        if let venue = game.venue?.trimmingCharacters(in: .whitespacesAndNewlines), venue.isEmpty == false {
            parts.append(venue)
        }

        parts.append(countsText)
        return parts.joined(separator: " · ")
    }

    nonisolated private static func countsText(totalGames: Int, liveGames: Int, scheduledGames: Int, finalGames: Int) -> String {
        "전체 \(totalGames)경기 · 진행 \(liveGames) · 예정 \(scheduledGames) · 종료 \(finalGames)"
    }

    nonisolated private static func shortStatusText(for status: GameStatus) -> String {
        switch status {
        case .scheduled:
            return "예정"
        case .live:
            return "진행 중"
        case .final:
            return "종료"
        case .delayed:
            return "지연"
        case .cancelled:
            return "취소"
        case .unknown:
            return "확인 중"
        }
    }

    private func loadStandings(date: String?) async {
        if standings.isEmpty {
            standingsState = .loading
        }

        do {
            let response = try await client.fetchTeamStandings(date: date)
            standings = response.standings
            standingsState = .loaded
            needsStandingsReload = false
            usesFallbackStandings = false
        } catch {
            needsStandingsReload = true

            // Records from the games lack the win rate, games back and last ten, so keep a full table once loaded.
            if standings.isEmpty == false, usesFallbackStandings == false {
                standingsState = .loaded
                return
            }

            let fallbackStandings = standingsFromGameRecords()
            if fallbackStandings.isEmpty {
                standingsState = .failed(message: Self.message(for: error))
            } else {
                standings = fallbackStandings
                usesFallbackStandings = true
                standingsState = .loaded
            }
        }
    }

    private func standingsFromGameRecords() -> [TeamStanding] {
        var standingsByTeamID: [String: TeamStanding] = [:]

        for game in games {
            if let awayRecord = game.teamRecords?.away {
                standingsByTeamID[game.awayTeam.id] = Self.standing(team: game.awayTeam, record: awayRecord)
            }

            if let homeRecord = game.teamRecords?.home {
                standingsByTeamID[game.homeTeam.id] = Self.standing(team: game.homeTeam, record: homeRecord)
            }
        }

        return standingsByTeamID.values.sorted { lhs, rhs in
            let lhsRank = lhs.rank ?? Int.max
            let rhsRank = rhs.rank ?? Int.max
            if lhsRank != rhsRank {
                return lhsRank < rhsRank
            }

            return lhs.team.id < rhs.team.id
        }
    }

    private static func standing(team: Team, record: TeamRecordSummary) -> TeamStanding {
        TeamStanding(
            team: team,
            wins: record.wins,
            losses: record.losses,
            draws: record.draws,
            rank: record.rank,
            streak: record.streak
        )
    }

    private func applyTodayGames(_ todayGames: TodayGames, timestamp: @autoclosure () -> Date) {
        let isUnchangedPayload = games == todayGames.games && responseDate == todayGames.date
        lastUpdatedAt = timestamp()
        if isUnchangedPayload {
            state = .loaded
            return
        }

        // Observers of `games` read the active date, so it changes first.
        responseDate = todayGames.date
        games = todayGames.games
        updateDerivedState()
        state = .loaded
    }

    private func restartPollingIfNeeded(date: String?, delaysFirstFetch: Bool = false) {
        guard pollingDate != date || pollingTask == nil else { return }

        pollingTask?.cancel()
        pollingDate = date
        pollingTask = Task { [weak self, client, now] in
            var waitsBeforeFetching = delaysFirstFetch

            // A failed request ends the stream, so reopen it until the task is cancelled.
            while Task.isCancelled == false {
                if waitsBeforeFetching {
                    do {
                        try await Task.sleep(for: client.pollingInterval)
                    } catch {
                        return
                    }
                }
                waitsBeforeFetching = true

                do {
                    for try await update in client.streamTodayGames(date: date) {
                        guard let self else { return }
                        guard Task.isCancelled == false else { return }

                        await self.applyPolledGames(update, date: date, timestamp: now())
                    }
                } catch {
                    guard let self else { return }
                    guard Task.isCancelled == false else { return }
                    self.state = .failed(message: Self.message(for: error))
                }
            }
        }
    }

    private func applyPolledGames(_ todayGames: TodayGames, date: String?, timestamp: Date) async {
        let isRecovering = errorMessage != nil

        applyTodayGames(todayGames, timestamp: timestamp)

        if isRecovering, needsStandingsReload {
            await loadStandings(date: date)
        }
    }
}
