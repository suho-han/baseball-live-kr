import Foundation

public enum GameListFilter: String, CaseIterable, Sendable {
    case all
    case live
    case scheduled
    case final

    public func matches(_ status: GameStatus) -> Bool {
        switch self {
        case .all:
            return true
        case .live:
            return status == .live
        case .scheduled:
            return status == .scheduled || status == .delayed
        case .final:
            return status == .final || status == .cancelled
        }
    }
}

public extension TodayGames {
    /// The backend sends the whole month. This keeps the games of `date`, and any game that is
    /// still being played after midnight.
    var gamesOnDate: [Game] {
        let digits = date.filter(\.isNumber)
        guard digits.isEmpty == false else { return games }
        return games.filter { $0.date.filter(\.isNumber) == digits || $0.status == .live }
    }

    func orderedGames(filter: GameListFilter = .all, preferredTeamID: String? = nil) -> [Game] {
        games
            .enumerated()
            .filter { filter.matches($0.element.status) }
            .sorted { lhs, rhs in
                let lhsGame = lhs.element
                let rhsGame = rhs.element

                if let preferredTeamID, preferredTeamID.isEmpty == false {
                    let lhsIncludesPreferred = lhsGame.involves(teamID: preferredTeamID)
                    let rhsIncludesPreferred = rhsGame.involves(teamID: preferredTeamID)
                    if lhsIncludesPreferred != rhsIncludesPreferred {
                        return lhsIncludesPreferred
                    }
                }

                let lhsPriority = lhsGame.status.listPriority
                let rhsPriority = rhsGame.status.listPriority
                if lhsPriority != rhsPriority {
                    return lhsPriority < rhsPriority
                }

                if let lhsStartTime = lhsGame.startTime,
                   let rhsStartTime = rhsGame.startTime,
                   lhsStartTime != rhsStartTime {
                    return lhsStartTime < rhsStartTime
                }

                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }
}

public extension Game {
    /// False before the first pitch, so a game that never started does not read as 0:0.
    var showsScore: Bool {
        switch status {
        case .live, .final:
            return true
        case .delayed:
            return inning != nil || score.away > 0 || score.home > 0
        case .scheduled, .cancelled, .unknown:
            return false
        }
    }
}

private extension GameStatus {
    var listPriority: Int {
        switch self {
        case .live:
            return 0
        case .scheduled:
            return 1
        case .delayed:
            return 2
        case .final:
            return 3
        case .cancelled:
            return 4
        case .unknown:
            return 5
        }
    }
}
