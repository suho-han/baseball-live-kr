import Foundation

/// `condition` and `daylight` stay strings so a value added by a newer backend cannot fail the whole game feed.
public struct GameWeatherDTO: Decodable, Sendable {
    public let ballpark: String?
    public let condition: String?
    public let daylight: String?
    public let observedAt: String?
    public let attribution: WeatherAttributionDTO?
}

public struct WeatherAttributionDTO: Decodable, Sendable {
    public let text: String?
    public let url: String?
}
