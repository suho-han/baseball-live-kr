import Foundation
import XCTest
@testable import BaseballLiveKR

@MainActor
final class BackendSettingsModelTests: XCTestCase {
    func testFirstLaunchDefaultsToProductionWhenGenericBaseURLEnvironmentExists() {
        let previousValue = getenv("BASEBALL_LIVE_KR_BASE_URL").map { String(cString: $0) }
        setenv("BASEBALL_LIVE_KR_BASE_URL", "http://127.0.0.1:17361", 1)
        defer {
            if let previousValue {
                setenv("BASEBALL_LIVE_KR_BASE_URL", previousValue, 1)
            } else {
                unsetenv("BASEBALL_LIVE_KR_BASE_URL")
            }
        }

        let defaults = UserDefaults(suiteName: "BackendSettingsModelTests.firstLaunchDefaultsToProduction")!
        defaults.removePersistentDomain(forName: "BackendSettingsModelTests.firstLaunchDefaultsToProduction")
        defer {
            defaults.removePersistentDomain(forName: "BackendSettingsModelTests.firstLaunchDefaultsToProduction")
        }

        let settings = BackendSettingsModel(defaults: defaults)

        XCTAssertEqual(settings.selectedPreset, .production)
        XCTAssertEqual(settings.effectiveBaseURL, BaseballLiveKREnvironment.productionBaseURL)
        XCTAssertEqual(BackendSettingsModel.resolvedBaseURL(defaults: defaults), BaseballLiveKREnvironment.productionBaseURL)
    }

    func testStagingPresetStaysLockedAndStoredValueCoercesToProduction() {
        let (defaults, cleanup) = makeIsolatedDefaults("BackendSettingsModelTests.stagingLocked")
        defer { cleanup() }

        defaults.set("staging", forKey: "baseball-live-kr.backend-preset")

        let settings = BackendSettingsModel(defaults: defaults)

        XCTAssertFalse(settings.isPresetSelectable(.staging))
        XCTAssertFalse(settings.selectPreset(.staging))
        XCTAssertEqual(settings.selectedPreset, .production)
        XCTAssertEqual(settings.effectiveBaseURL, BaseballLiveKREnvironment.productionBaseURL)
    }

    private func makeIsolatedDefaults(_ name: String) -> (UserDefaults, () -> Void) {
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, { defaults.removePersistentDomain(forName: name) })
    }
}

@MainActor
final class AppSettingsTabTests: XCTestCase {
    func testTeamComesFirstAndServerLast() {
        XCTAssertEqual(AppSettingsTab.available.map(\.title), ["응원팀", "표시", "메뉴바", "업데이트", "서버"])
    }
}
