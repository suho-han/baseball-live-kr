import Foundation

/// Enumerated values stay strings so a value added by a newer backend cannot fail the whole game feed.
public struct PlayLogDTO: Decodable, Sendable {
    public let source: String
    public let plays: [PlayDTO]
}

public struct PlayDTO: Decodable, Sendable {
    public let id: String
    public let kind: String
    public let inning: Int?
    public let half: String?
    public let batter: String?
    public let result: String
    public let detail: String?
    public let runners: [PlayRunnerDTO]
    public let isScoring: Bool
    public let contact: String?
    public let battedBall: BattedBallDTO?
}

public struct BattedBallDTO: Decodable, Sendable {
    public let zone: String?
    public let kind: String?
    public let isBunt: Bool
    public let isFoul: Bool
    public let isDoublePlay: Bool
    public let distanceMeters: Int?
}

public struct PlayRunnerDTO: Decodable, Sendable {
    public let name: String
    public let fromBase: Int?
    public let text: String
    public let scored: Bool
}
