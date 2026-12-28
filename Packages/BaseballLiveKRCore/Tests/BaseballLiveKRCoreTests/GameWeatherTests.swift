import Foundation
import Testing
@testable import BaseballLiveKRCore

struct GameWeatherTests {
    @Test func mapsWeatherFromTheGameResponse() throws {
        let game = try decodeGame(weather: """
        {
          "ballpark": "daejeon",
          "condition": "rain",
          "daylight": "sunset",
          "observedAt": "2026-06-13T10:30:00.000Z",
          "attribution": { "text": "Weather data by Open-Meteo.com", "url": "https://open-meteo.com/" }
        }
        """)

        let weather = try #require(game.weather)
        #expect(weather.ballpark == "daejeon")
        #expect(weather.condition == .rain)
        #expect(weather.daylight == .sunset)
        #expect(weather.attribution.url.host() == "open-meteo.com")
    }

    @Test(arguments: [
        "null",
        "{}",
        """
        {
          "ballpark": "daejeon", "condition": "sandstorm", "daylight": "day",
          "attribution": { "text": "credit", "url": "https://open-meteo.com/" }
        }
        """
    ])
    func unusableWeatherFallsBackToNil(weather: String) throws {
        #expect(try decodeGame(weather: weather).weather == nil)
    }

    @Test func olderResponseWithoutWeatherStillDecodes() throws {
        #expect(try decodeGame(weather: nil).weather == nil)
    }

    private func decodeGame(weather: String?) throws -> Game {
        let data = try FixtureLoader.loadData(named: "live-test-game-response")
        var response = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var games = try #require(response["games"] as? [[String: Any]])
        games[0]["weather"] = try weather.map {
            try JSONSerialization.jsonObject(with: Data($0.utf8), options: .fragmentsAllowed)
        }
        response["games"] = games

        let edited = try JSONSerialization.data(withJSONObject: response)
        let decoded = try JSONDecoder().decode(TodayGamesResponseDTO.self, from: edited)
        return GameDTOMapper.map(try #require(decoded.games.first))
    }
}
