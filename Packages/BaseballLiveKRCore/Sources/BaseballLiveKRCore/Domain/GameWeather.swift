import Foundation

/// Current sky over an open-air ballpark. A game without it (dome, failed lookup, older backend) uses the default sky.
public struct GameWeather: Sendable, Equatable, Hashable {
    /// Ballpark key shared with the ballpark drawings, such as `daejeon`.
    public let ballpark: String
    public let condition: WeatherCondition
    public let daylight: Daylight
    /// Credit that the data licence requires next to the weather.
    public let attribution: WeatherAttribution

    public init(ballpark: String, condition: WeatherCondition, daylight: Daylight, attribution: WeatherAttribution) {
        self.ballpark = ballpark
        self.condition = condition
        self.daylight = daylight
        self.attribution = attribution
    }
}

public struct WeatherAttribution: Sendable, Equatable, Hashable {
    public let text: String
    public let url: URL

    public init(text: String, url: URL) {
        self.text = text
        self.url = url
    }
}

public enum WeatherCondition: String, Sendable, Equatable, Hashable, CaseIterable {
    case clear
    case partlyCloudy
    case cloudy
    case rain
    case snow
}

public enum Daylight: String, Sendable, Equatable, Hashable, CaseIterable {
    case day
    case sunset
    case night
}
