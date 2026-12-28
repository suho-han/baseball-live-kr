import Foundation

public struct PlayLog: Sendable, Equatable, Hashable {
    public let source: String
    /// Newest first.
    public let plays: [Play]

    public init(source: String, plays: [Play]) {
        self.source = source
        self.plays = plays
    }

    /// Consecutive plays of the same half-inning, in the same newest-first order.
    public var sections: [PlaySection] {
        var sections: [PlaySection] = []
        for play in plays {
            if let last = sections.last, last.inning == play.inning {
                sections[sections.count - 1] = PlaySection(inning: play.inning, plays: last.plays + [play])
            } else {
                sections.append(PlaySection(inning: play.inning, plays: [play]))
            }
        }
        return sections
    }
}

public struct PlaySection: Sendable, Equatable, Hashable {
    public let inning: InningState?
    public let plays: [Play]

    public init(inning: InningState?, plays: [Play]) {
        self.inning = inning
        self.plays = plays
    }
}

public struct Play: Identifiable, Sendable, Equatable, Hashable {
    public enum Kind: String, Sendable, Equatable, Hashable {
        case atBat
        case substitution
        /// A steal or advance between results.
        case baserunning
    }

    /// `none` is a strikeout, walk, or hit by pitch.
    public enum Contact: String, Sendable, Equatable, Hashable {
        case batted
        case none
    }

    /// Unique within one game.
    public let id: String
    public let kind: Kind
    public let inning: InningState?
    public let batter: String?
    public let result: String
    public let detail: String?
    public let runners: [PlayRunner]
    public let isScoring: Bool
    /// Nil when the backend could not tell from the sentence, or predates this field.
    public let contact: Contact?
    public let battedBall: BattedBall?

    public init(
        id: String,
        kind: Kind,
        inning: InningState?,
        batter: String?,
        result: String,
        detail: String? = nil,
        runners: [PlayRunner] = [],
        isScoring: Bool = false,
        contact: Contact? = nil,
        battedBall: BattedBall? = nil
    ) {
        self.id = id
        self.kind = kind
        self.inning = inning
        self.batter = batter
        self.result = result
        self.detail = detail
        self.runners = runners
        self.isScoring = isScoring
        self.contact = contact
        self.battedBall = battedBall
    }
}

/// Holds only what the live text states; unstated values are nil.
public struct BattedBall: Sendable, Equatable, Hashable {
    /// Outfield direction, or the infielder the sentence names.
    public enum Zone: String, Sendable, Equatable, Hashable, CaseIterable {
        case left, leftCenter, center, rightCenter, right
        case pitcher, catcher, first, second, short, third
    }

    public enum Kind: String, Sendable, Equatable, Hashable, CaseIterable {
        case groundBall, flyBall, lineDrive
        case infieldHit, single, double, triple, homeRun
    }

    public let zone: Zone?
    public let kind: Kind?
    public let isBunt: Bool
    public let isFoul: Bool
    public let isDoublePlay: Bool
    /// Home runs only, and only when the live text states it.
    public let distanceMeters: Int?

    public init(
        zone: Zone?,
        kind: Kind?,
        isBunt: Bool = false,
        isFoul: Bool = false,
        isDoublePlay: Bool = false,
        distanceMeters: Int? = nil
    ) {
        self.zone = zone
        self.kind = kind
        self.isBunt = isBunt
        self.isFoul = isFoul
        self.isDoublePlay = isDoublePlay
        self.distanceMeters = distanceMeters
    }
}

public struct PlayRunner: Sendable, Equatable, Hashable {
    public let name: String
    public let fromBase: Int?
    public let text: String
    public let scored: Bool

    public init(name: String, fromBase: Int?, text: String, scored: Bool) {
        self.name = name
        self.fromBase = fromBase
        self.text = text
        self.scored = scored
    }
}
