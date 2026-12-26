import Foundation

enum GameWeatherDTOMapper {
    /// Anything missing or unknown maps to nil, so the app falls back to the default sky.
    static func map(_ dto: GameWeatherDTO?) -> GameWeather? {
        guard let dto,
              let ballpark = dto.ballpark,
              let condition = dto.condition.flatMap(WeatherCondition.init(rawValue:)),
              let daylight = dto.daylight.flatMap(Daylight.init(rawValue:)),
              let text = dto.attribution?.text,
              let url = dto.attribution?.url.flatMap(URL.init(string:)) else {
            return nil
        }

        return GameWeather(
            ballpark: ballpark,
            condition: condition,
            daylight: daylight,
            attribution: WeatherAttribution(text: text, url: url)
        )
    }
}
